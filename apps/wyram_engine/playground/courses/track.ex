defmodule Wyram.Playground.Courses.Track do
  @moduledoc "A straight running track of 120 blocks, with a line across it every 10 blocks."
  alias Wyram.Playground.Course

  @length 120

  def course do
    lines = for at <- 0..@length//10, do: {0..6, -1..-1, -at..-at, "wyram:wood"}

    edges =
      for x <- [-1, 7], do: {x..x, -1..-1, -@length..0, "wyram:stone"}

    %Course{id: "track", starts: [{"start", {3.5, 0.0, 3.5}}], boxes: edges ++ lines}
  end
end
