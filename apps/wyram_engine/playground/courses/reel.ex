defmodule Wyram.Playground.Courses.Reel do
  @moduledoc """
  Places to reel up to, in three lanes. Shoot the hook and hold its key.

  - The first is a cliff of 24 blocks. Hook its highest block, reel up, hold W on the way and climb over
    the edge.
  - The second has a roof 20 blocks up, far out from its cliff. Below it a reel ends right under the
    block.
  - In the third a swing under a beam leads to a wall that is higher than the platform. Swinging alone
    ends at the wall. Reeling in at the lowest point and letting go on the way up leads onto it.
  """
  alias Wyram.Playground.Course

  @stone "wyram:stone"
  @wood "wyram:wood"

  def course do
    %Course{
      id: "reel",
      starts: [
        {"cliff", {2.5, 0.0, 12.5}},
        {"roof", {14.5, 0.0, 12.5}},
        {"swing", {26.5, 12.0, 1.5}}
      ],
      boxes: cliff(0) ++ roof(12) ++ swing(24)
    }
  end

  defp cliff(x), do: [{x..(x + 4), 0..23, -8..-1, @stone}]

  defp roof(x) do
    [{x..(x + 4), 0..19, -8..-7, @stone}, {x..(x + 4), 20..21, -8..-1, @wood}]
  end

  defp swing(x) do
    stair =
      for step <- 1..11, do: {x..(x + 4), 0..(step - 1), (16 - step)..(16 - step), @stone}

    [
      {x..(x + 4), 0..11, 0..4, @stone},
      {x..(x + 4), 26..26, -14..-14, @wood},
      {(x + 5)..(x + 5), 0..26, -14..-14, @stone},
      {x..(x + 4), 0..19, -40..-28, @stone}
      | stair
    ]
  end
end
