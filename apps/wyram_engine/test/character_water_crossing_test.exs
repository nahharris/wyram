defmodule Wyram.Engine.CharacterWaterCrossingTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Crawl, Fly, Hang, Jump, Land, Roll, Slide, Sneak, Swim, Walk, WallSlide}
  alias Wyram.Character.{Body, Input, State, Step}
  alias Wyram.TestTerrain

  # The dwarf of the Wyram plugin.
  @dwarf %Body{
    radius: 0.375,
    postures: %{stand: {1.375, 1.125}, crouch: {1.25, 0.875}, prone: {0.875, 0.5}}
  }
  @abilities [
    %Fly{},
    %Roll{},
    %WallSlide{},
    %Hang{},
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

  # A swimmer with its feet this far below the surface.
  defp diver(deep, options \\ []), do: creature({0.5, -deep, 12.5}, options)
  defp feet(body), do: elem(body.position, 1)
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
    abilities = Enum.reject(@abilities, &(&1.__struct__ in without))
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
