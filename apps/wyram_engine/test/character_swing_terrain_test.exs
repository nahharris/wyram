defmodule Wyram.Engine.CharacterSwingTerrainTest do
  # What terrain and the other abilities do with a creature on a rope.
  use ExUnit.Case, async: true

  alias Wyram.Ability.{Fly, Hang, Hook, Walk}
  alias Wyram.Character.{Body, Definition, Input, State, Step}
  alias Wyram.Engine.{BlockRegistry, Collision, Surfaces}
  alias Wyram.Plugin.Providers
  alias Wyram.{TestCreature, TestTerrain}

  @near 1.0e-5
  @idle Input.idle()
  @up %{@idle | gadget_request: 1, pitch: 1.2}
  @ahead %{@up | forward: 1.0}

  describe "terrain" do
    test "stops the body, while the rope goes through it" do
      # A pillar in the way of the swing, and one between the creature and its hook.
      for pillar <- [-6, -3], top <- [-4, 9] do
        terrain =
          once({:pillar, pillar, top}, fn
            {_, 10, _} -> :stone
            {_, y, ^pillar} when y < top -> :stone
            {_, y, _} when y < -20 -> :stone
            _ -> nil
          end)

        steps = trace(released({0.5, 0.0, 6.5}, terrain), @ahead, terrain, 400)
        assert Enum.any?(steps, &(&1.mode == :swing))
        assert Enum.all?(steps, &free?(&1, terrain))
        assert Enum.all?(tl(steps), &(rope(&1).state == :attached))
        longest = steps |> Enum.map(&rope(&1).length) |> Enum.min()
        assert Enum.all?(tl(steps), &(rope_length(&1) <= longest + @near))
        # Nothing throws it, and nothing makes it faster than its fall.
        for [before, next] <- Enum.chunk_every(steps, 2, 1, :discard) do
          assert speed(next) <= speed(before) + 36.0 * 0.02 + 12.0 * 0.02 + 0.05
        end
      end
    end

    test "ends the swing where it touches the ground, and the speed goes on there" do
      terrain = ground_at(-2)
      steps = trace(released({0.5, 0.0, 7.5}, terrain), @ahead, terrain, 120)
      landed = Enum.find(steps, & &1.grounded)
      assert landed.transition == :landing
      assert -elem(landed.velocity, 2) > 9.0
      # The rope follows again, so nothing pulls at it.
      [_, next | _] = Enum.drop_while(steps, &(!&1.grounded))
      assert %{state: :attached, length: 32.0} = rope(next)
      assert elem(List.last(steps).position, 2) < -4.0
    end

    test "makes a hard impact a heavy landing, and a rolling one with a roll in time" do
      terrain = ground_at(-13)
      # Straight down on a rope that is a little too long.
      falling = released({0.5, 0.0, 2.5}, terrain, from: {0.5, -11.5, 9.5})

      for roll <- [false, true] do
        steps = trace(falling, %{@up | gadget_request: 1}, terrain, 60)
        landing = Enum.find_index(steps, & &1.grounded)
        before = Enum.at(steps, landing - 4)
        steps = trace(before, %{@up | rolling: roll}, terrain, 10)
        heavy = Enum.any?(steps, &(&1.transition == :landing and &1.transition_time > 0.15))
        assert heavy == not roll
        assert Enum.any?(steps, &match?(%{kind: :roll}, &1.action)) == roll
      end
    end

    test "that bounces throws the creature back, on the floor and off a wall" do
      floor = bouncy(fn {_, y, _} -> y < -2 end)
      steps = trace(released({0.5, 4.0, 7.5}, floor, from: {0.5, -1.5, 10.5}), @ahead, floor, 200)
      hit = Enum.find_index(steps, &(&1.transition == :bounce))
      assert hit, "no bounce"
      assert elem(Enum.at(steps, hit).velocity, 1) > 4.0
      # It is still on its rope after that.
      assert rope(Enum.at(steps, hit + 5)).length < 20.0

      wall = bouncy(fn {_, _, z} -> z == -4 end)
      steps = trace(released({0.5, 0.0, 7.5}, wall), @ahead, wall, 200)
      back = Enum.find(steps, &(elem(&1.velocity, 2) > 4.0 and elem(&1.position, 2) < 0.0))
      assert back.transition == :bounce
    end
  end

  # Lifts a creature on something that holds it like a rope, or on nothing, and lets go up there.
  defmodule Lift do
    use Wyram.Ability, settings: [holds: {true, :boolean}], state: %{steps: 0}

    @impl true
    def update(turn), do: put_in(turn.state.steps, turn.state.steps + 1)

    @impl true
    def move(%{state: %{steps: steps}} = turn) when steps <= 40 do
      Turn.move(turn,
        velocity: {0.0, 10.0, 0.0},
        gravity: 0.0,
        mode: :lift,
        carried: turn.settings.holds
      )
    end

    def move(turn), do: turn
  end

  describe "other moves" do
    test "count their reach from any rope of a plugin, whatever its movement is called" do
      # The edge is 9 blocks up, and nobody jumps that high.
      terrain =
        once(:tower, fn
          {_, -1, _} -> :stone
          {_, y, z} when z < 0 and y < 9 -> :stone
          _ -> nil
        end)

      for holds <- [true, false] do
        lift = struct!(Lift, holds: holds)
        start = State.new(%Body{}, [lift, %Hang{}, %Walk{}], {0.5, 0.0, 0.3})
        steps = trace(%{start | grounded: true}, @ahead, terrain, 80)
        assert hd(steps).mode == :lift and hd(steps).carried == holds
        assert Enum.any?(steps, &match?(%{kind: :hang}, &1.action)) == holds
        refute List.last(steps).carried
      end
    end

    test "take over from a swing: an edge can be grabbed and climbed" do
      # A ledge on the far side, which the hands reach at the end of the swing.
      terrain =
        once(:ledge, fn
          {_, 10, _} -> :stone
          {_, y, z} when z < -6 and y < 1 -> :stone
          _ -> nil
        end)

      swinging = released({0.5, 0.0, 8.5}, terrain)
      steps = trace(swinging, @ahead, terrain, 200)
      grabbed = Enum.find_index(steps, &match?(%{kind: :hang}, &1.action))
      assert Enum.any?(Enum.take(steps, grabbed), &(&1.mode == :swing))
      # While it hangs the rope follows, and it can climb up.
      assert rope(Enum.at(steps, grabbed + 2)).length == 32.0
      hanging = Enum.at(steps, grabbed + 20)
      up = trace(hanging, %{@ahead | jump: true}, terrain, 60)
      assert %{grounded: true} = top = List.last(up)
      assert_in_delta feet(top), 1.0, 1.0e-6
      assert rope(top).state == :attached
    end

    test "a new press lets go into a scramble up a wall" do
      # From a platform over a gap to a cliff.
      terrain =
        once(:cliff, fn
          {_, 10, _} -> :stone
          {_, y, z} when z < -3 and y < 9 -> :stone
          {_, -1, z} when z > 6 -> :stone
          _ -> nil
        end)

      shoot = %{@up | pitch: 0.75}
      standing = {0.5, 0.0, 9.5} |> creature() |> trace(shoot, terrain, 30) |> List.last()
      steps = trace(standing, @ahead, terrain, 200)
      near = Enum.find(steps, &(elem(&1.position, 2) < -1.5))
      assert near.mode == :swing
      jumping = trace(near, %{@ahead | jump: true}, terrain, 30)
      assert rope(hd(jumping)).state == :ready
      assert Enum.any?(jumping, &match?(%{kind: :scramble}, &1.action))
    end

    test "Shift at a wall lets out rope, and never throws the creature" do
      terrain =
        once(:face, fn
          {_, 10, _} -> :stone
          {_, _, z} when z < -2 -> :stone
          _ -> nil
        end)

      steps = trace(released({0.5, 2.0, 3.5}, terrain), %{@ahead | sneaking: true}, terrain, 200)
      assert Enum.all?(steps, &free?(&1, terrain))

      for [before, next] <- Enum.chunk_every(steps, 2, 1, :discard) do
        assert elem(next.velocity, 1) <= max(elem(before.velocity, 1), 0.0) + 1.0
      end

      # On a rope Shift isn't a wall slide, which would take the speed of an earlier one.
      assert Enum.all?(steps, &(&1.mode == :swing))
      # It comes down along the wall.
      assert feet(List.last(steps)) < -6.0
      assert -elem(List.last(steps).velocity, 1) < 7.0
    end

    test "flying takes over, and the rope only holds it back" do
      terrain = once(:roof, fn {_, y, _} -> if y == 10, do: :stone end)
      swinging = released({0.5, 0.0, 8.5}, terrain, first: [%Fly{}])
      steps = trace(swinging, %{@ahead | flight_request: 1}, terrain, 60)
      assert Enum.all?(steps, &(&1.mode == :fly))
      # Landing nowhere, it falls back on its rope.
      again = trace(List.last(steps), %{@up | flight_request: 2}, terrain, 60)
      assert Enum.any?(again, &(&1.mode == :swing))
    end
  end

  describe "the surface of water" do
    test "lets a hook through both ways" do
      terrain = lake()
      # From above to the floor, from under water to the roof, and from the surface to the roof.
      for {from, input, height} <- [
            {{0.5, 0.0, 6.5}, %{@up | pitch: -1.0}, -8.0},
            {{0.5, -5.0, 0.5}, %{@up | pitch: 1.0}, 10.0},
            {{0.5, -1.2, 0.5}, @up, 10.0}
          ] do
        steps = trace(creature(from), input, terrain, 40)
        assert %{state: :attached, hook: {_, ^height, _}} = rope(List.last(steps))
      end
    end

    test "ends a swing that dips in, which swims on with its speed and can let go there" do
      terrain = lake()
      swinging = released({0.5, 1.0, 10.5}, terrain)
      steps = trace(swinging, @ahead, terrain, 80)
      swims = Enum.find_index(steps, &match?(%{kind: :swim}, &1.action))
      assert Enum.any?(Enum.take(steps, swims), &(&1.mode == :swing))
      wet = Enum.at(steps, swims)
      assert speed(wet) > 9.0
      # The rope follows a swimmer, so it can dive.
      assert rope(Enum.at(steps, swims + 1)).length == 32.0
      dive = trace(wet, %{@ahead | pitch: -1.0}, terrain, 100)
      assert feet(List.last(dive)) < -5.0
      assert rope(List.last(dive)).state == :attached
      [first | _] = trace(wet, %{@ahead | gadget_request: 2, pitch: 0.0}, terrain, 5)
      assert rope(first).state == :ready
      assert speed(first) > speed(wet) * 0.9
    end

    test "begins a swing for a swimmer that leaps out" do
      terrain = lake()
      # The hook is behind it, so the rope gets tight above the water.
      under = creature({0.5, -6.0, 0.5})
      behind = %{@up | pitch: 1.2, yaw: :math.pi()}
      shot = under |> trace(behind, terrain, 30) |> List.last()
      assert rope(shot).state == :attached
      up = %{@ahead | gadget_request: 1, jump: true, running: true, pitch: 0.8}
      steps = trace(shot, up, terrain, 150)
      out = Enum.filter(steps, &(feet(&1) > 0.0))
      assert out != []
      # The rope locks where the creature leaves the water, and the leap doesn't let go.
      assert Enum.all?(out, &(rope(&1).state == :attached))
      assert Enum.any?(out, &(rope(&1).length < 20.0))
      assert Enum.any?(steps, &(&1.mode == :swing))
      assert Enum.all?(steps, &(rope_length(&1) <= rope(&1).length + 0.2))
    end

    test "carries on a creature that lets go above it" do
      terrain = lake()
      swinging = released({0.5, 2.0, 8.5}, terrain)
      low = swinging |> trace(@ahead, terrain, 30) |> List.last()
      steps = trace(low, %{@ahead | gadget_request: 2, pitch: -1.0}, terrain, 60)
      wet = Enum.find(steps, & &1.contact.immersion)
      assert speed(wet) > speed(low) * 0.9
      assert %{kind: :swim} = List.last(steps).action
    end
  end

  # A creature in the air, whose hook holds on to a roof 10 blocks up. Its rope is as long as it needs
  # there, or at the place `from` which it was shot.
  defp released(position, terrain, options \\ []) do
    {x, y, z} = from = Keyword.get(options, :from, position)
    {east, up, south} = {0.5 - x, 10.0 - y - 1.62, 0.5 - z}
    pitch = :math.atan2(up, :math.sqrt(east * east + south * south))
    shoot = %{@up | pitch: pitch, yaw: :math.atan2(east, -south)}
    %{body: body, abilities: abilities} = Definition.player()
    others = Enum.reject(abilities, &is_struct(&1, Hook))
    first = Keyword.get(options, :first, [])
    body = State.new(body, first ++ [%Hook{speed: 400.0} | others], from)
    held = body |> trace(shoot, terrain, 5) |> List.last()
    assert %{state: :attached, length: length} = rope(held)
    assert length < 32.0
    %{held | position: position, velocity: {0.0, 0.0, 0.0}}
  end

  defp creature(position), do: TestCreature.new(position)

  defp ground_at(top) do
    once({:ground, top}, fn
      {_, 10, _} -> :stone
      {_, y, _} when y < top -> :stone
      _ -> nil
    end)
  end

  # Water eight blocks deep under a roof.
  defp lake do
    once(:lake, fn
      {_, 10, _} -> :stone
      {_, y, _} when y < -8 -> :stone
      {_, y, _} when y < 0 -> :water
      _ -> nil
    end)
  end

  # These blocks are as bouncy as a trampoline, under a roof of stone.
  defp bouncy(block) do
    {:ok, surface} = Providers.Surface.lower(%Wyram.Capability.Surface{bounciness: 0.75}, %{})

    descriptor = %{
      geometry: %{primitive: :cube},
      collision: %{primitive: :cube},
      material: %{color: {1, 2, 3}, mode: :opaque}
    }

    registry = BlockRegistry.expand([%{id: "stone", descriptor: descriptor}])
    tables = BlockRegistry.tables(registry, %{"stone" => 1})
    surfaces = Surfaces.table([%{id: "bouncy", descriptor: surface}], %{"bouncy" => 2})

    id = fn
      {_, 10, _} -> 1
      at -> if block.(at), do: 2, else: 0
    end

    chunks =
      for cx <- -1..1, cy <- -2..1, cz <- -2..1 do
        data =
          for y <- 0..15, z <- 0..15, x <- 0..15, into: <<>> do
            <<id.({cx * 16 + x, cy * 16 + y, cz * 16 + z})::little-16>>
          end

        {{cx, cy, cz}, data}
      end

    &Collision.sweep(chunks, &1, %{tables | surfaces: surfaces})
  end

  defp once(key, block),
    do: Process.get(key) || block |> TestTerrain.build() |> tap(&Process.put(key, &1))

  # Whether the body has room where it is.
  defp free?(%State{} = body, terrain) do
    {:ok, [result]} = terrain.([{body.position, {0.0, 0.0, 0.0}, body.radius, body.height}])
    elem(result, 0) == body.position
  end

  defp rope(creature) do
    [data] = for %{shown: {:rope, data}} <- creature.abilities, do: data
    data
  end

  defp rope_length(%{position: {x, y, z}, body: body} = creature) do
    {a, b, c} = rope(creature).hook
    magnitude({x - a, y + 0.7 * elem(body.postures.stand, 0) - b, z - c})
  end

  defp feet(%{position: {_, y, _}}), do: y
  defp speed(%{velocity: velocity}), do: magnitude(velocity)
  defp magnitude({x, y, z}), do: :math.sqrt(x * x + y * y + z * z)

  defp trace(creature, input, terrain, steps) do
    Enum.scan(1..steps, creature, fn _, creature ->
      {:ok, %{me: next}} = Step.advance([{:me, creature, input}], terrain)
      next
    end)
  end
end
