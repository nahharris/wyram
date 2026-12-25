defmodule Wyram.Playground.Courses.Hook do
  @moduledoc """
  Targets for a grappling hook. Five lanes have one 8, 16, 24, 31 and 36 blocks away from the eyes, so
  the last one is out of reach. The lower half of the sixth is smooth, and hooks don't hold on it.

  On the right a wooden beam runs 16 blocks above free ground, in front of a platform with a stair.
  """
  alias Wyram.Playground.Course

  @distances [8, 16, 24, 31, 36]
  @beam 28

  def course do
    lanes = Enum.with_index(@distances, fn distance, at -> {distance, at * 4} end)
    smooth = length(lanes) * 4

    %Course{
      id: "hook",
      starts:
        for({distance, x} <- lanes, do: {distance, {x + 1.5, 0.0, 4.0}}) ++
          [{"smooth", {smooth + 1.5, 0.0, 4.0}}, {"beams", {@beam + 0.5, 8.0, 3.5}}],
      boxes:
        Enum.flat_map(lanes, fn {distance, x} -> target(x, 3 - distance) end) ++
          [
            {smooth..(smooth + 2), 0..7, -6..-5, "wyram:stone"},
            {smooth..(smooth + 2), 0..3, -5..-5, "test_playground:smooth"}
          ] ++ beams()
    }
  end

  # Its near side is at `z + 1`.
  defp target(x, z) do
    [
      {x..(x + 2), 0..4, (z - 1)..z, "wyram:stone"},
      {x..(x + 2), 1..3, z..z, "wyram:wood"}
    ]
  end

  defp beams do
    posts =
      for z <- [-2, -20, -38] do
        [
          {(@beam + 6)..(@beam + 6), 0..17, z..z, "wyram:stone"},
          {@beam..(@beam + 5), 17..17, z..z, "wyram:stone"}
        ]
      end

    stair =
      for step <- 0..6,
          do: {(@beam - 2)..(@beam + 2), 0..step, (13 - step)..(13 - step), "wyram:stone"}

    platform = [{(@beam - 2)..(@beam + 2), 0..7, 1..6, "wyram:stone"}]
    [{@beam..@beam, 16..16, -40..0, "wyram:wood"} | List.flatten(posts)] ++ platform ++ stair
  end
end
