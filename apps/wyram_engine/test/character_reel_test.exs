defmodule Wyram.Engine.CharacterReelTest do
  use ExUnit.Case, async: true

  alias Wyram.Ability.Hook
  alias Wyram.Character.{Input, State, Step}
  alias Wyram.{TestCreature, TestTerrain}

  # Rounding, in blocks and in blocks per second.
  @near 1.0e-5
  @gravity 36.0
  @reel 14.0
  @least 0.3
  @spin 4.0
  @idle Input.idle()
  @hold %{@idle | gadget_request: 1}
  # The key of the hook. Here it reels in the step after its press.
  @pull %{@idle | gadget_request: 2, gadget: true}
  @quick 0.02
  @let_go %{@idle | gadget_request: 3, pitch: -0.4}

  describe "reeling from the ground" do
    test "lifts the creature off at once and takes it to the hook" do
      # The hook is straight above, a few blocks ahead, or far ahead.
      for {pitch, moment} <- [{1.55, 3}, {1.2, 3}, {0.9, 4}] do
        body = hooked({0.5, 0.0, 0.5}, hall(), pitch: pitch)
        [_ | steps] = trace(body, @pull, hall(), 201)
        refute Enum.at(steps, moment).grounded
        # A fifth of a second later it comes at full speed.
        closer = rope_length(Enum.at(steps, 10)) - rope_length(Enum.at(steps, 11))
        assert_in_delta closer / 0.02, @reel, 0.5
        assert Enum.all?(pairs([body | steps]), fn [a, b] -> nearer?(a, b) end)
        assert feet(List.last(steps)) > 9.0
      end
    end

    test "drags it along the ground to a hook that is low and far, without landing over and over" do
      body = hooked({0.5, 0.0, 12.5}, hall(), pitch: 0.4)
      assert feet_to_hook(body) > 20.0
      steps = trace(body, @pull, hall(), 200)
      assert steps |> tl() |> Enum.all?(&(&1.mode == :swing))
      # It touches the ground once at most, and slides on from there.
      landings =
        Enum.chunk_by(steps, & &1.transition) |> Enum.count(&(hd(&1).transition == :landing))

      assert landings <= 1
      assert feet(List.last(steps)) > 9.0
    end

    test "is up to the player: a creature that doesn't reel walks and jumps as before" do
      body = hooked({0.5, 0.0, 0.5}, hall(), pitch: 1.2)
      assert Enum.all?(trace(body, @hold, hall(), 50), &(&1.position == body.position))

      # Without a hook on a block reeling does nothing.
      free = %{TestCreature.new({0.5, 0.0, 0.5}) | grounded: true}
      walk = %{@idle | forward: 1.0}

      [with_key, without] =
        for key <- [true, false], do: trace(free, %{walk | gadget: key}, hall(), 40)

      assert Enum.map(with_key, & &1.position) == Enum.map(without, & &1.position)
    end

    test "goes with a jump: the press still jumps, and a later one lets go" do
      body = hooked({0.5, 0.0, 0.5}, hall(), pitch: 1.2)
      [jumped | rest] = trace(body, %{@pull | jump: true}, hall(), 10)
      assert elem(jumped.velocity, 1) > 9.0
      assert Enum.all?([jumped | rest], &(rope(&1).state == :attached))

      # The reel lifts it, and a press in the first moment lets go with a kick.
      lifted = body |> trace(@pull, hall(), 3) |> List.last()
      [kicked] = trace(lifted, %{@pull | jump: true}, hall(), 1)
      assert rope(kicked).state == :ready
      assert elem(kicked.velocity, 1) > elem(lifted.velocity, 1) + 5.0
    end
  end

  describe "the end of a reel" do
    test "is a creature at rest at its hook" do
      # Below a roof, at a wall, and behind a beam in the air, which it swings under.
      for {terrain, position, look, most} <- [
            {hall(), {0.5, 0.0, 0.5}, [pitch: 1.2], 0.6},
            {hall(), {0.5, 0.0, 0.5}, [pitch: 0.7, yaw: 0.8], 0.6},
            {cliff(), {0.5, 0.0, 6.5}, [pitch: 0.9], 0.4},
            {pillar(), {0.5, 0.0, 8.5}, [pitch: 0.807], 1.3}
          ] do
        body = hooked(position, terrain, look)
        steps = trace(body, @pull, terrain, 400)
        assert Enum.all?(steps, &free?(&1, terrain))
        resting = Enum.drop(steps, 300)
        {place, near} = {hd(resting).position, rope_length(hd(resting))}
        assert near < most, inspect({look, near})
        # No jitter: it doesn't move, and has no speed that would show.
        assert Enum.all?(resting, &(distance(&1.position, place) < 0.02)), inspect(look)
        assert Enum.all?(resting, &(speed(&1) < 0.5)), inspect(look)
      end
    end

    test "comes smoothly when the player stops, and the rope holds there" do
      body = hanging(12.0, {0.0, -1.0, 0.0}, {0.0, 0.0, 0.0})
      moving = body |> trace(@pull, open(), 25) |> List.last()
      assert_in_delta elem(moving.velocity, 1), @reel, 0.1
      steps = trace(moving, @hold, open(), 100)
      # It stops within about a block and stays.
      assert feet(List.last(steps)) - feet(moving) < 1.6
      assert Enum.all?(pairs(steps), fn [a, b] -> feet(b) >= feet(a) - 1.0e-3 end)
      assert speed(List.last(steps)) < 0.01
    end

    test "never goes past the shortest rope, nor pulls on one that is shorter" do
      for least <- [0.3, 3.0, 8.0], from <- [2.0, 12.0] do
        body = hanging(from, {0.0, -1.0, 0.0}, {0.0, 0.0, 0.0}, least: least)
        steps = trace(body, @pull, open(), 150)
        lengths = Enum.map(steps, &rope(&1).length)
        assert Enum.all?(lengths, &(&1 >= min(least, rope(body).length) - 1.0e-9))
        # The head can touch the block before that.
        assert_in_delta List.last(lengths), max(0.55, min(least, from)), 0.06
      end
    end
  end

  describe "terrain in the way" do
    test "stops the creature where it is closest, and never lets it through" do
      # A ceiling between the creature and the hook, which holds on to the block behind it.
      for {x, z} <- [{0.5, 4.5}, {3.5, 2.5}, {-4.5, 0.5}] do
        body = past_ceiling({x, 0.0, z})
        steps = trace(body, @pull, ceiling(), 400)
        assert Enum.all?(steps, &free?(&1, ceiling()))
        assert Enum.all?(steps, &(feet(&1) <= 5.0 - 1.8 + @near))
        resting = Enum.drop(steps, 200)
        {hook_x, _, hook_z} = rope(body).hook

        for %{position: {x, y, z}} <- resting do
          assert_in_delta y, 5.0 - 1.8, 1.0e-3
          assert_in_delta x, hook_x, 0.02
          assert_in_delta z, hook_z, 0.02
        end

        # The rope is only as short as the creature could come closer. So it isn't thrown when the
        # player stops, or when the way gets free.
        assert Enum.all?(resting, &(abs(rope(&1).length - rope_length(&1)) < 0.03))
        [first | _] = trace(List.last(resting), @pull, open(), 3)
        assert speed(first) < @reel + 1.0
      end
    end
  end

  describe "reeling during a swing" do
    test "makes it faster as the rope gets shorter, and slower again as it gets longer" do
      swinging = hanging(12.0, {0.0, -1.0, 0.0}, {0.0, 0.0, -12.0})
      steps = trace(swinging, @pull, open(), 12)
      reeled = List.last(steps)
      coasting = swinging |> trace(@hold, open(), 12) |> List.last()
      assert rope(reeled).length < 10.5
      assert around(reeled) > around(coasting) + 1.0
      # What it gains is what the shorter rope explains.
      assert around(reeled) * rope_length(reeled) <= around(swinging) * 12.0 + 1.0e-6
    end

    test "adds only its own work, whatever the start" do
      for body <- somewhere(120), pushes <- [0.0, 1.0] do
        [body] = trace(body, @pull, open(), 1)
        # Its hands can find the edge of the block, which ends the swing.
        steps =
          body
          |> trace(%{@pull | forward: pushes, yaw: 0.7}, open(), 100)
          |> Enum.take_while(&(&1.mode == :swing))

        for [before, next] <- pairs([body | steps]) do
          assert nearer?(before, next)
          assert rope(next).length >= min(@least, rope(before).length) - 1.0e-9

          assert elem(next.velocity, 1) >= -40.0 - @near and
                   elem(next.velocity, 1) <= 30.0 + @near

          {x, _, z} = next.velocity
          assert :math.sqrt(x * x + z * z) <= 30.0 + @near

          # The player's pushes have a rule of their own.
          if pushes == 0.0 and next.mode == :swing and
               next.contact.blocked == {false, false, false} do
            assert energy(next) <= allowed(before, next) + 1.0e-9 * (1 + abs(energy(before)))
          end
        end
      end
    end

    test "ends without a whirl around the hook" do
      for body <- somewhere(60) do
        steps = trace(body, @pull, open(), 300)
        late = Enum.drop(steps, 200)
        assert Enum.all?(late, &(around(&1) < 9.0)), inspect({body.position, body.velocity})
      end
    end
  end

  describe "letting go while reeling" do
    test "keeps the speed, and jump adds its kick" do
      for start <- [{0.0, 0.0, 0.0}, {0.0, 0.0, -12.0}] do
        body = hanging(14.0, {0.0, -1.0, 0.0}, start)
        reeled = body |> trace(@pull, open(), 20) |> List.last()
        assert speed(reeled) > @reel - 0.5
        {x, y, z} = reeled.velocity
        [free | _] = trace(reeled, @let_go, open(), 1)
        assert rope(free).state == :ready
        # The air brakes a slow flight without a key a little, as after any jump.
        assert_in_delta elem(free.velocity, 1), y - @gravity * 0.02, 1.0e-6
        assert distance(free.velocity, {x, y - @gravity * 0.02, z}) < 0.25
        [kicked] = trace(reeled, %{@pull | jump: true}, open(), 1)
        assert rope(kicked).state == :ready
        assert_in_delta elem(kicked.velocity, 1), elem(free.velocity, 1) + 6.0, 1.0e-6
      end
    end

    test "goes on to the next surface, and reels there" do
      row = once(:row, fn at -> if at in [{0, 4, 0}, {0, 4, -12}], do: :stone end)
      body = hanging(14.0, {0.0, -1.0, 0.0}, {0.0, 0.0, -12.0})
      reeled = body |> trace(@pull, row, 20) |> List.last()
      # A tap lets go, and the next press shoots and reels.
      next = %{toward(reeled, {0.5, 4.5, -11.0}) | gadget_request: 4, gadget: true}
      steps = trace(reeled, next, row, 200)
      assert %{state: :flying} = rope(hd(steps))
      assert speed(hd(steps)) > speed(reeled) - 1.0
      assert %{state: :attached, hook: {_, _, -11.0}} = rope(List.last(steps))
      # The block is above its head there.
      assert rope_length(List.last(steps)) < 1.1
    end
  end

  test "does nothing while the key stays down after a jump let go of the hook" do
    body = hanging(14.0, {0.0, -1.0, 0.0}, {0.0, 0.0, -12.0})
    reeled = body |> trace(@pull, open(), 20) |> List.last()
    [free] = trace(reeled, %{@pull | jump: true}, open(), 1)

    [with_key, without] =
      for key <- [true, false], do: trace(free, %{@pull | gadget: key}, open(), 40)

    assert Enum.map(with_key, & &1.position) == Enum.map(without, & &1.position)
    assert Enum.all?(with_key, &(&1.mode != :swing and rope(&1).state == :ready))
  end

  describe "an edge at the end" do
    test "can be grabbed and climbed, as high as the hook is" do
      # Twenty blocks up, with the hook anywhere in the upper half of the last block.
      for height <- [19.55, 19.75, 19.95] do
        body = hooked_to({0.5, 0.0, 4.5}, {0.5, height, 0.0}, tower())
        reel = %{@pull | forward: 1.0}
        steps = trace(body, reel, tower(), 200)
        assert Enum.all?(steps, &free?(&1, tower()))
        grabbed = Enum.find_index(steps, &match?(%{kind: :hang}, &1.action))
        assert grabbed, "no grab with the hook at #{height}"
        assert grabbed < 110
        hanging = List.last(steps)
        assert %{kind: :hang, phase: :hold} = hanging.action
        up = trace(hanging, %{reel | jump: true}, tower(), 60)
        assert %{grounded: true} = top = Enum.at(up, 45)
        assert_in_delta feet(top), 20.0, 1.0e-6
      end
    end

    test "is also in reach of the kick, from anywhere in the last block" do
      for height <- [19.05, 19.3, 19.5] do
        body = hooked_to({0.5, 0.0, 4.5}, {0.5, height, 0.0}, tower())
        reel = %{@pull | forward: 1.0}
        there = body |> trace(reel, tower(), 130) |> List.last()
        steps = trace(there, %{reel | jump: true}, tower(), 60)
        assert Enum.any?(steps, &(&1.grounded and abs(feet(&1) - 20.0) < 1.0e-6)), "#{height}"
      end
    end
  end

  test "reeling and letting out rope cancel each other out" do
    both = %{@pull | sneaking: true}
    standing = hooked({0.5, 0.0, 0.5}, hall(), pitch: 1.2)
    assert Enum.all?(trace(standing, both, hall(), 50), &(&1.position == standing.position))

    start = hanging(8.0, {0.0, -1.0, 0.0}, {0.0, 0.0, -10.0})
    [swinging] = trace(start, @pull, open(), 1)
    steps = trace(swinging, both, open(), 60)
    assert Enum.all?(steps, &(abs(rope(&1).length - rope(swinging).length) < 1.0e-9))

    assert Enum.map(steps, & &1.position) ==
             start |> trace(@hold, open(), 61) |> tl() |> Enum.map(& &1.position)
  end

  test "a menu stops the reel" do
    body = hanging(12.0, {0.0, -1.0, 0.0}, {0.0, 0.0, 0.0})
    moving = body |> trace(@pull, open(), 20) |> List.last()
    steps = trace(moving, Input.release(@pull), open(), 100)
    assert speed(List.last(steps)) < 0.01
    assert rope(List.last(steps)).state == :attached
    assert feet(List.last(steps)) - feet(moving) < 1.6
  end

  test "a reel has a pose, which follows the hook like that of a swing" do
    body = %{
      hooked({0.5, 0.0, 0.5}, hall(), pitch: 0.9)
      | poses: %{"reel" => "a:r", "swing" => "a:s"}
    }

    [_ | [first | _] = steps] = trace(body, @pull, hall(), 21)
    assert %{id: "a:r", part: part} = State.snapshot(first).pose
    assert part > 0.7
    assert Enum.all?(steps, &(State.snapshot(&1).pose.id == "a:r"))
    # At the hook it hangs upright, also with its side to a wall.
    there =
      hooked({0.5, 0.0, 6.5}, cliff(), pitch: 0.9) |> trace(@pull, cliff(), 200) |> List.last()

    there = %{there | poses: %{"reel" => "a:r"}}
    assert_in_delta State.snapshot(there).pose.part, 0.5, 0.1
    after_it = steps |> List.last() |> trace(@hold, hall(), 30) |> List.last()
    assert State.snapshot(after_it).pose.id == "a:s"
  end

  # The energy that a step may leave: what it had around the hook, times the square of how much shorter
  # the rope got, with the lift and the speed of the reel. And no more than the fastest turn.
  defp allowed(before, next) do
    {far, length} = {rope_length(before), max(rope(next).length, 1.0e-3)}
    # A rope that gets tight can turn a fall sideways as well.
    speed = :math.sqrt(around(before) ** 2 + max(away(before), 0.0) ** 2)
    faster = min(speed * far / length, max(@spin * length, speed * length / far))
    lifted = @gravity * (far - length)
    inward = max(@reel, -away(before)) ** 2 / 2
    # Without a pull it flies on with all that it has.
    max(faster ** 2 / 2 + inward + @gravity * feet(before) + lifted, energy(before))
  end

  defp nearer?(before, next), do: rope_length(next) <= rope_length(before) + @near

  # Stands on the ground with a hook that holds where it looks.
  defp hooked(position, terrain, look) do
    shoot = Map.merge(@hold, Map.new(look))

    held =
      %{TestCreature.new(position, with: [%Hook{hold: @quick}]) | grounded: true}
      |> trace(shoot, terrain, 40)
      |> List.last()

    assert %{state: :attached} = rope(held)
    assert held.grounded
    held
  end

  defp hooked_to(position, place, terrain) do
    look = position |> TestCreature.new() |> toward(place)
    hooked(position, terrain, yaw: look.yaw, pitch: look.pitch)
  end

  # Has been on its rope for a moment, below a single block in the air. The chest is `rope` blocks away
  # from the hook in this direction.
  defp hanging(rope, {x, y, z}, velocity, settings \\ []) do
    hook = struct!(%Hook{speed: 400.0, range: 24.0, hold: @quick}, settings)
    creature = TestCreature.new({0.5, 4.0 - rope - 0.7 * 1.8, 0.5}, with: [hook])
    held = creature |> trace(%{@hold | pitch: 1.55}, open(), 20) |> List.last()
    assert held.mode == :swing
    {a, b, c} = rope(held).hook
    far = rope(held).length
    %{held | position: {a + x * far, b + y * far - 0.7 * 1.8, c + z * far}, velocity: velocity}
  end

  # Creatures all around their hooks, but not in the block that holds them.
  defp somewhere(count) do
    :rand.seed(:exsss, {1, 0, 7})
    random = fn low, high -> low + :rand.uniform() * (high - low) end

    for _ <- 1..count do
      {yaw, pitch, far} = {random.(0.0, 6.3), random.(-1.5, 0.6), random.(0.6, 1.0)}
      level = far * :math.cos(pitch)
      direction = {level * :math.cos(yaw), far * :math.sin(pitch), level * :math.sin(yaw)}
      velocity = {random.(-20.0, 20.0), random.(-35.0, 25.0), random.(-20.0, 20.0)}
      hanging(random.(3.0, 20.0), direction, velocity)
    end
  end

  # A hook above a closed ceiling: it was shot through a hole that is gone.
  defp past_ceiling(position) do
    body = hooked_to({0.5, 0.0, 0.5}, {0.5, 9.0, 0.5}, high_roof())
    %{body | position: position}
  end

  # A roof 12 blocks up, over the ground.
  defp hall do
    once(:hall, fn {_, y, _} -> if y < 0 or y == 12, do: :stone end)
  end

  defp high_roof, do: once(:high_roof, fn {_, y, _} -> if y < 0 or y == 9, do: :stone end)
  defp ceiling, do: once(:ceiling, fn {_, y, _} -> if y < 0 or y in [5, 9], do: :stone end)

  # A cliff without an end that is in reach, and one that is 20 blocks high.
  defp cliff, do: once(:cliff, fn {_, y, z} -> if y < 0 or z < 0, do: :stone end)

  defp tower,
    do: once(:tower, fn {_, y, z} -> if y < 0 or (z < 0 and y < 20), do: :stone end)

  # A single block in the air, met from the side.
  defp pillar, do: once(:pillar, fn {_, y, z} -> if y < 0 or {y, z} == {10, -1}, do: :stone end)

  defp open, do: once(:open, &if(&1 == {0, 4, 0}, do: :stone))

  # Building terrain takes a while, so each test does it once.
  defp once(key, block),
    do: Process.get(key) || block |> TestTerrain.build() |> tap(&Process.put(key, &1))

  # Whether the body has room where it is.
  defp free?(%State{} = body, terrain) do
    {:ok, [result]} = terrain.([{body.position, {0.0, 0.0, 0.0}, body.radius, body.height}])
    elem(result, 0) == body.position
  end

  defp toward(%{position: {x, y, z}, eye_height: eyes}, {to_x, to_y, to_z}) do
    {x, y, z} = {to_x - x, to_y - y - eyes, to_z - z}
    pitch = :math.atan2(y, :math.sqrt(x * x + z * z))
    %{@idle | yaw: :math.atan2(x, -z), pitch: pitch}
  end

  defp pairs(steps), do: Enum.chunk_every(steps, 2, 1, :discard)

  defp rope(creature) do
    [data] = for %{shown: {:rope, data}} <- creature.abilities, do: data
    data
  end

  # From the hook to the chest.
  defp line(%{position: {x, y, z}, body: body} = creature) do
    {a, b, c} = rope(creature).hook
    {x - a, y + 0.7 * elem(body.postures.stand, 0) - b, z - c}
  end

  defp rope_length(creature), do: creature |> line() |> magnitude()
  defp feet_to_hook(%{position: place} = creature), do: distance(place, rope(creature).hook)

  # The speed away from the hook, and the one around it.
  defp away(creature) do
    {x, y, z} = line(creature)
    {a, b, c} = creature.velocity
    (x * a + y * b + z * c) / max(rope_length(creature), 1.0e-6)
  end

  defp around(creature), do: :math.sqrt(max(speed(creature) ** 2 - away(creature) ** 2, 0.0))

  defp energy(creature), do: speed(creature) ** 2 / 2 + @gravity * feet(creature)
  defp feet(%{position: {_, y, _}}), do: y
  defp speed(%{velocity: velocity}), do: magnitude(velocity)
  defp distance({x, y, z}, {a, b, c}), do: magnitude({x - a, y - b, z - c})
  defp magnitude({x, y, z}), do: :math.sqrt(x * x + y * y + z * z)

  defp trace(creature, input, terrain, steps) do
    Enum.scan(1..steps, creature, fn _, creature ->
      {:ok, %{me: next}} = Step.advance([{:me, creature, input}], terrain)
      next
    end)
  end
end
