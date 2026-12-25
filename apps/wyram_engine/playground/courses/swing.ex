defmodule Wyram.Playground.Courses.Swing do
  @moduledoc """
  Beams to swing from, in four lanes. Each begins on a platform with a stair behind it. Shoot the beam
  ahead and walk off the edge. On the way up shoot the next beam, or look away from it and let go.

  - The first leads over a gap of 24 blocks to an island. The next island is so far away that it takes
    two swings.
  - In the second the swing dips into a pool, and a leap out of the water begins another one.
  - In the third a trampoline throws the swing back. A plate hangs there above the way: the rope goes
    through it.
  - The fourth is a long row of beams at two heights, without anything to stand on in between. One press
    for each beam leads to the far end.
  """
  alias Wyram.Playground.Course

  @stone "wyram:stone"
  @wood "wyram:wood"

  def course do
    %Course{
      id: "swing",
      starts: [
        {"islands", {2.5, 12.0, 1.5}},
        {"pool", {14.5, 4.0, 1.5}},
        {"trampoline", {26.5, 8.0, 1.5}},
        {"row", {38.5, 16.0, 1.5}}
      ],
      boxes: islands(0) ++ pool(12) ++ trampoline(24) ++ row(36)
    }
  end

  defp islands(x) do
    beams = for z <- [-11, -42, -62], do: beam(x, 24, z)

    islands =
      for {back, front} <- [{-30, -24}, {-86, -74}], do: {x..(x + 4), 0..9, back..front, @stone}

    platform(x, 12) ++ List.flatten(beams) ++ islands
  end

  defp pool(x) do
    [{x..(x + 4), -8..-1, -24..-3, "wyram:water"}] ++ platform(x, 4) ++ beam(x, 12, -12)
  end

  defp trampoline(x) do
    [
      {x..(x + 4), 12..15, -16..-16, @wood},
      {x..(x + 4), 0..14, -22..-22, "wyram:trampoline"}
    ] ++ platform(x, 8) ++ beam(x, 20, -12)
  end

  defp row(x) do
    beams =
      for {z, y} <- [{-12, 28}, {-32, 31}, {-52, 28}, {-72, 31}, {-92, 28}], do: beam(x, y, z)

    platform(x, 16) ++ List.flatten(beams) ++ [{x..(x + 4), 0..13, -124..-106, @stone}]
  end

  # Its edge is at z = 0, and the stair comes up from behind.
  defp platform(x, height) do
    stair =
      for step <- 1..(height - 1),
          do: {x..(x + 4), 0..(step - 1), (4 + height - step)..(4 + height - step), @stone}

    [{x..(x + 4), 0..(height - 1), 0..4, @stone} | stair]
  end

  defp beam(x, y, z) do
    [{x..(x + 4), y..y, z..z, @wood}, {(x + 5)..(x + 5), 0..y, z..z, @stone}]
  end
end
