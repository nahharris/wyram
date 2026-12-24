defmodule Wyram.Playground.Courses.Platforms do
  @moduledoc """
  A stair of one-block steps with a wooden platform at each drop height. A platform is wide
  enough for a run-up. Step or run off its right side to fall to the ground: lightly from 3
  blocks, heavily or into a roll from 6 and more. The start on a platform is named after its
  height.
  """
  alias Wyram.Playground.Course

  @heights [3, 6, 9, 12, 18, 24]
  @stair 0..2
  @platform 0..8

  def course do
    {steps, _} =
      Enum.map_reduce(1..List.last(@heights), -1, fn height, z ->
        length = if height in @heights, do: 5, else: 2
        {{height, (z - length + 1)..z}, z - length}
      end)

    platforms =
      for {height, z.._//_} <- steps, height in @heights, do: {height, {2.5, height / 1, z + 2.5}}

    %Course{
      id: "platforms",
      starts: [{"ground", {1.5, 0.0, 3.5}} | platforms],
      boxes: Enum.flat_map(steps, &step/1)
    }
  end

  defp step({height, zs}) do
    {xs, top} =
      if height in @heights, do: {@platform, "wyram:wood"}, else: {@stair, "wyram:stone"}

    [{xs, 0..(height - 1), zs, "wyram:stone"}, {xs, (height - 1)..(height - 1), zs, top}]
  end
end
