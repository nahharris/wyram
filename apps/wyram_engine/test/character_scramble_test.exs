defmodule Wyram.Engine.CharacterScrambleTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias Wyram.Ability.{Hang, Jump, Roll, Scramble, Sneak, Walk, WallSlide}
  alias Wyram.Capability.Surface
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.Engine.{Native, Surfaces}
  alias Wyram.Plugin.Providers

  # The body of Wyram's dwarves. A full jump brings its hands to 3 blocks and no further.
  @dwarf %Body{
    radius: 0.375,
    postures: %{stand: {1.375, 1.125}, crouch: {1.25, 0.875}, prone: {0.875, 0.5}}
  }
  @moves [%Roll{}, %WallSlide{}, %Hang{}, %Scramble{}, %Jump{}, %Sneak{}, %Walk{}]

  # Looking along +X, at the wall that every terrain here has from x = 1 on.
  @idle %{Input.idle() | yaw: :math.pi() / 2}
  @toward %{@idle | forward: 1.0}
  @jump %{@toward | jump: true}

  # Two blocks with less grip than stone. The first is as slippery as Wyram's ice.
  @stone 1
  @ice 2
  @slick 3

  describe "holding toward a wall and jump" do
    test "goes up and over an edge of four blocks without a stop" do
      steps = trace(standing(), @jump, wall(4), 80)
      assert Enum.any?(steps, &(kind(&1) == :scramble))
      rising = Enum.take_while(steps, &(top(&1) < 4.0 - 1.0e-6))
      for body <- Enum.drop(rising, 1), do: assert(elem(body.velocity, 1) > 1.0)
      assert %{grounded: true, action: nil} = List.last(steps)
      assert_in_delta top(List.last(steps)), 4.0, 1.0e-6
      assert_free(steps, wall(4))
    end

    test "works from a run and from a jump that was too early or too late" do
      for running <- [false, true], from <- [0.0, 0.5, 1.0, 1.5, 2.0] do
        run = %{@toward | running: running}
        coming = trace(standing({-8.0, 0.0, 0.5}), run, wall(4), 200)
        ready = Enum.find(coming, &(elem(&1.position, 0) >= 0.625 - from))
        up = List.last(trace(ready, %{run | jump: true}, wall(4), 80))
        assert %{grounded: true, action: nil} = up
        assert_in_delta top(up), 4.0, 1.0e-6, "from #{from}, running: #{running}"
      end
    end

    test "works the same in all four directions" do
      for {yaw, inside} <- [
            {0.0, fn _, z -> z < 0 end},
            {:math.pi() / 2, fn x, _ -> x >= 1 end},
            {:math.pi(), fn _, z -> z >= 1 end},
            {-:math.pi() / 2, fn x, _ -> x < 0 end}
          ] do
        terrain = terrain(fn {x, y, z} -> y < 0 or (y < 4 and inside.(x, z)) end)

        steps =
          trace(standing(), %{Input.idle() | yaw: yaw, forward: 1.0, jump: true}, terrain, 60)

        kicking = Enum.find(steps, &(kind(&1) == :scramble))
        assert_in_delta State.snapshot(kicking).facing, yaw, 1.0e-6
        assert_in_delta top(List.last(steps)), 4.0, 1.0e-6
      end
    end

    test "grabs low edges without a kick" do
      for height <- 1..3, input <- [@jump, %{@jump | running: true}] do
        steps = trace(standing(), input, wall(height), 60)
        refute Enum.any?(steps, &(kind(&1) == :scramble)), "#{height} blocks"
        assert_in_delta top(List.last(steps)), height, 1.0e-6
      end
    end

    test "ends as soon as the hands are at an edge, however low it is" do
      # Jumps from so far away that they reach the wall in the fall.
      run = %{@toward | running: true}
      coming = trace(standing({-8.0, 0.0, 0.5}), run, wall(3), 100)

      kicked =
        for from <- [3.0, 3.3, 3.6, 3.9],
            ready = Enum.find(coming, &(elem(&1.position, 0) >= 0.625 - from)),
            steps = trace(ready, %{run | jump: true}, wall(3), 80),
            Enum.any?(steps, &(kind(&1) == :scramble)) do
          assert_in_delta top(List.last(steps)), 3.0, 1.0e-6
          kicks = Enum.filter(steps, &(kind(&1) == :scramble))
          grabbed = Enum.find(steps, &(kind(&1) == :hang))
          # The hands are 1.44 blocks above the feet.
          assert highest(kicks) + 1.44 < 3.0
          assert top(grabbed) + 1.44 < 3.25
          from
        end

      assert length(kicked) > 1
    end

    test "stops at a hang when Space is let go at the edge" do
      steps = trace(standing(), @jump, wall(4), 40)
      grabbed = Enum.find(steps, &(kind(&1) == :hang))
      waiting = run(grabbed, @toward, wall(4), 100)
      assert %{action: %{kind: :hang, phase: :hold}} = waiting
      assert_in_delta top(run(waiting, @jump, wall(4), 60)), 4.0, 1.0e-6
    end
  end

  describe "a scramble needs" do
    test "both keys, and ends when one is let go" do
      for input <- [%{@idle | jump: true}, %{@jump | sneaking: true}, %{@jump | forward: -1.0}] do
        refute standing() |> trace(input, wall(12), 60) |> Enum.any?(&(kind(&1) == :scramble))
      end

      kicking = kicking(wall(12))

      for input <- [@toward, %{@idle | jump: true}, %{@jump | sneaking: true}, @idle] do
        [first | _] = steps = trace(kicking, input, wall(12), 60)
        assert kind(first) != :scramble
        assert %{grounded: true, position: {_, +0.0, _}} = List.last(steps)
      end
    end

    test "a wall that is there and loaded" do
      kicking = kicking(wall(12))
      gone = terrain(fn {_, y, _} -> y < 0 end)
      assert %{action: nil} = step(kicking, @jump, gone)

      assert %{action: nil, unavailable: true} =
               step(kicking, @jump, &Native.sweep_bodies([], &1))
    end

    test "a jump, and doesn't stop a long fall" do
      falling = %{standing({0.625, 14.0, 0.5}) | grounded: false, velocity: {0.0, -8.0, 0.0}}
      refute falling |> trace(@jump, wall(15), 60) |> Enum.any?(&(kind(&1) == :scramble))
    end

    test "ends at a ceiling" do
      roof = terrain(fn {x, y, _} -> y < 0 or x >= 1 or y == 3 end)
      steps = trace(standing(), @jump, roof, 60)
      assert Enum.any?(steps, &(kind(&1) == :scramble))
      hit = Enum.find(steps, &elem(&1.contact.blocked, 1))
      assert hit.action == nil
      assert_free(steps, roof)
    end
  end

  describe "the reach" do
    test "is a setting, measured from the ground the jump started from" do
      for {reach, over} <- [{3, 3}, {4, 4}, {5, 5}] do
        climbs = [%Hang{reach: reach}, %Scramble{reach: reach, duration: 0.6}, %Jump{}, %Walk{}]
        body = standing({0.5, 0.0, 0.5}, climbs)
        assert_in_delta top(run(body, @jump, wall(over), 80)), over, 1.0e-6
        assert highest(trace(body, @jump, wall(over + 1), 80)) < over
        assert run(body, @jump, wall(over + 1), 120).grounded
      end

      # From a block of its own, one block higher.
      raised = fn height ->
        terrain(fn {x, y, _} -> y < 0 or (x < 1 and y < 1) or (x >= 1 and y < height) end)
      end

      assert_in_delta top(run(standing({0.5, 1.0, 0.5}), @jump, raised.(5), 80)), 5.0, 1.0e-6
      assert top(run(standing({0.5, 1.0, 0.5}), @jump, raised.(6), 80)) == 1.0
    end

    test "takes both abilities: one alone doesn't get up" do
      for {without, kicks} <- [{Scramble, false}, {Hang, true}] do
        body = standing({0.5, 0.0, 0.5}, Enum.reject(@moves, &(&1.__struct__ == without)))
        steps = trace(body, @jump, wall(4), 80)
        assert Enum.any?(steps, &(kind(&1) == :scramble)) == kicks
        assert %{grounded: true, position: {_, +0.0, _}} = List.last(steps)
      end
    end

    test "is four blocks and never five, whatever the player does" do
      for {name, solid} <- [
            {"a wall", fn {x, y, _} -> y < 0 or (x >= 1 and y < 5) end},
            {"two walls close together",
             fn {x, y, _} -> y < 0 or ((x >= 1 or x < 0) and y < 5) end},
            {"two walls to leap between",
             fn {x, y, _} -> y < 0 or ((x >= 1 or x < -2) and y < 5) end},
            {"a corner", fn {x, y, z} -> y < 0 or ((x >= 1 or z >= 1) and y < 5) end},
            {"walls with slots to hang from",
             fn {x, y, _} ->
               y < 0 or (x >= 1 and y not in [3, 5]) or (x < -1 and y not in [2, 4])
             end}
          ] do
        terrain = terrain(solid)
        steps = play(terrain)
        assert Enum.any?(steps, &(kind(&1) == :scramble)), name
        # Nothing here is worth standing on below the top.
        assert highest(steps) < 4.0, "#{name}: #{highest(steps)}"
        assert_free(steps, terrain)
      end
    end

    test "doesn't grow with a well-timed press, a run-up or a second try in the air" do
      run = %{@toward | running: true}
      coming = trace(standing({-8.0, 0.0, 0.5}), run, wall(5), 100)

      tries =
        for from <- [0.0, 0.7, 1.4, 2.1, 2.8, 3.5], held <- [3, 8, 14, 22], pause <- [1, 4] do
          ready = Enum.find(coming, &(elem(&1.position, 0) >= 0.625 - from))
          inputs = List.duplicate(%{run | jump: true}, held) ++ List.duplicate(run, pause)
          {ready, inputs |> List.duplicate(20) |> Enum.concat() |> Enum.take(100)}
        end

      assert highest(together(tries, wall(5))) < 4.0
    end

    test "is the same after a leap from a hang" do
      # The left wall ends 3 blocks up and the right one, two blocks away, 4 or 5.
      facing = fn height ->
        terrain(fn {x, y, _} -> y < 0 or (x < -1 and y < 3) or (x >= 1 and y < height) end)
      end

      for {height, reached} <- [{4, true}, {5, false}] do
        left = %{@idle | yaw: -:math.pi() / 2}
        walls = facing.(height)
        up = trace(standing({-0.5, 0.0, 0.5}), %{left | jump: true}, walls, 60)
        hanging = Enum.find(up, &match?(%{kind: :hang, phase: :hold}, &1.action))
        leaping = run(run(hanging, @idle, walls, 2), @jump, walls, 90)
        assert top(leaping) == if(reached, do: 4.0, else: 0.0)
      end
    end
  end

  describe "a slippery wall" do
    test "makes the scramble shorter, and ice leaves nothing of it" do
      [stone, slick, ice] =
        for block <- [@stone, @slick, @ice] do
          steps = trace(standing(), @jump, wall(12, block), 60)
          assert Enum.any?(steps, &(kind(&1) == :scramble))
          highest(steps)
        end

      jump = highest(trace(standing(), %{@idle | jump: true}, wall(12), 60))
      assert stone > jump + 1.1
      assert slick > jump + 0.4 and slick < stone - 0.3
      assert_in_delta ice, jump, 0.05
    end

    test "can't be scrambled up when it is ice, whatever the player does" do
      ice = wall(4, @ice)
      steps = play(ice)
      assert Enum.any?(steps, &(kind(&1) == :scramble))
      assert highest(steps) < 1.7
    end

    test "counts where the feet are" do
      # Stone up to the peak of the jump, and ice above.
      mixed =
        terrain(fn {x, y, _} ->
          if x >= 1 and y in 2..3, do: @ice, else: y < 0 or (x >= 1 and y < 4)
        end)

      assert run(standing(), @jump, mixed, 80).grounded

      assert highest(trace(standing(), @jump, mixed, 80)) <
               highest(trace(standing(), @jump, wall(12), 80))
    end
  end

  test "it names its pose until the hands take over" do
    body = %{standing() | poses: %{"scramble" => "test:scramble", "pull_up" => "test:pull_up"}}
    steps = body |> trace(@jump, wall(4), 30) |> Enum.map(&State.snapshot/1)

    assert Enum.dedup(for step <- steps, do: step.pose[:id]) == [
             nil,
             "test:scramble",
             "test:pull_up"
           ]
  end

  test "no body and no place makes a scramble fail" do
    giant = %Body{radius: 2.0, max_fall_speed: 100.0, postures: %{stand: {8.0, 7.5}}}
    speck = %Body{radius: 0.1, postures: %{stand: {0.1, 0.05}}}
    weightless = %Body{gravity: 0.0}

    log =
      capture_log(fn ->
        for body <- [giant, speck, weightless, @dwarf],
            scramble <- [
              %Scramble{},
              %Scramble{reach: 8, arms: 2.0, speed: 100.0, push: 1000.0, duration: 5.0}
            ],
            solid <- [wall(12), wall(4), wall(12, @ice)] do
          abilities = [%Hang{}, scramble, %Jump{height: 12.0}, %Walk{}]
          start = standing({-1.5, 0.0, 0.5}, abilities, body)
          steps = trace(start, @jump, solid, 200)
          # Not even the wildest settings lift the feet above the reach. This jump does.
          assert highest(steps) < max(scramble.reach, 12) + 0.01
        end
      end)

    refute log =~ "Wyram.Ability"
  end

  # Creatures that press keys at random, mostly those that lead up.
  defp play(terrain) do
    :rand.seed(:exsss, {1, 2, 3})

    1..24
    |> Enum.map(fn _ ->
      inputs =
        Enum.flat_map(1..40, fn _ ->
          input = %{
            Input.idle()
            | yaw: Enum.random([1.57, 1.57, -1.57, -1.57, 3.14, 0.0]),
              forward: Enum.random([1.0, 1.0, 1.0, 0.0]),
              running: Enum.random([true, false]),
              jump: Enum.random([true, true, true, false]),
              sneaking: Enum.random([true, false, false, false, false, false, false, false])
          }

          List.duplicate(input, Enum.random(1..20))
        end)

      {standing(), Enum.take(inputs, 300)}
    end)
    |> together(terrain)
  end

  # Every step of several creatures, each with its own inputs, as many for each.
  defp together(starts, terrain) do
    {bodies, inputs} = Enum.unzip(starts)

    inputs
    |> Enum.zip_with(& &1)
    |> Enum.flat_map_reduce(bodies, fn inputs, bodies ->
      entries = [Enum.to_list(1..length(bodies)), bodies, inputs] |> Enum.zip()
      {:ok, next} = Step.advance(entries, terrain)
      bodies = for {id, _, _} <- entries, do: next[id]
      {bodies, bodies}
    end)
    |> elem(0)
  end

  defp kicking(terrain) do
    kicking = Enum.find(trace(standing(), @jump, terrain, 40), &(kind(&1) == :scramble))
    run(kicking, @jump, terrain, 3)
  end

  defp highest(steps), do: steps |> Enum.map(&top/1) |> Enum.max()
  defp run(body, input, terrain, steps), do: body |> trace(input, terrain, steps) |> List.last()

  defp top(%{position: {_, y, _}}), do: y
  defp kind(%{action: action}), do: action && action.kind

  # No step ends inside a block.
  defp assert_free(steps, terrain) do
    for some <- Enum.chunk_every(steps, 256) do
      {:ok, results} =
        terrain.(Enum.map(some, &{&1.position, {0.0, 0.0, 0.0}, &1.radius, &1.height}))

      for result <- results, do: assert({_, {false, false, false}, false, _} = result)
    end
  end

  defp standing(position \\ {0.5, 0.0, 0.5}, abilities \\ @moves, body \\ @dwarf),
    do: %{State.new(body, abilities, position) | grounded: true}

  defp trace(body, input, terrain, steps) do
    Enum.scan(1..steps, body, fn _, body -> step(body, input, terrain) end)
  end

  defp step(body, input, terrain) do
    {:ok, %{"it" => next}} = Step.advance([{"it", body, input}], terrain)
    next
  end

  defp wall(height, block \\ @stone),
    do: terrain(fn {x, y, _} -> if x >= 1 and y < height, do: block, else: y < 0 end)

  # `solid` gives true for stone, false for air, or another block.
  defp terrain(solid) do
    chunks = for x <- -1..0, y <- -1..0, z <- -1..0, do: {{x, y, z}, chunk({x, y, z}, solid)}
    surfaces = surfaces()
    &Native.sweep_bodies(chunks, &1, [], surfaces)
  end

  defp surfaces do
    blocks =
      for {name, slipperiness} <- [{"ice", 0.8}, {"slick", 0.4}] do
        {:ok, lowered} = Providers.Surface.lower(%Surface{slipperiness: slipperiness}, %{})
        %{id: name, descriptor: lowered}
      end

    Surfaces.table(blocks, %{"ice" => @ice, "slick" => @slick})
  end

  defp chunk({x, y, z}, solid) do
    for by <- 0..15, bz <- 0..15, bx <- 0..15, into: <<>> do
      block =
        case solid.({x * 16 + bx, y * 16 + by, z * 16 + bz}) do
          true -> @stone
          false -> 0
          block -> block
        end

      <<block::little-16>>
    end
  end
end
