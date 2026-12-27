defmodule Wyram.Engine.CharacterHookTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Fly, Hook, Jump, Roll, Walk}
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.{Native, Surfaces}
  alias Wyram.Plugin.Providers.Surface

  @stone 1
  @slick 2
  @grass 3
  @wood 4

  # Eyes at 1.62 blocks. A yaw of 0 looks along -Z.
  @moves [%Hook{}, %Jump{}, %Walk{}]
  @start {0.5, 0.0, 0.5}
  @idle Input.idle()
  @shoot %{@idle | gadget_request: 1}
  @sky 1.5
  # The second press, while the key is down and when it is up. A tap can be over before its packet comes.
  @press %{@idle | gadget_request: 2, gadget: true}
  @again %{@idle | gadget_request: 2}

  describe "a press of the key" do
    test "shoots a hook that flies to the block the character looks at and holds on there" do
      steps = trace(creature(), @shoot, wall(20), 30)
      ropes = Enum.map(steps, &rope/1)

      flying = Enum.take_while(ropes, &(&1.state == :flying))
      assert length(flying) > 5
      # It leaves the eyes and goes the way the character looks, at the same speed.
      places = for %{hook: {x, y, z}} <- flying, do: {x, y, z}
      assert Enum.all?(places, &match?({0.5, 1.62, _}, &1))
      gaps = for [{_, _, a}, {_, _, b}] <- Enum.chunk_every(places, 2, 1, :discard), do: a - b
      assert Enum.all?(gaps, &(abs(&1 - 60.0 * 0.02) < 1.0e-9))
      assert %{way: {+0.0, +0.0, -1.0}, speed: 60.0, range: 32.0} = hd(flying)

      assert %{state: :attached, hook: {0.5, 1.62, -20.0}, length: 32.0, range: 32.0} =
               List.last(ropes)
    end

    test "aims with the look, also up and to the side" do
      ceiling = terrain(fn {_, y, _} -> if y < 0 or y == 12, do: @stone, else: 0 end)
      up = %{@shoot | yaw: :math.pi() / 2, pitch: 1.0}

      assert %{state: :attached, hook: {x, 12.0, z}} =
               creature() |> run(up, ceiling, 40) |> rope()

      assert_in_delta x, 0.5 + (12.0 - 1.62) / :math.tan(1.0), 1.0e-6
      assert_in_delta z, 0.5, 1.0e-6

      # Turning the head doesn't turn a hook that is on its way.
      started = run(creature(), @shoot, wall(20), 2)
      turned = run(started, %{@shoot | yaw: 1.0}, wall(20), 30)
      assert %{state: :attached, hook: {0.5, 1.62, -20.0}} = rope(turned)
    end

    test "reaches 32 blocks and no further" do
      # The eyes are half a block in front of the block's side.
      near = %{creature() | position: {0.5, 0.0, 0.0}}

      assert %{state: :attached, hook: {0.5, 1.62, -32.0}} =
               near |> run(@shoot, wall(32), 60) |> rope()

      far = %{creature() | position: {0.5, 0.0, 0.01}}
      assert %{state: :ready} = far |> run(@shoot, wall(32), 60) |> rope()

      short = creature([%Hook{range: 10}, %Walk{}])
      assert %{state: :ready, range: 10} = short |> run(@shoot, wall(20), 60) |> rope()
      assert %{state: :attached} = short |> run(@shoot, wall(9), 60) |> rope()
    end

    test "doesn't hold on to a block that refuses hooks, and passes what bodies pass" do
      slick = wall(10, @slick)
      assert %{state: :ready} = creature() |> run(@shoot, slick, 60) |> rope()

      behind_grass =
        terrain(fn
          {_, y, _} when y < 0 -> @stone
          {_, _, -5} -> @grass
          {_, _, -11} -> @stone
          _ -> 0
        end)

      assert %{state: :attached, hook: {_, _, -10.0}} =
               creature() |> run(@shoot, behind_grass, 60) |> rope()
    end

    test "that is a tap lets go of a hook, on its way or on a block, and the next one shoots again" do
      for steps <- [3, 40], down <- [0, 1, 2, 9] do
        shot = run(creature(), @shoot, room(), steps)
        assert rope(shot).state in [:flying, :attached]
        # The count alone does nothing.
        assert rope(run(shot, @shoot, room(), 40)).state == :attached

        # While the key is down it could still become a hold, so the hook stays.
        pressed = if down == 0, do: [shot], else: trace(shot, @press, room(), down)
        assert Enum.all?(pressed, &(rope(&1).state in [:flying, :attached]))
        [first | _] = up = pressed |> List.last() |> trace(@again, room(), 40)
        assert Enum.all?([first | up], &(rope(&1).state == :ready)), inspect({steps, down})

        third = %{@idle | gadget_request: 3, yaw: :math.pi() / 2}
        [next | _] = ropes = up |> List.last() |> trace(third, room(), 40) |> Enum.map(&rope/1)
        # The new one leaves the eyes.
        assert %{state: :flying, hook: {x, 1.62, _}, way: {_, _, _}} = next
        assert_in_delta x - 0.5, 60.0 * 0.02, 1.0e-9
        assert %{state: :attached, hook: {12.0, _, _}} = List.last(ropes)
      end
    end

    test "that is held keeps the hook and reels, for as long as the key is down" do
      # A fifth of a second is the step of the press and 10 more.
      for down <- [11, 12, 60] do
        shot = run(creature(), @shoot, wall(20), 40)
        held = trace(shot, @press, wall(20), down)
        assert Enum.all?(held, &(rope(&1).state == :attached))
        assert held |> Enum.take(10) |> Enum.all?(&(&1.position == shot.position))
        up = held |> List.last() |> trace(@again, wall(20), 60)
        # The end of a hold is no tap.
        assert Enum.all?(up, &(rope(&1).state == :attached))
        # The next press can be a tap again.
        third = %{@idle | gadget_request: 3}
        assert %{state: :ready} = up |> List.last() |> run(third, wall(20), 1) |> rope()
      end

      far = shot = run(creature(), @shoot, wall(20), 40)
      far = run(far, @press, wall(20), 60)
      assert elem(far.position, 2) < elem(shot.position, 2) - 5.0

      # The setting says how long a hold is.
      slow = run(creature([%Hook{hold: 0.6}, %Walk{}]), @shoot, wall(20), 40)

      for {down, state} <- [{28, :ready}, {32, :attached}] do
        up = slow |> run(@press, wall(20), down) |> run(@again, wall(20), 1)
        assert rope(up).state == state
      end
    end

    test "that is held without a hook out shoots at once, and reels as soon as it holds" do
      long = %{@shoot | gadget: true}
      steps = trace(creature(), long, wall(20), 60)
      assert %{state: :flying} = rope(hd(steps))
      caught = Enum.find_index(steps, &(rope(&1).state == :attached))
      assert caught > 10
      assert Enum.at(steps, caught - 1).position == creature().position
      assert elem(Enum.at(steps, caught + 3).velocity, 2) < -1.0
      assert elem(List.last(steps).position, 2) < -5.0
      # Letting the key go ends the reel, and keeps the hook.
      assert steps |> List.last() |> run(@shoot, wall(20), 60) |> rope() |> Map.get(:state) ==
               :attached

      # A hold that hits nothing leaves nothing, until the next press.
      missed = run(creature(), %{long | pitch: @sky}, wall(20), 60)
      assert %{state: :ready} = rope(missed)
      assert missed |> run(long, wall(20), 60) |> rope() |> Map.get(:state) == :ready
    end

    test "counts, also when several come in one step" do
      shot = run(creature(), @shoot, wall(20), 40)

      # They take turns, wherever the creature looks. The first one without a hook out shoots.
      for {body, out} <- [{creature(), 0}, {shot, 1}], more <- 1..4, pitch <- [0.0, @sky] do
        input = %{@idle | gadget_request: presses(body) + more, pitch: pitch}
        state = if rem(more + out, 2) == 1, do: :flying, else: :ready
        assert {more, state} == {more, (body |> run(input, wall(20), 1) |> rope()).state}
      end
    end

    test "that a menu, lost packets or a teleport interrupts neither lets go nor reels" do
      out = &assert Enum.all?(&1, fn body -> rope(body).state in [:flying, :attached] end)

      for steps <- [3, 40] do
        shot = run(creature(), @shoot, wall(20), steps)
        pressed = run(shot, @press, wall(20), 5)

        # A menu and lost packets release all input, which looks like a key that is up. Then the packets
        # come again, with the key up or still down. A press that comes with the menu does nothing.
        for start <- [pressed, shot], input <- [@again, @press] do
          released = trace(start, Input.release(@press), wall(20), 10)
          later = trace(List.last(released), input, wall(20), 40)
          out.(released ++ later)
          assert List.last(later).position == shot.position
        end

        moved = State.teleport(pressed, {2.5, 0.0, 0.5}, {0.0, 0.0}, 1)
        assert Enum.all?(trace(moved, @idle, wall(20), 40), &(rope(&1).state == :ready))
      end
    end

    test "does the same with others in one step as after them" do
      for start <- [creature(), run(creature(), @shoot, wall(20), 40)],
          pitch <- [0.0, @sky],
          count <- 1..4,
          held <- [true, false] do
        # Only the last press can still be held.
        press = &%{@idle | gadget_request: presses(start) + &1, pitch: pitch, gadget: &2}
        together = run(start, press.(count, held), wall(20), 1)
        one = fn i, body -> run(body, press.(i, held and i == count), wall(20), 1) end
        apart = Enum.reduce(1..count, start, one)
        assert {count, held, rope(together).state} == {count, held, rope(apart).state}

        # The key goes up at once, or after a hold.
        for down <- [1, 30] do
          [late, early] =
            for body <- [together, apart] do
              body = run(body, press.(count, held), wall(20), down)
              (body |> run(press.(count, false), wall(20), 60) |> rope()).state
            end

          assert late == early
        end
      end
    end

    test "ends the one before, even when no step saw the key go up" do
      pressed = creature() |> run(@shoot, wall(20), 40) |> run(@press, wall(20), 5)
      third = %{@idle | gadget_request: 3}

      # The second press was a tap, so it let go, and the third one shoots.
      for held <- [true, false] do
        assert %{state: :flying, hook: {0.5, 1.62, -0.7}} =
                 pressed |> run(%{third | gadget: held}, wall(20), 1) |> rope()
      end

      # A press after a hold finds the hook still out.
      reeled = run(pressed, @press, wall(20), 20)
      assert %{state: :attached} = reeled |> run(%{third | gadget: true}, wall(20), 1) |> rope()
      assert %{state: :ready} = reeled |> run(third, wall(20), 1) |> rope()
    end

    test "is seen by each step once, however the packets come" do
      # Eleven presses at a wall, spread over steps in many ways.
      for counts <- [Enum.to_list(1..11), [1, 1, 4, 4, 5, 11], [11, 11], [0, 3, 3, 11]] do
        {ropes, last} =
          Enum.map_reduce(counts, creature(), fn count, body ->
            next = run(body, %{@idle | gadget_request: count, pitch: @sky}, wall(20), 1)
            {rope(next).state, next}
          end)

        # An odd number of presses leaves a hook out.
        assert ropes == Enum.map(counts, &if(rem(&1, 2) == 1, do: :flying, else: :ready))
        assert presses(last) == 11
        # An old packet with a smaller count is no press.
        assert last
               |> run(%{@idle | gadget_request: 10}, wall(20), 1)
               |> rope()
               |> Map.get(:state) ==
                 :flying
      end
    end

    test "does nothing for a creature without the ability" do
      other = creature([%Jump{}, %Walk{}])
      assert Enum.all?(trace(other, @shoot, wall(5), 40), &(State.snapshot(&1).shown == []))
    end

    test "starts a pose, which ends by itself" do
      poses =
        for body <- trace(%{creature() | poses: %{"shoot" => "test:shoot"}}, @shoot, wall(20), 40),
            do: State.snapshot(body).pose

      assert %{id: "test:shoot", seconds: _} = hd(poses)
      assert List.last(poses) == nil
    end
  end

  test "opening a menu keeps the hook, and shoots none" do
    menu = Input.release(%{@shoot | gadget: true})
    refute menu.gadget
    assert %{state: :ready} = creature() |> run(menu, wall(5), 40) |> rope()

    for steps <- [3, 40] do
      shot = run(creature(), @shoot, wall(20), steps)
      assert %{state: :attached} = shot |> run(menu, wall(20), 40) |> rope()
    end
  end

  test "a hook alone does nothing to the character" do
    inputs = [
      %{@shoot | forward: 1.0, right: 0.3, running: true},
      %{@shoot | forward: 1.0, jump: true, yaw: 2.0},
      %{@shoot | right: -1.0}
    ]

    path = fn abilities, count ->
      Enum.flat_map_reduce(inputs, creature(abilities), fn input, body ->
        steps = trace(body, %{input | gadget_request: count}, wall(20), 60)
        {Enum.map(steps, &{&1.position, &1.velocity, &1.mode, &1.action}), List.last(steps)}
      end)
    end

    {with_hook, last} = path.(@moves, 1)
    assert %{state: :attached} = rope(last)
    assert {^with_hook, _} = path.([%Jump{}, %Walk{}], 0)
  end

  describe "a hook lets go" do
    test "when its block breaks or becomes another one" do
      shot = run(creature(), @shoot, wall(20), 40)

      for block <- [0, @grass, @slick, @wood],
          do: assert(%{state: :ready} = shot |> run(@shoot, wall(20, block), 1) |> rope())

      assert %{state: :attached} = shot |> run(@shoot, wall(20), 1) |> rope()
    end

    test "when the terrain it holds or flies through isn't there" do
      gone = terrain(&wall_at(&1, 20, @stone), fn {_, _, cz} -> cz >= -1 end)
      shot = run(creature(), @shoot, wall(20), 40)
      assert %{state: :ready} = shot |> run(@shoot, gone, 1) |> rope()
      assert %{state: :ready} = creature() |> run(@shoot, gone, 40) |> rope()
    end

    test "when the character is teleported" do
      shot = run(creature(), @shoot, wall(20), 40)
      moved = State.teleport(shot, {2.5, 0.0, 0.5}, {0.0, 0.0}, 1)
      assert State.snapshot(moved).shown == []
      assert %{state: :ready} = moved |> run(@idle, wall(20), 5) |> rope()
      # Counting starts again too.
      assert %{state: :flying} = moved |> run(@shoot, wall(20), 5) |> rope()
    end
  end

  describe "a rope at its full length" do
    test "holds the character back on the ground, and only there" do
      # The anchor is 8 blocks north, so the rope is tight a bit more than 1 block to the south.
      tied = tied(%Hook{range: 10})
      south = %{@shoot | forward: -1.0}
      steps = trace(tied, south, wall(8), 200)
      assert Enum.all?(steps, &(&1.grounded and rope_length(&1) <= 10.0 + 1.0e-5))
      held = List.last(steps)
      assert_in_delta rope_length(held), 10.0, 0.01
      assert_in_delta elem(held.position, 0), 0.5, 1.0e-6
      assert speed(held) < 0.01
      assert %{state: :attached} = rope(held)

      # Nothing pulls it back, and it can walk around the anchor, jump and come closer.
      assert run(held, @shoot, wall(8), 100).position == held.position
      aside = run(held, %{@shoot | right: 1.0, forward: -0.2}, wall(8), 100)
      assert elem(aside.position, 0) > 4.0
      assert rope_length(aside) <= 10.0 + 1.0e-5
      jumped = trace(held, %{@shoot | jump: true}, wall(8), 30)
      assert jumped |> Enum.map(&elem(&1.position, 1)) |> Enum.max() > 0.5
      closer = run(held, %{@shoot | forward: 1.0}, wall(8), 60)
      assert rope_length(closer) < 6.0

      # Without the hook it walks on.
      free = run(held, %{south | gadget_request: 2}, wall(8), 100)
      assert elem(free.position, 2) > elem(held.position, 2) + 5.0
    end

    test "holds a fall, and never lifts or pulls" do
      # A platform that ends at z = 2, with nothing but air below.
      cliff =
        terrain(fn
          {_, y, z} when y < 0 and z < 2 -> if y == -1, do: @stone, else: 0
          {_, _, -9} -> @stone
          _ -> 0
        end)

      tied = run(creature([%Hook{range: 14}, %Jump{}, %Walk{}]), @shoot, cliff, 40)
      steps = trace(tied, %{@shoot | forward: -1.0}, cliff, 300)
      assert Enum.all?(steps, &(rope_length(&1) <= 14.0 + 1.0e-5))
      fallen = List.last(steps)
      refute fallen.grounded

      # The rope locks where the creature leaves the ground, so it doesn't fall to the end of the range.
      assert elem(fallen.position, 1) < -0.5
      assert rope_length(fallen) < 11.0
      heights = Enum.map(steps, &elem(&1.position, 1))
      assert heights == Enum.sort(heights, :desc)

      # It hangs still, without a speed that would show a fall.
      still = trace(fallen, @shoot, cliff, 100)
      assert Enum.all?(still, &(distance(&1.position, fallen.position) < 1.0e-4))
      assert speed(List.last(still)) < 0.01

      # Letting go drops it.
      assert elem(run(fallen, @again, cliff, 10).position, 1) < elem(fallen.position, 1) - 0.5
    end

    test "holds while the character rolls, hangs in the air or flies" do
      roll = [%Hook{range: 10}, %Roll{}, %Walk{}]
      rolling = %{@shoot | forward: -1.0, rolling: true}
      steps = trace(tied(roll), rolling, wall(8), 100)
      assert Enum.any?(steps, &(&1.action != nil))
      assert Enum.all?(steps, &(rope_length(&1) <= 10.0 + 1.0e-5))

      fly = [%Fly{}, %Hook{range: 10}, %Walk{}]
      flying = %{@shoot | forward: -1.0, flight_request: 1, jump: true}
      steps = trace(tied(fly), flying, wall(8), 200)
      last = List.last(steps)
      assert last.mode == :fly
      assert elem(last.position, 1) > 3.0
      assert Enum.all?(steps, &(rope_length(&1) <= 10.0 + 1.0e-5))
      # It can still fly back.
      back = run(last, %{flying | forward: 1.0, jump: false}, wall(8), 40)
      assert rope_length(back) < 8.0
    end

    test "gives way in front of a wall instead of ending inside of it" do
      corner =
        terrain(fn
          {_, y, _} when y < 0 -> @stone
          {2, _, _} -> @stone
          {_, _, -9} -> @stone
          _ -> 0
        end)

      tied = run(creature([%Hook{range: 10}, %Jump{}, %Walk{}]), @shoot, corner, 40)

      for input <- [%{@shoot | forward: -1.0, right: 1.0}, %{@shoot | right: 1.0, jump: true}] do
        steps = trace(tied, input, corner, 200)
        assert Enum.all?(steps, &(rope_length(&1) <= 10.0 + 1.0e-5))
        assert Enum.all?(steps, &(elem(&1.position, 0) <= 2.0 - 0.28 + 1.0e-9))
      end
    end
  end

  test "hooks of many creatures share the terrain call of their phase" do
    test = self()
    wall = wall(20)

    collision = fn batch ->
      send(test, {:batch, Enum.count(batch, &(elem(&1, 0) == :ray)), length(batch)})
      wall.(batch)
    end

    entries = for id <- 1..6, do: {id, creature(), if(id > 2, do: @shoot, else: @idle)}
    assert {:ok, _} = Step.advance(entries, collision)
    assert_received {:batch, 4, 4}
    assert_received {:batch, 0, 6}
    refute_received {:batch, _, _}
  end

  defp creature(abilities \\ @moves),
    do: %{State.new(%Body{}, abilities, @start) | grounded: true}

  # A creature whose hook holds on to a wall 8 blocks away.
  defp tied(%Hook{} = hook), do: tied([hook, %Jump{}, %Walk{}])

  defp tied(abilities) do
    tied = run(creature(abilities), @shoot, wall(8), 40)
    assert %{state: :attached} = rope(tied)
    tied
  end

  # The rope ends at the height of a standing chest.
  defp rope_length(%{position: {x, y, z}} = creature),
    do: distance({x, y + 0.7 * 1.8, z}, rope(creature).hook)

  defp distance({x, y, z}, {a, b, c}),
    do: :math.sqrt((x - a) ** 2 + (y - b) ** 2 + (z - c) ** 2)

  defp speed(%{velocity: velocity}), do: distance(velocity, {0.0, 0.0, 0.0})

  # How many presses a creature has seen.
  defp presses(creature) do
    [count] = for %{ability: Hook, state: %{request: count}} <- creature.abilities, do: count
    count
  end

  defp rope(creature) do
    [{:rope, data}] = for %{shown: {:rope, _} = shown} <- creature.abilities, do: shown
    data
  end

  defp run(creature, input, collision, steps),
    do: creature |> trace(input, collision, steps) |> List.last()

  defp trace(creature, input, collision, steps) do
    Enum.scan(1..steps, creature, fn _, creature ->
      {:ok, %{me: next}} = Step.advance([{:me, creature, input}], collision)
      next
    end)
  end

  # Ground, a wall 20 blocks to the north and one 12 blocks to the east.
  defp room do
    terrain(fn
      {_, y, _} when y < 0 -> @stone
      {12, _, _} -> @stone
      {_, _, -21} -> @stone
      _ -> 0
    end)
  end

  # Ground, and a wall whose near side is some blocks north of z = 0.
  defp wall(distance, block \\ @stone), do: terrain(&wall_at(&1, distance, block))
  defp wall_at({_, y, _}, _, _) when y < 0, do: @stone
  defp wall_at({_, _, z}, distance, block), do: if(z == -distance - 1, do: block, else: 0)

  defp terrain(block, loaded \\ fn _ -> true end) do
    chunks =
      for cx <- -1..1, cy <- -1..1, cz <- -3..1, loaded.({cx, cy, cz}) do
        data =
          for y <- 0..15,
              z <- 0..15,
              x <- 0..15,
              into: <<>>,
              do: <<block.({cx * 16 + x, cy * 16 + y, cz * 16 + z})::little-16>>

        {{cx, cy, cz}, data}
      end

    &Native.sweep_bodies(chunks, &1, [@grass], surfaces())
  end

  defp surfaces do
    full = Map.new(Surface.sides(), &{&1, 0.0})

    names = %{
      "test:stone" => @stone,
      "test:slick" => @slick,
      "test:grass" => @grass,
      "test:wood" => @wood
    }

    blocks =
      for {name, _} <- names,
          do: %{
            id: name,
            descriptor: %{surface: %{slipperiness: full, hooks: name != "test:slick"}}
          }

    Surfaces.table(blocks, names)
  end
end
