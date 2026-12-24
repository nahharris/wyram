defmodule Wyram.Playground.Courses.Dive do
  @moduledoc """
  Deep water to dive into and to climb out of. Platforms from 4 to 20 blocks high stand side by side
  along the near side, with a stair behind them. A platform on its own to the left has only one block
  of water in front. A raft floats across the pool. Behind it are banks from level with the water up to
  five blocks above it.
  """
  alias Wyram.Playground.Course

  @water "wyram:water"
  @stone "wyram:stone"
  @wood "wyram:wood"
  @heights [4, 8, 12, 16, 20]
  @shallow 8
  @far -26

  def course do
    %Course{id: "dive", starts: starts(), boxes: basin() ++ platforms() ++ shallow() ++ banks()}
  end

  defp starts do
    platforms = for height <- @heights, do: {height, {height - 1.5, height / 1, 3.5}}
    banks = for height <- 0..5, do: {"bank_#{height}", {height * 3 + 1.5, 0.0, -18.5}}
    [{"shore", {21.5, 0.0, 3.5}} | platforms] ++ [{"shallow", {-4.5, @shallow / 1, 3.5}} | banks]
  end

  defp basin do
    [
      {-1..23, -17..-1, (@far - 1)..0, @stone},
      {0..22, -16..-1, @far..-1, @water},
      {0..19, -1..-1, -19..-18, @wood}
    ]
  end

  # The stair goes up by one block from each column to the next, so it passes every platform.
  defp platforms do
    stair =
      for step <- 1..List.last(@heights),
          do: {(step - 1)..(step - 1), 0..(step - 1), 6..7, @stone}

    stair ++
      for {height, at} <- Enum.with_index(@heights) do
        {(height - 4)..(height - 1), 0..(height - 1), 0..5,
         if(rem(at, 2) == 0, do: @wood, else: @stone)}
      end
  end

  defp shallow do
    stair =
      for step <- 1..(@shallow - 1), do: {-6..-4, 0..(step - 1), (14 - step)..(14 - step), @stone}

    stair ++
      [
        {-6..-4, 0..(@shallow - 1), 0..6, @wood},
        {-7..-2, -2..-1, -12..0, @stone},
        {-6..-3, -1..-1, -11..-1, @water}
      ]
  end

  # Every row has its own block, so the height can be read at a glance.
  defp banks do
    for height <- 1..5, row <- 1..height do
      block = if rem(row, 2) == 1, do: @stone, else: @wood
      {(height * 3)..(height * 3 + 2), (row - 1)..(row - 1), (@far - 5)..(@far - 1), block}
    end
  end
end
