defmodule Wyram.Engine.CharacterSwingTest do
  use ExUnit.Case, async: true

  alias Wyram.Ability.Hook
  alias Wyram.Character.{Input, State, Step}
  alias Wyram.{TestCreature, TestTerrain}

  # Rounding, in blocks and in blocks per second.
  @near 1.0e-5
  @gravity 36.0
  @idle Input.idle()
  # Up to a roof 12 blocks above the ground. A yaw of 0 looks along -Z.
  @shoot %{@idle | hook_request: 1, pitch: 0.89}
  @forward %{@shoot | forward: 1.0}
  @release %{@idle | hook_request: 2}
  @down {0.0, -1.0, 0.0}
  @still {0.0, 0.0, 0.0}

  describe "leaving the ground with an attached hook" do
    test "locks the rope at its current length, whether by a step or by a jump" do
      for input <- [@forward, %{@forward | jump: true}] do
        steps = trace(hooked(gorge()), input, gorge(), 120)
        # The rope is measured where the creature left the ground.
        [left | air] = in_air(steps)
        locked = rope(hd(air)).length
        assert_in_delta locked, rope_length(left), 1.0e-9
        assert length(air) > 60
        assert Enum.all?(air, &(rope_length(&1) <= locked + @near and rope(&1).length == locked))
      end
    end

    test "turns the fall into a swing to the other side" do
      steps = trace(hooked(gorge()), @forward, gorge(), 200)
      {_, _, anchor} = rope(List.last(steps)).hook
      swinging = Enum.filter(steps, &(&1.mode == :swing))
      assert length(swinging) > 40

      lowest = Enum.min_by(swinging, &feet/1)
      # It is right below the hook there, and as fast sideways as its fall explains.
      assert_in_delta elem(lowest.position, 2), anchor, 1.0
      assert sideways(lowest) > 12.0
      beyond = Enum.max_by(swinging, &(-elem(&1.position, 2)))
      assert elem(beyond.position, 2) < anchor - 3.0
      assert feet(beyond) > feet(lowest) + 1.0
    end
  end

  describe "the speed of a swing" do
    test "never comes from nothing, whatever the start" do
      for body <- somewhere(200), sneaking <- [false, true] do
        # Sneaking lets out rope, up to the range of the hook.
        most = if sneaking, do: 24.0, else: rope(body).length
        steps = trace(body, %{@shoot | sneaking: sneaking}, open(), 100)
        assert Enum.all?(steps, &(rope_length(&1) <= most + @near))

        for [before, next] <- pairs([body | steps]) do
          slack = 1.0e-9 * (1.0 + abs(energy(before)))
          assert energy(next) <= energy(before) + slack, inspect({body.position, body.velocity})
        end
      end
    end

    test "comes back in full at the same height, so a swing dies only by its drag" do
      for {drag, least, most} <- [{0.0, 0.99, 1.0}, {0.15, 0.1, 0.5}] do
        # Level with its hook, eight blocks to the side.
        body = hanging(8.0, {0.0, 0.0, 1.0}, @still, drag: drag)
        heights = body |> trace(@shoot, open(), 500) |> Enum.map(&feet/1)
        fell = feet(body) - Enum.min(heights)
        assert_in_delta fell, rope(body).length, 0.05
        # Ten seconds later it still gets this high.
        again = Enum.max(Enum.drop(heights, 400)) - Enum.min(heights)
        assert again >= fell * least and again <= fell * most + 1.0e-6
      end
    end

    test "grows by holding one direction, up to what pumping can give" do
      body = hanging(8.0, @down, @still)
      steps = trace(body, @forward, open(), 1500)
      # After four seconds it swings visibly.
      assert steps |> Enum.take(200) |> Enum.map(&feet/1) |> Enum.max() > feet(body) + 1.0
      energies = Enum.map(steps, &(energy(&1) - @gravity * feet(body)))
      assert Enum.max(energies) > 0.8 * 20.0 ** 2 / 2
      assert Enum.max(energies) <= 20.0 ** 2 / 2 + 1.0e-6
      # It stays in the plane in which the player pushes.
      assert Enum.all?(steps, &(abs(elem(&1.position, 0) - elem(body.position, 0)) < 1.0e-6))
    end

    test "beyond that stays, and pushing against the swing slows it down" do
      fast = hanging(8.0, @down, {0.0, 0.0, -26.0})
      [coasts, pumped, braked] = for forward <- [0.0, 1.0, -1.0], do: push(fast, forward, 8)
      assert_in_delta energy(pumped), energy(coasts), 1.0e-6
      assert speed(pumped) > 20.0
      assert speed(braked) < speed(coasts) - 0.4
    end

    test "turns a fall sideways when the rope gets tight, and only stops one straight down" do
      # Three blocks of slack, falling fast and a little to the front.
      for {ahead, least} <- [{-6.0, 15.0}, {0.0, 0.0}] do
        falling = hanging(10.0, {0.0, -0.7, 0.0}, {0.0, -18.0, ahead})
        steps = trace(falling, @shoot, open(), 40)
        fastest = steps |> Enum.map(&sideways/1) |> Enum.max()
        assert fastest >= least and fastest < speed(falling) + 10.0
        if ahead == 0.0, do: assert(speed(List.last(steps)) < 0.1)
      end
    end
  end

  describe "the pose of a swing" do
    test "follows the rope, seen the way the creature looks" do
      swinging = %{hanging(8.0, @down, {0.0, 0.0, -14.0}) | poses: %{"swing" => "test:swing"}}

      for {yaw, way} <- [{0.0, 1}, {:math.pi(), -1}] do
        steps = trace(swinging, %{@shoot | yaw: yaw}, open(), 150)

        for body <- steps do
          assert %{id: "test:swing", part: part} = State.snapshot(body).pose
          {_, _, z} = body.position
          # At 1 the hook is straight ahead, at 0 behind the creature and at a half above it.
          ahead = way * (z - elem(rope(body).hook, 2)) / rope(body).length
          assert_in_delta part, 0.5 + ahead / 2, 1.0e-6
        end

        {low, high} = steps |> Enum.map(&State.snapshot(&1).pose.part) |> Enum.min_max()
        assert low < 0.2 and high > 0.7
      end

      [free | _] = trace(swinging, @release, open(), 1)
      assert State.snapshot(free).pose == nil
    end
  end

  # The example of docs/plugins.md: a creature that dangles from a branch without any hook.
  defmodule Dangle do
    use Wyram.Ability, state: %{branch: {0.5, 0.0, 0.5}, swing: nil}
    alias Wyram.Ability.Rope

    @impl true
    def move(%{motion: motion, creature: %{position: {x, y, z} = from}} = turn) do
      rope = %Rope{center: turn.state.branch, length: 6.0, gravity: motion.gravity, dt: turn.dt}
      swing = Rope.swing(rope, from, motion.velocity)
      {to_x, to_y, to_z} = swing.place
      velocity = {(to_x - x) / turn.dt, (to_y - y) / turn.dt, (to_z - z) / turn.dt}

      put_in(turn.state.swing, {rope, swing})
      |> Turn.start(:dangle)
      |> Turn.move(velocity: velocity, gravity: 0.0, mode: :swing, carried: true)
    end

    @impl true
    def settle(%{state: %{swing: {rope, swing}}, contact: contact, motion: motion} = turn) do
      velocity = Rope.kept(rope, swing, contact.position, motion.velocity)
      turn |> Turn.move(velocity: velocity) |> Turn.stop()
    end
  end

  test "an ability of a plugin can hang a creature from a rope of its own" do
    body = State.new(%Wyram.Character.Body{}, [%Dangle{}, %Wyram.Ability.Walk{}], {0.5, 0.0, 6.5})
    steps = trace(body, @idle, open(), 500)
    places = for %{position: {x, y, z}} <- steps, do: magnitude({x - 0.5, y, z - 0.5})
    assert Enum.all?(places, &(&1 <= 6.0 + @near))
    {low, high} = steps |> Enum.map(&elem(&1.position, 2)) |> Enum.min_max()
    # Without drag it always comes back to where it began.
    assert low < -5.3 and high > 6.3
    assert Enum.all?(steps, &(speed(&1) ** 2 + 2 * @gravity * elem(&1.position, 1) < 0.01))
  end

  describe "sneaking" do
    test "lets out rope steadily, up to the range of the hook" do
      body = hanging(6.0, @down, @still, range: 14.0)
      from = rope(body).length
      steps = trace(body, %{@shoot | sneaking: true}, open(), 150)
      lengths = Enum.map(steps, &rope(&1).length)
      # A second of rope, less a moment to get going.
      assert Enum.at(lengths, 49) - from > 5.3 and Enum.at(lengths, 49) - from <= 6.0
      assert List.last(lengths) == 14.0
      assert Enum.all?(steps, &(rope_length(&1) <= rope(&1).length + @near))
      # It goes down as fast as the rope, without jerks.
      falls = for body <- Enum.slice(steps, 15..50), do: -elem(body.velocity, 1)
      assert Enum.all?(falls, &(abs(&1 - 6.0) < 0.8))
      assert speed(List.last(steps)) < 0.1

      # Letting go of the key keeps the length.
      kept = body |> trace(%{@shoot | sneaking: true}, open(), 50) |> List.last()
      later = kept |> trace(@shoot, open(), 50) |> List.last()
      assert_in_delta rope(later).length, rope(kept).length, 1.0e-9
      assert_in_delta rope_length(later), rope(kept).length, 0.01
    end

    test "keeps a swing going" do
      swinging = hanging(8.0, @down, {0.0, 0.0, -14.0})
      steps = trace(swinging, %{@shoot | sneaking: true}, open(), 120)
      assert steps |> Enum.drop(60) |> Enum.map(&sideways/1) |> Enum.max() > 8.0
      assert Enum.all?(steps, &(&1.mode == :swing))
    end
  end

  describe "sneaking on the rope" do
    test "never crouches, with or without reeling" do
      for more <- [%{}, %{reeling: true}] do
        body = hanging(6.0, @down, {0.0, 0.0, -9.0}, range: 14.0)
        steps = trace(body, Map.merge(%{@shoot | sneaking: true}, more), open(), 60)
        assert Enum.all?(steps, &(&1.posture == :stand and &1.eye_height == body.eye_height))
      end
    end

    test "ends with the ground or with the rope, and then crouches as ever" do
      sneak = %{@shoot | sneaking: true}
      # Down to the floor on its rope.
      steps = trace(hanging(5.74, @down, @still), sneak, floor(), 200)
      landed = Enum.find_index(steps, & &1.grounded)
      assert landed > 3 and steps |> Enum.take(landed) |> Enum.all?(&(&1.posture == :stand))
      assert List.last(steps).grounded and List.last(steps).posture == :crouch

      # In the air without a rope, as before.
      body = hanging(6.0, @down, @still)
      free = trace(body, %{@release | sneaking: true}, open(), 3)
      assert List.last(free).posture == :crouch

      # On the ground with the hook out, also while the player reels.
      for reeling <- [false, true] do
        standing = hooked(gorge())
        [crouched | _] = steps = trace(standing, %{sneak | reeling: reeling}, gorge(), 5)
        assert crouched.posture == :crouch
        assert Enum.all?(steps, &(&1.position == standing.position))
      end
    end

    test "leaves crawling alone" do
      body = hanging(6.0, @down, @still)
      [flat] = trace(body, %{@shoot | sneaking: true, crawling: true}, open(), 1)
      assert flat.posture == :prone
    end
  end

  describe "letting go" do
    test "with the key of the hook keeps the speed" do
      for ahead <- [-14.0, 14.0], steps <- [1, 6, 10] do
        body = hanging(8.0, @down, {0.0, 0.0, ahead})
        swinging = body |> trace(@shoot, open(), steps) |> List.last()
        [first | _] = flight = trace(swinging, @release, open(), 10)
        assert %{state: :ready} = rope(first)
        {x, y, z} = swinging.velocity
        assert sideways(swinging) > 9.5
        assert close?(first.velocity, {x, y - @gravity * 0.02, z})
        assert_in_delta sideways(List.last(flight)), sideways(swinging), 1.0e-6
        assert Enum.all?(flight, &(&1.mode != :swing))
      end
    end

    test "with a press at the next surface begins the next swing with the same speed" do
      # The second block is ahead of the first one.
      row =
        once(:row, fn
          {0, y, z} when y == 4 and z in [0, -14, -28] -> :stone
          _ -> nil
        end)

      swinging = hanging(8.0, {0.0, -0.9, -0.44}, {0.0, 4.0, -13.0})
      look = toward(swinging, {0.5, 4.5, -13.0})
      [first | _] = steps = trace(swinging, %{look | hook_request: 2}, row, 120)

      # The old rope is gone in the step of the press, and only the fall changes the speed.
      assert %{state: :flying} = rope(first)
      {x, y, z} = swinging.velocity
      assert close?(first.velocity, {x, y - @gravity * 0.02, z})
      flight = Enum.take_while(steps, &(rope(&1).state == :flying))
      assert length(flight) < 30
      assert_in_delta sideways(List.last(flight)), sideways(swinging), 1.0e-6

      # Then it swings on the new one, without a second press.
      again = Enum.drop(steps, length(flight))
      assert Enum.all?(again, &match?(%{state: :attached, hook: {_, _, -13.0}}, rope(&1)))
      assert Enum.any?(again, &(&1.mode == :swing))
      assert again |> Enum.map(&elem(&1.position, 2)) |> Enum.min() < -14.0
    end

    test "at the press, also when that becomes a hold, and then leaves no hook" do
      swinging = hanging(8.0, @down, {0.0, 0.0, -14.0})
      {x, y, z} = swinging.velocity

      for look <- [@idle, toward(swinging, {0.5, 4.0, 0.5})] do
        steps = trace(swinging, %{look | hook_request: 2, hook: true}, open(), 30)
        assert close?(hd(steps).velocity, {x, y - @gravity * 0.02, z})
        assert Enum.all?(steps, &(rope(&1).state in [:waiting, :ready] and &1.mode != :swing))
        assert rope(List.last(steps)).state == :ready
        assert Enum.at(steps, 10) |> sideways() > 8.0
      end
    end

    test "with a new press of jump adds a small kick upward" do
      swinging = hanging(8.0, @down, {0.0, 0.0, -14.0})
      [let_go] = trace(swinging, @release, open(), 1)
      [kicked] = trace(swinging, %{@shoot | jump: true}, open(), 1)
      # The rope has carried it since the last step only, so the press may count now.
      assert %{state: :ready} = rope(kicked)
      {x, y, z} = let_go.velocity
      assert close?(kicked.velocity, {x, y + 6.0, z})
    end

    test "doesn't jump as well when the creature lands right after" do
      # Swinging down this fast it lands in spite of the kick, while a press before the ground still
      # counts for a jump.
      for height <- [0.1, 0.3, 0.5, 1.0, 2.0] do
        steps = trace(low(height), %{@shoot | jump: true}, floor(), 80)
        assert %{state: :ready} = rope(hd(steps))
        landed = Enum.find_index(steps, & &1.grounded)
        assert height > 0.5 or landed < 5
        assert Enum.all?(Enum.drop(steps, landed), & &1.grounded), "#{height} above the floor"
      end
    end

    test "doesn't come with the press that jumps, nor with a late one after an edge" do
      jump = %{@forward | jump: true}
      # Held all the way, the press that jumped never lets go.
      steps = trace(hooked(gorge()), jump, gorge(), 100)
      assert Enum.all?(steps, &(rope(&1).state == :attached))
      assert Enum.any?(steps, &(&1.mode == :swing))

      # Over the edge the rope gets tight at once here, and the press still is a jump.
      close = hooked(gorge(), at: {0.5, 0.0, 0.0}, shoot: %{@shoot | pitch: 1.45})
      edge = Enum.find_index(trace(close, @forward, gorge(), 60), &(!&1.grounded))

      for wait <- 0..12 do
        waited = close |> trace(@forward, gorge(), edge + 1 + wait) |> List.last()
        [pressed] = trace(waited, jump, gorge(), 1)
        jumped = elem(pressed.velocity, 1) > 9.0
        let_go = rope(pressed).state == :ready
        # One of the two and never both, and a jump for as long as it counts.
        assert {wait, jumped, let_go} == {wait, wait < 4, wait >= 4 and waited.mode == :swing}
      end
    end

    test "doesn't come from a press while no rope carries the creature" do
      [jumped] = trace(hooked(gorge()), %{@shoot | jump: true}, gorge(), 1)
      # The first keeps its hook, on a rope that is slack for as long as the jump rises.
      for {input, state} <- [{@shoot, :attached}, {@release, :ready}] do
        risen = jumped |> trace(input, gorge(), 10) |> List.last()
        assert not risen.grounded and risen.mode != :swing and rope(risen).state == state
        [alone] = trace(risen, input, gorge(), 1)
        [pressed] = trace(risen, %{input | jump: true}, gorge(), 1)
        # No kick, no second jump, and the hook still holds.
        assert pressed.velocity == alone.velocity and rope(pressed).state == state
      end
    end

    test "comes with a broken anchor, and the creature flies on" do
      swinging = hanging(8.0, @down, {0.0, 0.0, -14.0})
      gone = once(:gone, fn _ -> nil end)
      flight = trace(swinging, @shoot, gone, 10)
      assert Enum.all?(flight, &(rope(&1).state == :ready))
      assert_in_delta sideways(List.last(flight)), sideways(swinging), 1.0e-6
      assert feet(List.last(flight)) < feet(swinging) - 0.5
    end
  end

  test "extra speed keeps the limits of the body" do
    for {direction, velocity} <- [
          {{0.0, 0.0, 1.0}, {0.0, -40.0, 0.0}},
          {@down, {0.0, 0.0, -30.0}},
          {{1.0, 0.0, 0.0}, {0.0, -40.0, 0.0}}
        ] do
      body = hanging(14.0, direction, velocity)
      steps = trace(body, @forward, open(), 200)
      assert Enum.all?(steps, &(sideways(&1) <= 30.0 + 1.0e-6))
      assert Enum.all?(steps, &(elem(&1.velocity, 1) >= -40.0 and elem(&1.velocity, 1) <= 30.0))
      assert Enum.all?(steps, &(rope_length(&1) <= rope(body).length + @near))
    end
  end

  test "a menu doesn't stop a swing, and pumps nothing" do
    swinging = hanging(8.0, @down, {0.0, 0.0, -14.0})
    menu = %{Input.release(%{@forward | jump: true}) | hook_request: 1}
    steps = trace(swinging, menu, open(), 40)
    idle = trace(swinging, @shoot, open(), 40)
    assert Enum.map(steps, & &1.position) == Enum.map(idle, & &1.position)
  end

  # Has been swinging for a moment under its hook, which holds on to the lower side of a block in the
  # air. The chest is `rope` blocks away from it in this direction, or closer if that is shorter than
  # 1. Then the rope is slack.
  defp hanging(rope, {x, y, z}, velocity, settings \\ []) do
    # A fast hook, so that the creature hardly falls before it holds.
    hook = struct!(%Hook{speed: 400.0, range: 24.0}, settings)
    creature = TestCreature.new({0.5, 4.0 - rope - 0.7 * 1.8, 0.5}, with: [hook])
    held = creature |> trace(%{@shoot | pitch: 1.55}, open(), 20) |> List.last()
    assert held.mode == :swing
    {a, b, c} = rope(held).hook
    far = rope(held).length
    place = {a + x * far, b + y * far - 0.7 * 1.8, c + z * far}
    %{held | position: place, velocity: velocity}
  end

  # Creatures all around their hooks, with ropes that are tight or slack.
  defp somewhere(count) do
    :rand.seed(:exsss, {1, 0, 6})
    random = fn low, high -> low + :rand.uniform() * (high - low) end

    for _ <- 1..count do
      {yaw, pitch, far} = {random.(0.0, 6.3), random.(-1.5, 1.5), random.(0.6, 1.0)}
      level = far * :math.cos(pitch)
      direction = {level * :math.cos(yaw), far * :math.sin(pitch), level * :math.sin(yaw)}
      velocity = {random.(-20.0, 20.0), random.(-35.0, 25.0), random.(-20.0, 20.0)}
      hanging(random.(1.0, 20.0), direction, velocity)
    end
  end

  # Swings down toward a floor this far below.
  defp low(height) do
    creature = hanging((9.0 - 0.7 * 1.8 - height) / 0.6, {0.0, -0.6, 0.8}, {0.0, -12.0, -9.0})
    assert_in_delta feet(creature), height - 5.0, 0.02
    creature
  end

  # Looks at a place from the eyes.
  defp toward(%{position: {x, y, z}, eye_height: eyes}, {to_x, to_y, to_z}) do
    {x, y, z} = {to_x - x, to_y - y - eyes, to_z - z}
    pitch = :math.atan2(y, :math.sqrt(x * x + z * z))
    %{@idle | yaw: :math.atan2(x, -z), pitch: pitch}
  end

  defp push(body, forward, steps),
    do: body |> trace(%{@shoot | forward: forward}, open(), steps) |> List.last()

  # Nothing but the block that a hook holds.
  defp open, do: once(:open, &if(&1 == {0, 4, 0}, do: :stone))

  # The same above a floor.
  defp floor do
    once(:floor, fn
      {0, 4, 0} -> :stone
      {_, y, _} when y < -5 -> :stone
      _ -> nil
    end)
  end

  # A platform that ends at z = 0, a deep gorge in front of it, and a roof over both.
  defp gorge do
    once(:gorge, fn
      {_, y, z} when z >= 0 and y < 0 -> :stone
      {_, y, _} when y < -24 or y == 12 -> :stone
      _ -> nil
    end)
  end

  # Building terrain takes a while, so each test does it once.
  defp once(key, block),
    do: Process.get(key) || block |> TestTerrain.build() |> tap(&Process.put(key, &1))

  # Stands on the ground, with a hook that holds.
  defp hooked(terrain, options \\ []) do
    {position, options} = Keyword.pop(options, :at, {0.5, 0.0, 1.0})
    {shoot, options} = Keyword.pop(options, :shoot, @shoot)
    creature = %{TestCreature.new(position, options) | grounded: true}
    hooked = creature |> trace(shoot, terrain, 40) |> List.last()
    assert %{state: :attached} = rope(hooked)
    hooked
  end

  defp in_air(steps),
    do: steps |> Enum.drop_while(& &1.grounded) |> Enum.take_while(&(!&1.grounded))

  defp pairs(steps), do: Enum.chunk_every(steps, 2, 1, :discard)

  defp rope(creature) do
    [data] = for %{shown: {:rope, data}} <- creature.abilities, do: data
    data
  end

  # From the chest, at the height of a standing creature.
  defp rope_length(%{position: {x, y, z}, body: body} = creature) do
    {a, b, c} = rope(creature).hook
    chest = y + 0.7 * elem(body.postures.stand, 0)
    magnitude({x - a, chest - b, z - c})
  end

  defp feet(%{position: {_, y, _}}), do: y
  defp speed(%{velocity: velocity}), do: magnitude(velocity)
  defp sideways(%{velocity: {x, _, z}}), do: magnitude({x, 0.0, z})
  defp magnitude({x, y, z}), do: :math.sqrt(x * x + y * y + z * z)
  defp close?({x, y, z}, {a, b, c}), do: magnitude({x - a, y - b, z - c}) < 1.0e-6

  # The energy of a unit of mass.
  defp energy(creature), do: speed(creature) ** 2 / 2 + @gravity * feet(creature)

  defp trace(creature, input, terrain, steps) do
    Enum.scan(1..steps, creature, fn _, creature ->
      {:ok, %{me: next}} = Step.advance([{:me, creature, input}], terrain)
      next
    end)
  end
end
