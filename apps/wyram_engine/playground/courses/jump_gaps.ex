defmodule Wyram.Playground.Courses.JumpGaps do
  @moduledoc "Trenches 2 to 7 blocks wide, each in its own lane. The start is named after the width."
  alias Wyram.Playground.Course

  @widths 2..7
  @lane 7

  def course do
    lanes = Enum.with_index(@widths)

    %Course{
      id: "jump_gaps",
      starts: for({width, lane} <- lanes, do: {width, {lane * @lane + 2.5, 0.0, 12.5}}),
      boxes: Enum.flat_map(lanes, fn {width, lane} -> trench(width, lane * @lane) end)
    }
  end

  defp trench(width, x) do
    lane = x..(x + 4)

    [
      {lane, -2..-1, -width..-1, :air},
      # A step in the corner leads back out.
      {x..x, -2..-2, -1..-1, "wyram:stone"},
      {lane, -1..-1, 0..0, "wyram:wood"},
      {lane, -1..-1, (-width - 1)..(-width - 1), "wyram:wood"}
    ]
  end
end
