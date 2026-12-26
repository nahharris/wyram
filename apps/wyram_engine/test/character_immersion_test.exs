defmodule Wyram.Engine.CharacterImmersionTest do
  use ExUnit.Case, async: true
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.TestTerrain

  # Follows the input without weight, asks how deep it is, and tells the test what it hears.
  defmodule Probe do
    use Wyram.Ability, settings: [up: {0.0, {:number, -8.0, 8.0}}]

    @impl true
    def queries(turn) do
      {x, y, z} = turn.creature.position

      %{
        here: Query.immersion(turn),
        above: Query.immersion(turn, from: {x, y + 0.5, z}),
        prone: Query.immersion(turn, posture: :prone)
      }
    end

    @impl true
    def update(turn) do
      send(self(), {:answers, turn.answers})
      turn
    end

    @impl true
    def move(turn) do
      speed = 5.0 * turn.input.right
      Turn.move(turn, velocity: {speed, turn.settings.up, 0.0}, gravity: 0.0)
    end

    @impl true
    def arrive(turn) do
      send(self(), {:arrival, turn.arrival.immersion})
      turn
    end

    @impl true
    def settle(turn) do
      send(self(), {:contact, turn.contact.immersion})
      turn
    end
  end

  # Never leaves where it is.
  defmodule Rooted do
    use Wyram.Ability

    @impl true
    def arrive(turn), do: Turn.stay(turn)
  end

  test "a creature knows how deep it is, and in which liquid" do
    lake = TestTerrain.build(fn {_, y, _} -> if y < 0, do: :water end)

    dry = look({0.5, 0.5, 0.5}, lake)
    assert dry.here == nil
    wet = look({0.5, -0.6, 0.5}, lake)
    assert_in_delta wet.here.depth, 0.6, 1.0e-9
    assert_in_delta wet.here.part, 0.6 / 1.8, 1.0e-9
    assert %{liquid: "test:water", thickness: 1.0, buoyancy: 1.0} = wet.here
    assert_in_delta wet.above.depth, 0.1, 1.0e-9

    # Never deeper than the body is tall.
    deep = look({0.5, -5.0, 0.5}, lake)
    assert deep.here.depth == 1.8 and deep.here.part == 1.0
    assert_in_delta deep.prone.depth, 0.6, 1.0e-9
    assert deep.prone.part == 1.0
  end

  test "a flowing liquid is as deep as it is drawn, and falling liquid fills its cell" do
    # One full block of water below 3/8 of one, on a floor.
    stream =
      TestTerrain.build(fn
        {_, y, _} when y < -1 -> :stone
        {_, -1, _} -> :water
        {_, 0, _} -> {:water, 5}
        _ -> nil
      end)

    assert_in_delta look({0.5, -1.0, 0.5}, stream).here.depth, 1.375, 1.0e-9

    fall = TestTerrain.build(fn {x, _, _} -> if x == 0, do: {:water, :falling} end)
    # Half of the body is in a fall that goes all the way up.
    assert_in_delta look({0.0, 0.0, 0.5}, fall).here.depth, 0.9, 1.0e-9
  end

  test "depth changes smoothly across a step in the surface and across chunk borders" do
    # The step is at a chunk border, and so is the floor.
    steps =
      TestTerrain.build(fn
        {_, y, _} when y < 0 -> :stone
        {x, 0, _} when x < 0 -> {:water, 2}
        {_, 0, _} -> {:water, 6}
        _ -> nil
      end)

    for {x, depth} <- [{-0.3, 0.75}, {-0.14, 0.625}, {0.0, 0.5}, {0.28, 0.25}, {0.5, 0.25}] do
      assert_in_delta look({x, 0.0, 0.0}, steps).here.depth, depth, 1.0e-9, "at #{x}"
    end
  end

  test "a body in two liquids gets the one that covers more, and the depth in both" do
    both = TestTerrain.build(fn {x, y, _} -> if y < 0, do: if(x < 0, do: :water, else: :lava) end)

    assert %{liquid: "test:water"} = look({-0.1, -1.0, 0.5}, both).here
    lava = look({0.1, -1.0, 0.5}, both).here
    assert %{liquid: "test:lava", thickness: 3.0, buoyancy: 1.2} = lava
    assert_in_delta lava.depth, 1.0, 1.0e-9
    assert look({0.0, -1.0, 0.5}, both).here == look({0.0, -1.0, 0.5}, both).here
  end

  test "terrain that isn't loaded is unavailable, not dry" do
    lake = TestTerrain.build(fn _ -> :water end, missing: [{0, 0, 0}])
    creature = creature({0.5, -1.0, 0.5})
    # The body reaches into the missing chunk above, but lying down it doesn't.
    step(creature, Input.idle(), lake)
    assert_received {:answers, %{here: here, prone: prone}}
    assert here.unavailable and here.immersion == nil
    assert not prone.unavailable and prone.immersion.part == 1.0
  end

  test "the arrival and the contact tell how deep the creature got in this step" do
    lake = TestTerrain.build(fn {_, y, _} -> if y < 0, do: :water end)
    sinking = step(creature({0.5, 0.1, 0.5}, -8.0), Input.idle(), lake)
    assert_in_delta elem(sinking.position, 1), -0.06, 1.0e-9
    assert_received {:arrival, %{depth: arrival}}
    assert_received {:contact, %{depth: contact}}
    assert_in_delta arrival, 0.06, 1.0e-9
    assert contact == arrival
    assert sinking.contact.immersion.depth == contact
  end

  test "a creature that is held where it was stays as wet as it was" do
    lake =
      TestTerrain.build(fn {_, y, _} ->
        if y in -8..-1, do: :water, else: if(y < 0, do: :stone)
      end)

    # On the ground, in the middle of the water, and with only the feet in it.
    for {y, depth} <- [{-8.0, 1.8}, {-5.0, 1.8}, {-0.4, 0.4}] do
      rooted = State.new(%Body{}, [%Rooted{}], {0.5, y, 0.5})
      held = step(%{rooted | grounded: y == -8.0}, Input.idle(), lake)
      assert held.position == {0.5, y, 0.5}
      assert held.grounded == (y == -8.0)
      assert %{liquid: "test:water", depth: found} = held.contact.immersion
      assert_in_delta found, depth, 1.0e-9
    end
  end

  test "empty thirst neither protects against lava nor repeats the death on dry land" do
    lake = TestTerrain.build(fn {_, y, _} -> if y < 0, do: :lava end, namespace: "wyram")
    dwarf = %{creature({0.5, 2.0, 0.5}) | liquids: %{burn: "wyram:lava", drink: nil}}
    submerged = State.teleport(dwarf, {0.5, -2.0, 0.5}, {0.0, 0.0}, 1)
    vitals = %{dwarf.survival | health: 0.01, thirst: 0.0}
    hurt = step(%{submerged | play_mode: :survival, survival: vitals}, Input.idle(), lake)
    assert_in_delta State.snapshot(hurt).health, 1 / 300, 1.0e-9

    returned = step(hurt, Input.idle(), lake)

    assert %{health: 1.0, thirst: +0.0, feet: [0.5, 2.0, 0.5], harm_sequence: hit} =
             State.snapshot(returned)

    safe = step(returned, %{Input.idle() | right: 1.0}, lake)
    assert %{health: 0.99975, harm_sequence: ^hit, feet: [x, 2.0, 0.5]} = State.snapshot(safe)
    assert x > 0.5
  end

  test "lava and drowning together cause a single return with both needs empty" do
    lake = TestTerrain.build(fn {_, y, _} -> if y < 0, do: :lava end, namespace: "wyram")
    dwarf = %{creature({0.5, 2.0, 0.5}) | liquids: %{burn: "wyram:lava", drink: nil}}
    submerged = State.teleport(dwarf, {0.5, -2.0, 0.5}, {0.0, 0.0}, 1)
    # Neither a lava hit (1/150) nor a drowning hit (1/500) alone would kill.
    vitals = %{health: 0.008, hunger: 0.0, thirst: 0.0, breath: 0.0}
    paused = step(%{submerged | play_mode: :creative, survival: vitals}, Input.idle(), lake)
    assert paused.survival == vitals
    returned = step(%{paused | play_mode: :survival}, Input.idle(), lake)

    assert %{health: 1.0, breath: 1.0, thirst: +0.0, feet: [0.5, 2.0, 0.5], harm_sequence: hit} =
             State.snapshot(returned)

    assert State.snapshot(returned).hunger == 0.0
    assert hit == returned.sequence

    assert %{health: 0.99975, breath: 1.0, harm_sequence: ^hit} =
             State.snapshot(step(returned, Input.idle(), lake))
  end

  test "a flooded starting column waits for dry standing room without another hit" do
    water = TestTerrain.build(fn {_, y, _} -> if y < 18, do: :water end)
    dwarf = creature({0.5, 2.0, 0.5})
    submerged = State.teleport(dwarf, {0.5, -2.0, 0.5}, {0.0, 0.0}, 1)
    vitals = %{dwarf.survival | health: 0.001, breath: 0.0}
    waiting = step(%{submerged | play_mode: :survival, survival: vitals}, Input.idle(), water)
    assert %{epoch: 1, unavailable: true, harm_sequence: hit} = State.snapshot(waiting)
    returned = step(waiting, Input.idle(), water)

    assert %{
             epoch: 2,
             unavailable: false,
             health: 1.0,
             breath: 1.0,
             feet: [0.5, 18.0, 0.5],
             harm_sequence: ^hit
           } = State.snapshot(returned)
  end

  test "three seconds under lava return the dwarf once to dry land at full health" do
    lake = TestTerrain.build(fn {_, y, _} -> if y < 0, do: :lava end, namespace: "wyram")
    dwarf = %{creature({0.5, 2.0, 0.5}) | liquids: %{burn: "wyram:lava", drink: nil}}
    submerged = State.teleport(dwarf, {0.5, -2.0, 0.5}, {0.0, 0.0}, 1)
    survivor = advance(%{submerged | play_mode: :survival}, lake, 149)
    assert_in_delta State.snapshot(survivor).health, 1 / 150, 1.0e-9

    returned = step(survivor, Input.idle(), lake)
    assert %{health: 1.0, feet: [0.5, 2.0, 0.5]} = State.snapshot(returned)
    next = step(returned, %{Input.idle() | right: 1.0}, lake)
    assert %{health: 1.0, feet: [x, 2.0, 0.5]} = State.snapshot(next)
    assert x > 0.5
  end

  test "an undeclared hot liquid is harmless even under the game namespace" do
    lake = TestTerrain.build(fn _ -> :lava end, namespace: "wyram")
    body = State.new(%Body{}, [%Rooted{}], {0.5, -1.0, 0.5})
    assert step(%{body | play_mode: :survival}, Input.idle(), lake).survival.health == 1.0
  end

  test "lava tracks changing depth, freezes in Creative and stops on exit" do
    shallow = TestTerrain.build(fn {_, y, _} -> if y < 0, do: :lava end, namespace: "wyram")
    deep = TestTerrain.build(fn _ -> :lava end, namespace: "wyram")
    dry = TestTerrain.solid(fn _ -> false end)

    dwarf = %{
      State.new(%Body{}, [%Rooted{}], {0.5, -0.18, 0.5})
      | liquids: %{burn: "wyram:lava", drink: nil}
    }

    # Three seconds at one tenth of standing height leave nine tenths of health.
    wading = advance(%{dwarf | play_mode: :survival}, shallow, 150)
    assert_in_delta State.snapshot(wading).health, 0.9, 1.0e-9
    paused = advance(%{wading | play_mode: :creative}, deep, 200)
    assert paused.survival == wading.survival
    assert_in_delta State.snapshot(wading).thirst, 1 - 150 / 72_000, 1.0e-9
    submerged = advance(%{paused | play_mode: :survival}, deep, 30)
    assert_in_delta State.snapshot(submerged).health, 0.7, 1.0e-9
    escaped = step(submerged, Input.idle(), dry)
    assert_in_delta State.snapshot(escaped).health, 0.70025, 1.0e-9
    water = TestTerrain.build(fn _ -> :water end, namespace: "wyram")
    assert_in_delta State.snapshot(step(submerged, Input.idle(), water)).health, 0.70025, 1.0e-9
    assert_in_delta State.snapshot(advance(escaped, shallow, 15)).health, 0.69025, 1.0e-9
  end

  defp advance(body, terrain, ticks) do
    Enum.reduce(1..ticks, body, fn _, body -> step(body, Input.idle(), terrain) end)
  end

  test "hundreds of creatures get their own answers in one batch" do
    lake = TestTerrain.build(fn {_, y, _} -> if y < 0, do: :water end)

    entries =
      for n <- 0..299, do: {n, creature({rem(n, 30) - 14.5, -n / 200, 0.5}), Input.idle()}

    {:ok, bodies} = Step.advance(entries, lake)

    for n <- 1..299,
        do: assert_in_delta(bodies[n].contact.immersion.depth, min(1.8, n / 200), 1.0e-9)

    assert bodies[0].contact.immersion == nil
  end

  defp look(position, terrain) do
    step(creature(position), Input.idle(), terrain)
    assert_received {:answers, answers}
    Map.new(answers, fn {key, contact} -> {key, contact.immersion} end)
  end

  defp creature(position, up \\ 0.0),
    do: State.new(%Body{}, [struct!(Probe, up: up)], position)

  defp step(creature, input, terrain) do
    {:ok, bodies} = Step.advance([{"player", creature, input}], terrain)
    bodies["player"]
  end
end
