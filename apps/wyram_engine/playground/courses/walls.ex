defmodule Wyram.Playground.Courses.Walls do
  @moduledoc "Walls 1 to 5 blocks high, with room to stand on top. The start is named after the height."
  alias Wyram.Playground.Course

  @heights 1..5
  @lane 7

  def course do
    %Course{
      id: "walls",
      starts: for(height <- @heights, do: {height, {left(height) + 2.5, 0.0, 6.5}}),
      boxes: Enum.flat_map(@heights, &wall/1)
    }
  end

  # Every row has its own block, so the height can be read at a glance.
  defp wall(height) do
    for row <- 1..height do
      block = if rem(row, 2) == 1, do: "wyram:stone", else: "wyram:wood"
      {left(height)..(left(height) + 4), (row - 1)..(row - 1), -4..-1, block}
    end
  end

  defp left(height), do: (height - 1) * @lane
end
