defmodule Wyram.Playground.Courses.Pool do
  @moduledoc """
  A pool to swim and dive in. Its floor goes down in steps: one block deep for wading, then two, then
  six. Posts stand in the deep part. The wall behind them has three holes of one block below the
  surface. Behind it a wooden cover floats on the water, and steps lead out at the far end. A stair on
  the right goes up to a board, from which you fall into the deep part.
  """
  alias Wyram.Playground.Course

  @water "wyram:water"
  @stone "wyram:stone"
  @wood "wyram:wood"
  @board 7

  def course do
    %Course{
      id: "pool",
      starts: [
        {"shore", {6.5, 0.0, 3.5}},
        {"board", {11.5, @board / 1, -11.0}},
        {"far", {6.5, 0.0, -45.5}}
      ],
      boxes: basin() ++ obstacles() ++ tower()
    }
  end

  defp basin do
    [
      {-1..13, -7..-1, -43..0, @stone},
      {0..12, -1..-1, -42..-1, @water},
      {0..12, -2..-1, -39..-5, @water},
      {0..12, -6..-1, -36..-8, @water}
    ]
  end

  defp obstacles do
    posts = for {x, z} <- [{3, -12}, {8, -14}, {5, -17}], do: {x..x, -6..1, z..z, @wood}
    holes = for {x, y} <- [{2, -2}, {6, -4}, {10, -6}], do: {x..x, y..y, -23..-20, @water}

    posts ++ [{0..12, -6..1, -23..-20, @stone}] ++ holes ++ [{0..12, -1..-1, -31..-27, @wood}]
  end

  defp tower do
    stair = for step <- 1..@board, do: {15..17, 0..(step - 1), -step..-step, @stone}

    stair ++
      [
        {15..17, 0..(@board - 1), -12..-8, @stone},
        {10..17, (@board - 1)..(@board - 1), -12..-11, @wood}
      ]
  end
end
