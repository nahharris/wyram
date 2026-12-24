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

  # A heavy landing shows its pose and shakes the view.
  defp heavy?(body), do: body.transition == :landing and body.transition_time > 0.15

  defp lake(depth, liquid \\ :water) do
    TestTerrain.build(fn
      {_, y, _} when y < -depth -> :stone
      {_, y, _} when y < 0 -> liquid
      _ -> nil
    end)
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
