defmodule Wyram.Playground.Courses.Bounce do
  @moduledoc """
  Trampolines and Puffcaps in three parts, from left to right:

  - A stair with platforms at 3, 6 and 12 blocks. Step off the right side of one onto the trampoline
    below it. The start on a platform is named after its height.
  - A hall of Puffcaps: a ceiling just above the head to jump against, and a wall to run into.
  - A chain of trampolines over a trench. The gaps get longer, and the end is a wall of 4 blocks. Press
    jump at every contact to get there.
  """
  alias Wyram.Playground.Course

  @trampoline "wyram:trampoline"
  @puffcap "wyram:puffcap"
  @stone "wyram:stone"
  @wood "wyram:wood"

  @heights [3, 6, 12]
  # The first and the last block of each trampoline of the chain, counted forward from its start.
  @chain [{4, 8}, {13, 17}, {24, 28}]
  @trench 32
  @goal 4

  def course do
    platforms = for height <- @heights, do: {height, {4.0, height / 1, 0.5 - height}}

    %Course{
      id: "bounce",
      starts: [
        {"drops", {1.5, 0.0, 3.5}},
        {"cap", {21.5, 0.0, 6.5}},
        {"chain", {32.5, 0.0, 8.5}} | platforms
      ],
      boxes: drops() ++ hall() ++ chain()
    }
  end

  defp drops do
    # The last step is as long as its platform.
    stair =
      for step <- 1..12, do: {0..2, 0..(step - 1), (-step - div(step, 12))..-step, @stone}

    Enum.flat_map(@heights, fn height ->
      [
        {3..5, (height - 1)..(height - 1), (-height - 1)..(1 - height), @wood},
        {6..12, -1..-1, (-height - 1)..(1 - height), @trampoline}
      ]
    end) ++ stair
  end

  defp hall do
    [
      {17..25, 0..2, -3..2, @wood},
      {18..24, 0..1, -3..2, :air},
      {18..24, 2..2, -3..2, @puffcap},
      {18..24, 0..5, -15..-14, @puffcap}
    ]
  end

  defp chain do
    trampolines =
      for {first, last} <- @chain, do: {30..34, -1..-1, -last..-first, @trampoline}

    [
      {29..35, -4..-1, -@trench..-1, @stone},
      {30..34, -3..-1, -@trench..-1, :air},
      # Steps lead back out.
      {30..30, -3..-3, -3..-1, @stone},
      {30..30, -2..-2, -2..-1, @stone},
      {29..35, 0..(@goal - 1), (-@trench - 5)..(-@trench - 1), @stone},
      {29..35, (@goal - 1)..(@goal - 1), (-@trench - 5)..(-@trench - 1), @wood}
    ] ++ trampolines
  end
end
