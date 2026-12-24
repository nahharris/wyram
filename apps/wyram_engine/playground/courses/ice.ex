defmodule Wyram.Playground.Courses.Ice do
  @moduledoc """
  A rink with posts to skate around, a slide lane of 60 blocks with a mark every 10, and a high wall
  that is icy on the left and stone on the right. A stair leads to a platform in front of the wall.
  Jump from there against the wall, and slide down.
  """
  alias Wyram.Playground.Course

  @ice "wyram:ice"
  @stone "wyram:stone"
  @wood "wyram:wood"

  @lane 60
  @platform 12
  @wall 18

  def course do
    %Course{
      id: "ice",
      starts: [
        {"rink", {8.5, 0.0, 3.5}},
        {"lane", {23.5, 0.0, 8.5}},
        {"wall", {33.0, 0.0, 17.5}},
        {"icy_top", {32.5, @platform / 1, 1.5}},
        {"stone_top", {37.5, @platform / 1, 1.5}}
      ],
      boxes: rink() ++ lane() ++ wall()
    }
  end

  # The front is open, and a low edge closes the other sides.
  defp rink do
    posts = for {x, z} <- [{5, -7}, {11, -12}, {5, -17}], do: {x..x, 0..1, z..z, @wood}

    [{0..16, 0..0, -23..-1, @stone}, {1..15, 0..0, -22..-1, :air}, {1..15, -1..-1, -22..-1, @ice}] ++
      posts
  end

  defp lane do
    marks = for at <- 10..@lane//10, x <- [20, 26], do: {x..x, -1..-1, -at..-at, @wood}

    [{20..26, -1..-1, -@lane..-1, @stone}, {21..25, -1..-1, -@lane..-1, @ice}] ++ marks
  end

  defp wall do
    stair =
      for step <- 1..(@platform - 1), do: {30..39, 0..(step - 1), (15 - step)..(15 - step), @wood}

    [
      {30..39, 0..(@platform - 1), 0..3, @wood},
      {30..34, 0..(@wall - 1), -5..-4, @ice},
      {35..39, 0..(@wall - 1), -5..-4, @stone}
    ] ++ stair
  end
end
