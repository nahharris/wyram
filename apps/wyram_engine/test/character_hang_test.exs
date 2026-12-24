defmodule Wyram.Engine.CharacterHangTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias Wyram.Ability.{Hang, Jump, Roll, Sneak, Walk, WallSlide}
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.Native

  # The body of Wyram's dwarves. Their eyes are 1.125 blocks above their feet.
  @dwarf %Body{
    radius: 0.375,
    postures: %{stand: {1.375, 1.125}, crouch: {1.25, 0.875}, prone: {0.875, 0.5}}
  }
  @moves [%Roll{}, %WallSlide{}, %Hang{}, %Jump{}, %Sneak{}, %Walk{}]

  # Looking along +X, at the wall that every terrain here has from x = 1 on.
  @idle %{Input.idle() | yaw: :math.pi() / 2}
  @toward %{@idle | forward: 1.0}
  @jump %{@toward | jump: true}
  @away %{@idle | yaw: -:math.pi() / 2}

  describe "a jump at an edge" do
    test "grabs it, and the character hangs there for as long as the player likes" do
      for height <- 2..3 do
        hanging = hang(height)
        {x, feet, z} = hanging.position
        assert_in_delta x, 0.625, 1.0e-6
        assert_in_delta z, 0.5, 1.0e-6
        # The eyes are just above the edge.
        eyes = feet + hanging.eye_height
        assert eyes > height and eyes < height + 0.25
        assert %{grounded: false, posture: :stand} = hanging
        assert hanging.velocity == {0.0, 0.0, 0.0}

        for input <- [@idle, %{@idle | forward: -1.0}, %{@idle | yaw: 0.0, pitch: 1.0}],
            do: assert(run(hanging, input, wall(height), 500).position == hanging.position)
      end
    end

    test "also stops there when Space is released while forward stays held" do
      hopped = {0.5, 0.0, 0.5} |> standing() |> run(@jump, wall(2), 3)
      waiting = run(hopped, @toward, wall(2), 60)
      assert phase(waiting) == :hold
      assert run(waiting, @toward, wall(2), 500).position == waiting.position
      # Now Space is enough.
      assert_in_delta top(run(waiting, @jump, wall(2), 60)), 2.0, 1.0e-6
    end

    test "reaches as far as the ability allows, measured from the ground the jump started from" do
      for {reach, height} <- [{3, 4}, {2, 3}, {1.5, 2}] do
        abilities = List.replace_at(@moves, 2, %Hang{reach: reach})
        steps = {0.5, 0.0, 0.5} |> standing(abilities) |> trace(@jump, wall(height), 60)
        refute Enum.any?(steps, & &1.action), "reach #{reach}"
        assert List.last(steps).grounded
      end

      # From a block of its own, one block higher.
      raised = terrain(fn {x, y, _} -> y < 0 or (x < 1 and y < 1) or (x >= 1 and y < 4) end)
      assert_in_delta top(run(standing({0.5, 1.0, 0.5}), @jump, raised, 60)), 4.0, 1.0e-6
    end

    test "works the same in all four directions" do
      for {yaw, inside} <- [
            {0.0, fn _, z -> z < 0 end},
            {:math.pi() / 2, fn x, _ -> x >= 1 end},
            {:math.pi(), fn _, z -> z >= 1 end},
            {-:math.pi() / 2, fn x, _ -> x < 0 end}
          ] do
        terrain = terrain(fn {x, y, z} -> y < 0 or (y < 3 and inside.(x, z)) end)
        look = %{Input.idle() | yaw: yaw}
        jumped = trace(standing({0.5, 0.0, 0.5}), %{look | jump: true}, terrain, 40)
        hanging = Enum.find(jumped, &(phase(&1) == :hold))
        assert_in_delta State.snapshot(hanging).facing, yaw, 1.0e-6

        # D is to the right of the look.
        {x, y, z} = hanging.position
        {a, b, c} = run(hanging, %{look | right: 1.0}, terrain, 25).position
        assert b == y
        assert_in_delta (a - x) * :math.cos(yaw) + (c - z) * :math.sin(yaw), 0.9, 0.05

        go = %{look | forward: 1.0, jump: true}
        steps = trace(standing({0.5, 0.0, 0.5}), go, terrain, 45)
        assert_in_delta top(List.last(steps)), 3.0, 1.0e-6
        assert_free(steps, terrain)
      end
    end

    test "is not needed for a wall that the jump clears anyway" do
      steps = trace(standing({0.5, 0.0, 0.5}), @jump, wall(1), 60)
      refute Enum.any?(steps, & &1.action)
      assert_in_delta top(List.last(steps)), 1.0, 1.0e-6
    end
  end

  describe "going up" do
    test "takes a new press of W or Space, and ends standing on the edge" do
      for height <- 2..3, up <- [@toward, %{@idle | jump: true}] do
        waiting = hang(height)
        steps = trace(waiting, up, wall(height), 60)
        assert Enum.find(steps, & &1.grounded)
        assert %{action: nil, grounded: true, posture: :stand} = List.last(steps)
        assert_in_delta top(List.last(steps)), height, 1.0e-6
        # Space is still held, and doesn't jump.
        assert Enum.all?(steps, &(elem(&1.position, 1) <= height + 1.0e-6))
        assert_free(steps, wall(height))
        assert_smooth([waiting | steps])
      end
    end

    test "never stops while W and Space are held" do
      for height <- 2..3, input <- [@jump, %{@jump | running: true}] do
        steps = trace(standing({0.5, 0.0, 0.5}), input, wall(height), 60)
        refute Enum.any?(steps, &(phase(&1) == :hold))
        rising = Enum.take_while(steps, &(elem(&1.position, 1) < height - 1.0e-6))
        # The client may not draw the character above the edge.
        assert %{action: %{phase: :rise, target: [_, top, _]}} = State.snapshot(List.last(rising))
        assert top == height
        assert length(rising) < 40
        for body <- Enum.drop(rising, 1), do: assert(elem(body.velocity, 1) > 0.0)
        assert_free(steps, wall(height))
        assert_in_delta top(List.last(steps)), height, 1.0e-6
      end
    end

    test "keeps most of the speed of a run" do
      run = %{@toward | running: true}
      running = run(standing({-8.0, 0.0, 0.5}), run, wall(2), 45)
      assert elem(running.velocity, 0) > 8.0
      steps = trace(running, %{run | jump: true}, wall(2), 60)
      slow = trace(standing({0.5, 0.0, 0.5}), @jump, wall(2), 60)

      [fast, slow] =
        for all <- [steps, slow], do: Enum.find(all, &(&1.grounded and top(&1) > 1.9))

      assert elem(fast.velocity, 0) > 6.5
      assert elem(slow.velocity, 0) < elem(fast.velocity, 0)
    end

    test "is no way through a low gap on top of a wall that is not worth a hang" do
      gap = terrain(fn {x, y, _} -> y < 0 or (x >= 1 and y != 1) end)
      steps = trace(standing({0.5, 0.0, 0.5}), @jump, gap, 80)
      assert Enum.count(steps, & &1.action) < 25
      assert %{grounded: true, action: nil} = List.last(steps)
    end

    test "needs room to stand or to crouch above" do
      hole = fn {x, y, _} -> y < 0 or (x >= 1 and y != 2) end
      # One free block is enough for this body when it crouches, and not for a dwarf.
      small = %Body{}
      steps = trace(standing({0.5, 0.0, 0.5}, @moves, small), @jump, terrain(hole), 60)
      assert %{grounded: true, posture: :crouch, action: nil} = List.last(steps)
      assert_in_delta top(List.last(steps)), 2.0, 1.0e-6
      assert_free(steps, terrain(hole))

      hanging = hang(2, terrain(hole))

      for up <- [@toward, %{@idle | jump: true}, @jump] do
        waiting = run(hanging, @idle, terrain(hole), 1)
        assert %{position: same} = run(waiting, up, terrain(hole), 60)
        assert same == hanging.position
      end
    end
  end

  describe "along the edge" do
    test "D and A move to the right and to the left, as the player sees it" do
      hanging = hang(3)
      right = run(hanging, %{@toward | forward: 0.0, right: 1.0}, wall(3), 50)
      assert %{position: {x, y, z}, action: %{kind: :hang}} = right
      assert {x, y} == {elem(hanging.position, 0), elem(hanging.position, 1)}
      assert z > 1.5 and z < 3.5
      assert elem(run(hanging, %{@idle | right: -1.0}, wall(3), 50).position, 2) < -0.5
      # Looking away from the wall, the right is on the other side.
      behind = run(hanging, @away, wall(3), 1)
      assert elem(run(behind, %{@away | right: 1.0}, wall(3), 50).position, 2) < -0.5
      # Turning around on the way doesn't.
      assert elem(run(right, %{@away | right: 1.0}, wall(3), 20).position, 2) > z
    end

    test "ends where the edge ends or something is in the way" do
      # Between the last two numbers the hands or the body reach the end.
      for {{from, to}, solid} <- [
            {{2.4, 2.65}, fn {x, y, z} -> x >= 1 and y < 2 and z < 3 end},
            {{2.4, 2.65}, fn {x, y, z} -> x >= 1 and (y < 2 or z >= 3) end},
            {{2.4, 2.65}, fn {x, y, z} -> x >= 1 and (y < 2 or (y == 2 and z >= 3)) end},
            {{2.6, 2.63},
             fn {x, y, z} -> (x >= 1 and y < 2) or (x == 0 and z == 3 and y == 1) end}
          ] do
        terrain = terrain(&(elem(&1, 1) < 0 or solid.(&1)))
        hanging = run(hang(2, terrain), %{@idle | right: 1.0}, terrain, 150)
        assert phase(hanging) == :hold
        {_, _, z} = hanging.position
        assert z > from and z < to, "#{z}"
        assert run(hanging, @idle, terrain, 50).position == hanging.position
        # The way back is free.
        assert elem(run(hanging, %{@idle | right: -1.0}, terrain, 30).position, 2) < z - 0.4
      end
    end

    test "leads to a place to go up" do
      # A shelf keeps the first blocks of the edge low.
      terrain = terrain(fn {x, y, z} -> y < 0 or (x >= 1 and (y < 2 or (y == 3 and z < 2))) end)
      hanging = hang(2, terrain)
      assert run(hanging, %{@idle | jump: true}, terrain, 50).position == hanging.position
      aside = run(hanging, %{@idle | right: 1.0}, terrain, 90)
      up = run(aside, %{@idle | jump: true}, terrain, 60)
      assert %{grounded: true, action: nil} = up
      assert_in_delta top(up), 2.0, 1.0e-6
    end

    test "a narrow post or the last block of an edge is taken with both hands" do
      for start <- [0.05, 0.5, 0.95], solid <- [&(&1 == 0), &(&1 <= 0)] do
        terrain = terrain(fn {x, y, z} -> y < 0 or (x == 1 and solid.(z) and y < 2) end)
        {_, _, z} = hang(2, terrain, {0.5, 0.0, start}).position
        assert z <= 0.7
        if solid.(-1), do: assert(z <= start), else: assert(z >= 0.3)
      end

      # Over the top of a wall one block thick there is ground for one block.
      thin = terrain(fn {x, y, _} -> y < 0 or (x == 1 and y < 2) end)
      up = run(hang(2, thin), %{@idle | jump: true}, thin, 80)
      assert %{grounded: true, action: nil} = up
      assert_in_delta top(up), 2.0, 1.0e-6
    end
  end

  describe "letting go" do
    test "Shift drops the character, and it doesn't grab the same edge again" do
      dropped = run(hang(3), %{@toward | sneaking: true}, wall(3), 1)
      assert %{action: nil} = dropped
      steps = trace(dropped, @toward, wall(3), 60)
      refute Enum.any?(steps, & &1.action)
      assert %{grounded: true, position: {_, +0.0, _}} = List.last(steps)

      # The next jump can.
      again = run(List.last(steps), @idle, wall(3), 1)
      assert phase(run(again, %{@idle | jump: true}, wall(3), 40)) == :hold
    end

    test "Space while looking away leaps where the player looks" do
      hanging = run(hang(3), @away, wall(3), 1)
      leap = %{@away | jump: true}
      [first | _] = steps = trace(hanging, leap, wall(3), 40)
      assert first.action == nil
      {vx, vy, vz} = first.velocity
      assert vx < -5.0 and vy > 0.0
      assert_in_delta vz, 0.0, 1.0e-6
      landed = Enum.find(steps, & &1.grounded)
      assert elem(landed.position, 0) < -2.0
      # It never gets above the edge.
      assert Enum.all?(steps, &(top(&1) < 3.0))

      # Forward alone doesn't pull a character up behind its back.
      assert run(hanging, %{@away | forward: 1.0}, wall(3), 40).position == hanging.position
    end

    test "Space while looking along the wall still goes up" do
      along = %{@idle | yaw: 0.0}
      hanging = run(hang(2), along, wall(2), 1)
      assert_in_delta top(run(hanging, %{along | jump: true}, wall(2), 60)), 2.0, 1.0e-6
    end

    test "never takes a character higher than its reach" do
      # Two walls with slots to hold on to, 3 and 5 blocks high. Nobody can stand there.
      slots = fn
        {x, y, _} when x >= 1 -> y not in [3, 5]
        {x, y, _} when x < -1 -> y not in [3, 5]
        {_, y, _} -> y < 0
      end

      terrain = terrain(slots)

      for seed <- 1..6 do
        :rand.seed(:exsss, {seed, 2, 3})
        body = standing({0.0, 0.0, 0.5})

        {steps, _} =
          Enum.flat_map_reduce(1..150, body, fn _, body ->
            input = %{
              Input.idle()
              | yaw: Enum.random([1.57, 1.57, -1.57, -1.57, 0.0]),
                forward: Enum.random([1.0, 1.0, 1.0, 0.0]),
                jump: Enum.random([true, true, false]),
                sneaking: Enum.random([true, false, false, false, false, false])
            }

            steps = trace(body, input, terrain, Enum.random(1..14))
            {steps, List.last(steps)}
          end)

        assert Enum.any?(steps, &(phase(&1) == :hold))
        assert steps |> Enum.map(&top/1) |> Enum.max() <= 3.0
        assert_free(steps, terrain)
      end
    end
  end

  describe "a fall past an edge" do
    test "is caught by moving toward it" do
      # The other side of a gap of two blocks, too far for a step.
      gap = terrain(fn {x, y, _} -> y < 0 or ((x >= 1 or x < -1) and y < 3) end)
      steps = trace(standing({-1.5, 3.0, 0.5}), @toward, gap, 60)
      assert %{action: %{kind: :hang, phase: :hold}} = List.last(steps)

      falling = &%{standing({0.625, &1, 0.5}) | grounded: false}
      # From above, but not when it falls too fast.
      for {height, caught} <- [{6.0, true}, {14.0, false}] do
        fall = trace(falling.(height), @idle, wall(2), 60)
        beside = Enum.find(fall, &(top(&1) < 2.0))
        assert match?(%{action: %{kind: :hang}}, run(beside, @toward, wall(2), 30)) == caught
      end

      # Nobody grabs what they don't move to.
      assert %{action: nil, grounded: true} = run(falling.(6.0), @idle, wall(2), 60)
    end
  end

  describe "a hang ends safely" do
    test "when the edge is gone" do
      hanging = hang(3)
      gone = terrain(fn {_, y, _} -> y < 0 end)
      [first | _] = steps = trace(hanging, @idle, gone, 60)
      assert first.action == nil
      assert_smooth([hanging | Enum.take(steps, 5)])
      assert %{grounded: true, position: {_, +0.0, _}} = List.last(steps)

      # Also on the way up and over.
      way = trace(hanging, %{@idle | jump: true}, wall(3), 60)

      for phase <- [:rise, :cross], body = Enum.find(way, &(phase(&1) == phase)) do
        steps = trace(body, %{@idle | jump: true}, gone, 60)
        assert %{action: nil, grounded: true, position: {_, +0.0, _}} = List.last(steps)
        assert_smooth([body | Enum.take(steps, 10)])
      end
    end

    test "or goes on with the block that is left" do
      hanging = run(hang(2), %{@idle | right: 1.0}, wall(2), 14)
      {_, _, z} = hanging.position
      assert z > 0.7 and z < 1.3
      half = terrain(fn {x, y, z} -> y < 0 or (x >= 1 and y < 2 and z < 1) end)
      left = run(hanging, @idle, half, 30)
      assert phase(left) == :hold
      assert elem(left.position, 2) + 0.3 <= 1.0
    end

    test "when its terrain is not loaded" do
      hanging = hang(3)
      unknown = &Native.sweep_bodies([], &1)
      frozen = run(hanging, @idle, unknown, 1)
      assert %{action: nil, unavailable: true} = frozen
      assert frozen.position == hanging.position
      assert %{grounded: true, action: nil} = run(frozen, @idle, wall(3), 60)
    end

    test "but not because the player lets go of the controls" do
      hanging = hang(3)
      menu = run(hanging, Input.release(@idle), wall(3), 100)
      assert %{action: %{kind: :hang}} = menu
      assert menu.position == hanging.position
      # The key that was held before the menu is no new press.
      assert run(menu, @idle, wall(3), 10).position == hanging.position
    end
  end

  test "no body and no place makes a hang fail" do
    giant = %Body{radius: 2.0, max_fall_speed: 100.0, postures: %{stand: {8.0, 7.5}}}
    speck = %Body{radius: 0.1, postures: %{stand: {0.1, 0.05}}}
    deep = terrain(fn {x, y, _} -> y < -14 or x >= 3 or (x < 2 and x >= -2 and y < 0) end)

    log =
      capture_log(fn ->
        for body <- [giant, speck, @dwarf],
            hang <- [%Hang{}, %Hang{reach: 8, arms: 2.0, grip: 1.5}],
            solid <- [wall(3), wall(1), deep, terrain(fn {_, y, _} -> y < 0 end)] do
          abilities = [hang, %Jump{height: 12.0}, %Walk{}]
          start = standing({-1.5, 0.0, 0.5}, abilities, body)

          Enum.reduce([@jump, @toward, @jump, @away, %{@away | jump: true}, @jump], start, fn
            input, body -> run(body, input, solid, 40)
          end)
        end
      end)

    refute log =~ "Wyram.Ability.Hang"
  end

  test "creatures that hang, go over an edge and walk share one batch" do
    alone = trace(standing({0.5, 0.0, 0.5}), @jump, wall(3), 40)

    entries =
      for id <- 1..70,
          do:
            {id, standing({0.5, 0.0, rem(id, 9) - 4.5}),
             if(rem(id, 2) == 0, do: @jump, else: @toward)}

    together =
      Enum.reduce(1..40, entries, fn _, entries ->
        {:ok, next} = Step.advance(entries, wall(3))
        for {id, _, input} <- entries, do: {id, next[id], input}
      end)

    for {id, body, _} <- together, rem(id, 2) == 0 do
      assert_in_delta top(body), top(List.last(alone)), 1.0e-9
    end
  end

  defp top(%{position: {_, y, _}}), do: y

  # No step ends inside a block.
  defp assert_free(steps, terrain) do
    for body <- steps do
      assert {:ok, [{_, {false, false, false}, false, _}]} =
               terrain.([{body.position, {0.0, 0.0, 0.0}, body.radius, body.height}])
    end
  end

  defp assert_smooth(steps) do
    for [before, body] <- Enum.chunk_every(steps, 2, 1, :discard) do
      {{x, y, z}, {a, b, c}} = {before.position, body.position}
      assert abs(x - a) + abs(y - b) + abs(z - c) < 0.3
    end
  end

  # Looks at the wall and jumps, until the character hangs. Then Space is up again.
  defp hang(height, terrain \\ nil, start \\ {0.5, 0.0, 0.5}) do
    terrain = terrain || wall(height)
    steps = start |> standing() |> trace(%{@idle | jump: true}, terrain, 60)

    hanging =
      Enum.find(steps, &(phase(&1) == :hold)) ||
        flunk("never hangs: #{inspect(Enum.map(steps, &{&1.position, phase(&1)}))}")

    run(hanging, @idle, terrain, 1)
  end

  defp phase(%{action: %{kind: :hang, phase: phase}}), do: phase
  defp phase(_), do: nil

  defp standing(position, abilities \\ @moves, body \\ @dwarf),
    do: %{State.new(body, abilities, position) | grounded: true}

  defp run(body, input, terrain, steps), do: body |> trace(input, terrain, steps) |> List.last()

  defp trace(body, input, terrain, steps) do
    Enum.scan(1..steps, body, fn _, body ->
      {:ok, %{"it" => next}} = Step.advance([{"it", body, input}], terrain)
      next
    end)
  end

  defp wall(height), do: terrain(fn {x, y, _} -> y < 0 or (x >= 1 and y < height) end)

  defp terrain(solid) do
    chunks = for x <- -1..0, y <- -1..0, z <- -1..0, do: {{x, y, z}, chunk({x, y, z}, solid)}
    &Native.sweep_bodies(chunks, &1)
  end

  defp chunk({x, y, z}, solid) do
    for by <- 0..15, bz <- 0..15, bx <- 0..15, into: <<>> do
      id = if solid.({x * 16 + bx, y * 16 + by, z * 16 + bz}), do: 1, else: 0
      <<id::little-16>>
    end
  end
end
