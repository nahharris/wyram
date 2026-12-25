defmodule Wyram.Engine.CharacterWaterCrossingTest do
  use ExUnit.Case, async: true

  alias Wyram.Ability.{
    Bounce,
    Crawl,
    Fly,
    Hang,
    Jump,
    Land,
    Roll,
    Scramble,
    Slide,
    Sneak,
    Swim,
    Walk,
    WallSlide
  }

  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.TestTerrain

  # The dwarf of the Wyram plugin.
  @dwarf %Body{
    radius: 0.375,
    postures: %{stand: {1.375, 1.125}, crouch: {1.25, 0.875}, prone: {0.875, 0.5}}
  }
  @abilities [
    %Fly{},
    %Bounce{},
    %Roll{},
    %WallSlide{},
    %Hang{},
    %Scramble{},
    %Swim{},
    %Jump{},
    %Land{},
    %Crawl{},
    %Sneak{},
    %Walk{run_speed: 10.0, run_acceleration: 10.5},
    %Slide{}
  ]
  @idle Input.idle()
  @forward %{@idle | forward: 1.0}

  describe "falling into water" do
    test "deep water stops any fall before the floor does, and shallow water doesn't" do
      for {height, depth, heavy} <- [
            {8, 1, true},
            {8, 2, false},
            {12, 1, true},
            {12, 4, false},
            # The fastest fall needs about six blocks of water.
            {30, 1, true},
            {30, 2, true},
            {30, 3, true},
            {30, 6, false}
          ],
          without <- [[], [Swim]] do
        falling = creature({0.5, height / 1, 0.5}, without: without)
        steps = trace(falling, @idle, lake(depth), 150)
        assert Enum.any?(steps, &heavy?/1) == heavy, "#{height} high, #{depth} deep"
      end
    end
  end

  describe "speed" do
    test "carries a dive deep, and fades gradually" do
      # Off a platform, the head first with the look, or the feet.
      [head, feet] =
        for input <- [%{@forward | pitch: -1.2}, @idle] do
          for height <- [4, 8, 16] do
            steps = trace(creature({0.5, height / 1, 12.5}), input, lake(14), 110)
            wet = Enum.filter(steps, & &1.contact.immersion)
            speeds = Enum.map(wet, &speed/1)
            # It enters as fast as it fell, and never stops at once.
            assert hd(speeds) > 0.9 * :math.sqrt(2 * @dwarf.gravity * height)
            slower = Enum.zip_with(Enum.take(speeds, 25), tl(speeds), &(&2 / &1))
            assert Enum.all?(slower, &(&1 > 0.75))
            # Where its fall has turned into swimming.
            wet |> Enum.find(List.last(wet), &(elem(&1.velocity, 1) > -5.0)) |> feet()
          end
        end

      assert head == Enum.sort(head, :desc) and feet == Enum.sort(feet, :desc)
      assert Enum.zip_with(head, feet, &(&1 < &2 - 1.0)) |> Enum.all?()
      assert Enum.at(feet, 1) < -2.0 and Enum.at(head, 1) < -6.0
    end

    test "of a run or a slide off a bank carries into the water" do
      # A bank with the water in front of it.
      shore =
        TestTerrain.build(fn
          {_, y, z} when y < -8 or (y < 0 and z >= 0) -> :stone
          {_, y, _} when y < 0 -> :water
          _ -> nil
        end)

      run = %{@forward | running: true}

      for input <- [run, %{run | sneaking: true}] do
        fast = %{creature({0.5, 0.0, 1.5}, velocity: {0.0, 0.0, -10.0}) | grounded: true}
        steps = trace(fast, input, shore, 80)
        wet = steps |> Enum.filter(&(&1.contact.immersion != nil)) |> Enum.map(&speed/1)
        assert hd(wet) > 8.0
        # Half a second later it is still faster than it swims.
        assert Enum.at(wet, 12) > 6.0
        assert Enum.at(wet, 25) > 5.5 and Enum.at(wet, 25) < 9.0
      end
    end
  end

  describe "a leap out of the water" do
    test "follows from swimming up fast, from a few blocks deep" do
      up = %{@idle | jump: true, running: true}

      for deep <- [3.5, 5.0, 9.0],
          input <- [
            up,
            %{@forward | jump: true, running: true, pitch: 0.7},
            %{@forward | running: true, pitch: 1.3}
          ] do
        steps = trace(diver(deep), input, lake(14), 120)
        assert peak(steps) > 0.8, "#{deep} deep, #{inspect(input)}"
        # In the air it is as free as after a jump, and then it swims again.
        out = Enum.filter(steps, &(feet(&1) > 0.0))
        assert Enum.all?(Enum.drop(out, 1), &(&1.action == nil and &1.posture == :stand))
        assert %{kind: :swim, phase: :surface} = List.last(steps).action
      end

      # It leaps ahead when it swims up ahead.
      steps = trace(diver(5.0), %{@forward | running: true, pitch: 0.9}, lake(14), 80)
      [first | _] = out = Enum.filter(steps, &(feet(&1) > 0.0))
      assert elem(first.position, 2) - elem(List.last(out).position, 2) > 1.0
    end

    test "goes higher the faster it comes up, and never higher than its speed explains" do
      peaks =
        for speed <- [0.0, 6.0, 9.0, 12.0, 16.0, 20.0] do
          steps = trace(diver(1.6, velocity: {0.0, speed, 0.0}), @idle, lake(14), 60)
          assert peak(steps) <= speed * speed / (2 * @dwarf.gravity)
          peak(steps)
        end

      assert peaks == Enum.sort(peaks)
      assert Enum.at(peaks, 0) < -0.5 and Enum.at(peaks, 3) > 0.2 and Enum.at(peaks, 5) > 2.0

      for deep <- [2.0, 3.0, 5.0, 9.0] do
        steps = trace(diver(deep), %{@idle | jump: true, running: true}, lake(14), 120)
        fastest = steps |> Enum.map(&elem(&1.velocity, 1)) |> Enum.max()
        assert peak(steps) <= fastest * fastest / (2 * @dwarf.gravity), "#{deep} deep"
      end
    end

    test "needs speed: swimming up slowly ends at the surface, and so does lava" do
      up = %{@idle | jump: true}

      for {input, liquid} <- [{up, :water}, {%{up | running: true}, :lava}] do
        steps = trace(diver(5.0), input, lake(14, liquid), 300)
        assert Enum.all?(tl(steps), &match?(%{kind: :swim}, &1.action))
        assert peak(steps) < -0.5
        assert %{phase: :surface} = List.last(steps).action
      end
    end

    test "can follow a leap again and again, and never gets higher that way" do
      # Down with the look, and up again from three blocks deep.
      dive = %{@forward | running: true, pitch: -1.0}
      rise = %{@forward | running: true, pitch: 1.0}

      {_, steps} =
        Enum.reduce(1..600, {:up, [diver(6.0)]}, fn _, {way, [body | _] = steps} ->
          way = if feet(body) > 0.0, do: :down, else: if(feet(body) < -3.5, do: :up, else: way)
          {way, [step(body, if(way == :up, do: rise, else: dive), lake(14)) | steps]}
        end)

      peaks =
        steps
        |> Enum.reverse()
        |> Enum.chunk_by(&(feet(&1) > 0.0))
        |> Enum.filter(&(feet(hd(&1)) > 0.0))
        |> Enum.map(&peak/1)

      assert length(peaks) >= 4
      assert Enum.all?(peaks, &(&1 > 0.5))
      assert Enum.max(peaks) <= hd(peaks) + 0.1
    end
  end

  describe "a bank" do
    test "level with the water or one block above it needs only W, with or without Space" do
      for top <- [0, 1],
          input <- [
            @forward,
            %{@forward | jump: true},
            %{@forward | running: true, jump: true},
            # Not straight at it, and wherever the player looks up and down.
            %{@forward | yaw: 0.6, pitch: 0.5},
            %{@forward | pitch: -0.5}
          ],
          without <- [[], [Swim]] do
        steps = trace(afloat(bank(top), without: without), input, bank(top), 150)
        out = Enum.find_index(steps, & &1.grounded)
        what = "#{top} high, #{inspect(without)}, #{inspect(input)}"
        assert out != nil, what
        assert_in_delta feet(Enum.at(steps, out)), top, 1.0e-6, what
        assert Enum.all?(steps, &(feet(&1) < top + 0.1)), what
        # It never comes to a stop between the wall and the top.
        climb = steps |> Enum.take(out) |> Enum.filter(&match?(%{kind: :hang}, &1.action))
        assert length(climb) in 5..40, what
        assert Enum.count(climb, &(speed(&1) < 0.5)) <= 1, what
      end
    end

    test "leads out of lava as well, only slower" do
      [water, lava] =
        for liquid <- [:water, :lava] do
          terrain = bank(1, liquid)
          steps = trace(afloat(terrain), @forward, terrain, 300)
          assert Enum.find(steps, & &1.grounded) |> feet() == 1.0
          Enum.count(steps, &match?(%{kind: :hang}, &1.action))
        end

      assert lava > 1.3 * water
    end

    test "is left alone by who swims along it, backs into it or only treads water" do
      for input <- [
            @idle,
            %{@idle | jump: true},
            %{@forward | yaw: 1.2},
            %{@forward | forward: -1.0, yaw: :math.pi()},
            %{@forward | sneaking: true}
          ] do
        steps = trace(afloat(bank(1)), input, bank(1), 200)
        assert Enum.all?(steps, &match?(%{kind: :swim}, &1.action)), inspect(input)
      end
    end

    test "of two or three blocks needs Space as well, as on land, and a higher one is a cliff" do
      for {top, jump, out} <- [
            {2, false, false},
            {2, true, true},
            {3, false, false},
            {3, true, true},
            {4, true, false},
            {5, true, false}
          ],
          without <- [[], [Swim]],
          running <- [false, true] do
        input = %{@forward | jump: jump, running: running}
        steps = trace(afloat(bank(top), without: without), input, bank(top), 200)
        assert Enum.any?(steps, & &1.grounded) == out, "#{top} high, #{inspect(without)}"
        if out, do: assert(peak(steps) < top + 0.1), else: assert(peak(steps) < 0.0)
      end

      # Nobody hurries, and nobody hangs in the air on the way.
      steps = trace(afloat(bank(3)), %{@forward | jump: true}, bank(3), 200)
      climb = Enum.filter(steps, &match?(%{kind: :hang}, &1.action))
      assert length(climb) in 20..45
    end

    test "under a roof is still found with Space held" do
      terrain =
        TestTerrain.build(fn
          {_, y, z} when y < -8 or (z < -3 and (y < 1 or y > 2)) -> :stone
          {_, y, _} when y < 0 -> :water
          _ -> nil
        end)

      steps = trace(afloat(terrain), %{@forward | jump: true}, terrain, 200)
      assert Enum.find(steps, & &1.grounded) |> feet() == 1.0
    end

    test "can also be reached with a leap" do
      leap = %{@forward | jump: true, running: true, pitch: 0.8}
      steps = trace(diver(5.0, at: -1.0), leap, bank(2), 150)
      assert Enum.find(steps, & &1.grounded) |> feet() == 2.0
    end

    test "is no easier to scramble up than from the ground, whatever came before" do
      up = %{@forward | jump: true, running: true}

      for top <- [4, 5], terrain = bank(top), pitch <- [0.0, 1.0] do
        # A fall from far up, a leap against the wall, and a long wait at the surface.
        deep = List.last(trace(high(terrain, []), %{@idle | sneaking: true}, terrain, 90))
        near = List.last(trace(deep, %{@forward | pitch: -0.1}, terrain, 250))

        for start <- [near, high(terrain, []), afloat(terrain)] do
          steps = trace(start, %{up | pitch: pitch}, terrain, 400)
          wet = Enum.drop_while(steps, &(&1.contact.immersion == nil))
          if top == 5, do: refute(Enum.any?(wet, & &1.grounded))
          assert peak(wet) < 4.1
          # Under water there are strokes, and no kicks.
          for step <- wet, step.contact.immersion, step.contact.immersion.part == 1.0 do
            refute match?(%{kind: :scramble}, step.action)
          end
        end
      end
    end

    test "is measured from the surface, however deep the water and high the fall before" do
      # Long arms, and strokes that carry it higher than the banks here.
      long = [with: [%Hang{arms: 2.0}, %Swim{leap_speed: 17.0}]]
      leap = %{@forward | jump: true, running: true, pitch: 1.0}

      for {top, out} <- [{4, true}, {5, false}],
          terrain = bank(top),
          start <- [diver(6.0, [at: 1.5] ++ long), high(terrain, long)] do
        # It touches the floor, or comes from a platform far up.
        down = List.last(trace(start, %{@idle | sneaking: true}, terrain, 90))
        assert feet(down) < -4.0
        # It swims to the bank below the surface.
        near = trace(down, %{@forward | pitch: -0.1}, terrain, 250) |> List.last()
        steps = trace(near, leap, terrain, 150)
        assert peak(steps) < 5.0 and peak(steps) > 1.5
        assert Enum.any?(steps, & &1.grounded) == out, "#{top} high"
      end
    end

    test "gives a leap the same kicks up the wall each time, measured from the surface" do
      leap = %{@forward | jump: true, running: true, pitch: 1.0}
      # Kicks that would go on all the way, for who fell from a platform eleven blocks up.
      long = [with: [%Scramble{duration: 3.0}]]

      for {options, highest} <- [{long, 4.0}, {[], 4.0}] do
        terrain = bank(9)

        {peaks, _} =
          Enum.map_reduce(1..3, high(terrain, options), fn _, start ->
            down = List.last(trace(start, %{@idle | sneaking: true}, terrain, 90))
            near = List.last(trace(down, %{@forward | pitch: -0.1}, terrain, 150))
            steps = trace(near, leap, terrain, 100)
            assert Enum.any?(steps, &match?(%{kind: :scramble}, &1.action))
            {peak(steps), List.last(steps)}
          end)

        assert Enum.all?(peaks, &(&1 > 1.5 and &1 < highest)), inspect(peaks)
        assert Enum.max(peaks) - Enum.min(peaks) < 0.5, inspect(peaks)
      end
    end

    test "behind water to wade in is as high as from its floor" do
      # Four blocks above the water are five above the ground.
      puddle =
        TestTerrain.build(fn
          {_, y, z} when y < -1 or (z < -3 and y < 4) -> :stone
          {_, -1, _} -> :water
          _ -> nil
        end)

      wading = creature({0.5, -1.0, -2.0}, with: [%Hang{arms: 2.0}])
      steps = trace(%{wading | grounded: true}, %{@forward | jump: true}, puddle, 100)
      assert peak(steps) > 0.4
      refute Enum.any?(steps, &match?(%{kind: :hang}, &1.action))
    end

    test "with no room on top holds the swimmer, and Shift lets go" do
      terrain =
        TestTerrain.build(fn
          {_, y, z} when y < -8 or (z < -3 and y != 1) -> :stone
          {_, y, _} when y < 0 -> :water
          _ -> nil
        end)

      small = %Body{@dwarf | postures: Map.delete(@dwarf.postures, :crouch)}
      steps = trace(afloat(terrain, body: small), @forward, terrain, 200)
      assert Enum.all?(Enum.drop(steps, 120), &match?(%{kind: :hang, phase: :hold}, &1.action))

      dropped = trace(List.last(steps), %{@idle | sneaking: true}, terrain, 50)
      assert %{kind: :swim} = List.last(dropped).action
      again = trace(List.last(dropped), %{@forward | jump: true}, terrain, 300)
      assert %{kind: :hang} = List.last(again).action
    end
  end

  test "a leap off an edge under water carries the creature away from it" do
    # An edge with no room on top. Water rises over the creature that hangs there.
    wall = fn y, z -> y < -8 or (z < -3 and y != 1) end

    rising = fn level ->
      TestTerrain.build(fn {_, y, z} ->
        if wall.(y, z), do: :stone, else: if(y < level, do: :water)
      end)
    end

    small = %Body{@dwarf | postures: Map.delete(@dwarf.postures, :crouch)}
    dry = rising.(0)
    hanging = dry |> afloat(body: small) |> trace(@forward, dry, 200) |> List.last()
    assert %{kind: :hang, phase: :hold} = hanging.action

    leap = %{@idle | jump: true, yaw: :math.pi()}
    wet = hanging |> trace(@idle, rising.(4), 3) |> List.last()
    assert %{kind: :hang} = wet.action
    [leapt] = trace(wet, leap, rising.(4), 1)
    assert leapt.contact.immersion.part == 1.0
    assert elem(leapt.velocity, 2) > 5.0
  end

  describe "poses in the air" do
    @dive %{@forward | running: true, pitch: -1.0}

    test "show a dive only over deep water, and only for who aims at it" do
      for {input, depth, shown} <- [
            {@dive, 6, ["plunge", "dive"]},
            {@forward, 6, []},
            {%{@idle | pitch: -1.0}, 6, []},
            {@dive, 1, []}
          ] do
        steps = trace(posed({0.5, 9.0, 12.5}), input, lake(depth), 45)
        if shown != [], do: assert(Enum.take(Enum.filter(shown(steps), & &1), 2) == shown)
        dry = Enum.filter(steps, &(feet(&1) > 0.0))
        assert "plunge" in shown(dry) == (shown != []), "#{depth} deep, #{inspect(input)}"
      end
    end

    test "show a leap until it falls, and a dive back in" do
      up = %{@forward | jump: true, running: true, pitch: 0.7}
      steps = trace(posed({0.5, -5.0, 12.5}), up, lake(14), 90)
      assert ["dive", "leap", nil | _] = Enum.drop_while(shown(steps), &(&1 != "dive"))

      # Looking down at the top turns it into a dive.
      top = Enum.find(steps, &(feet(&1) > 0.2))
      assert ["leap", "plunge", "dive"] = shown([top | trace(top, @dive, lake(14), 40)])
    end

    test "end with a landing on a bank" do
      steps = trace(posed({0.5, 9.0, -2.0}), @dive, bank(1), 80)
      assert %{grounded: true} = List.last(steps)
      refute "plunge" in shown(Enum.drop(steps, 60))
    end
  end

  # A creature with poses for the water.
  defp posed(position) do
    names = ["swim", "tread", "dive", "hover", "rise", "sink", "leap", "plunge"]
    %{creature(position) | poses: Map.new(names, &{&1, &1})}
  end

  # The poses these steps show, without repeating.
  defp shown(bodies),
    do: bodies |> Enum.map(&get_in(State.snapshot(&1), [:pose, :id])) |> Enum.dedup()

  # Water eight blocks deep, and a bank behind z = -3 that is this high above it.
  defp bank(top, liquid \\ :water) do
    once({:bank, top, liquid}, fn
      {_, y, z} when y < -8 or (z < -3 and y < top) -> :stone
      # A platform to fall from.
      {_, 10, z} when z > 3 -> :stone
      {_, y, _} when y < 0 -> liquid
      _ -> nil
    end)
  end

  # Rests at the surface near the bank. It stood somewhere before, so it has kicks for a scramble.
  defp afloat(terrain, options \\ []) do
    body = %{creature({0.5, -1.0, -1.0}, options) | grounded: true}
    body |> trace(@idle, terrain, 60) |> List.last()
  end

  # Walks off a platform eleven blocks up.
  defp high(terrain, options) do
    above = %{creature({0.5, 11.0, 4.5}, options) | grounded: true}
    above |> trace(@forward, terrain, 60) |> List.last()
  end

  # A swimmer with its feet this far below the surface.
  defp diver(deep, options \\ []),
    do: creature({0.5, -deep, Keyword.get(options, :at, 12.5)}, options)

  defp feet(body), do: elem(body.position, 1)
  defp speed(%{velocity: {x, y, z}}), do: :math.sqrt(x * x + y * y + z * z)
  defp peak(bodies), do: bodies |> Enum.map(&feet/1) |> Enum.max()

  # A heavy landing shows its pose and shakes the view.
  defp heavy?(body), do: body.transition == :landing and body.transition_time > 0.15

  defp lake(depth, liquid \\ :water) do
    once({depth, liquid}, fn
      {_, y, _} when y < -depth -> :stone
      {_, y, _} when y < 0 -> liquid
      _ -> nil
    end)
  end

  # Building terrain takes a while, so each test does it once.
  defp once(key, block) do
    Process.get(key) ||
      block |> TestTerrain.build() |> tap(&Process.put(key, &1))
  end

  defp creature(position, options \\ []) do
    without = Keyword.get(options, :without, [])
    changed = Map.new(Keyword.get(options, :with, []), &{&1.__struct__, &1})

    abilities =
      for %name{} = ability <- @abilities, name not in without, do: changed[name] || ability

    body = State.new(Keyword.get(options, :body, @dwarf), abilities, position)
    %{body | velocity: Keyword.get(options, :velocity, body.velocity)}
  end

  defp trace(body, input, terrain, steps),
    do: Enum.scan(1..steps, body, fn _, body -> step(body, input, terrain) end)

  defp step(body, input, terrain) do
    {:ok, bodies} = Step.advance([{"player", body, input}], terrain)
    bodies["player"]
  end
end
