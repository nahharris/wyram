defmodule Wyram.Playground.Courses.LavaPool do
  @moduledoc """
  A lava pool with a shelf one block deep on both ends, a deep part between them and two posts. Lava is
  thicker than water, so everything in it goes slowly. A platform beside it leads into the deep part.
  """
  alias Wyram.Playground.Course

  @lava "wyram:lava"
  @stone "wyram:stone"

  def course do
    %Course{
      id: "lava_pool",
      starts: [{"shore", {3.5, 0.0, 3.5}}, {"platform", {8.5, 4.0, -6.5}}],
      boxes:
        [
          {-1..7, -5..-1, -15..0, @stone},
          {0..6, -1..-1, -14..-1, @lava},
          {0..6, -4..-1, -12..-3, @lava},
          {2..2, -4..1, -6..-6, @stone},
          {5..5, -4..1, -9..-9, @stone},
          {8..9, 0..3, -8..-6, @stone}
        ] ++ for(step <- 1..3, do: {8..9, 0..(step - 1), (-2 - step)..(-2 - step), @stone})
    }
  end
end
