defmodule Wyram.Playground.Courses.Walls do
  @moduledoc """
  Walls 1 to 5 blocks high, with room to stand on top. The start is named after the height.

  A jump brings the hands to 3 blocks and a scramble to 4. Nothing leads up 5. The last wall, with the
  start `ice`, is 4 blocks high as well, but too slippery to scramble up.
  """
  alias Wyram.Playground.Course

  @heights 1..5
  @lane 7
  @icy 6

  def course do
    %Course{
      id: "walls",
      starts: for(height <- @heights, do: {height, start(height)}) ++ [{"ice", start(@icy)}],
      boxes: Enum.flat_map(@heights, &wall/1) ++ [{lane(@icy), 0..3, -4..-1, "wyram:ice"}]
    }
  end

  # Every row has its own block, so the height can be read at a glance.
  defp wall(height) do
    for row <- 1..height do
      block = if rem(row, 2) == 1, do: "wyram:stone", else: "wyram:wood"
      {lane(height), (row - 1)..(row - 1), -4..-1, block}
    end
  end

  defp start(number), do: {left(number) + 2.5, 0.0, 6.5}
  defp lane(number), do: left(number)..(left(number) + 4)
  defp left(number), do: (number - 1) * @lane
end
