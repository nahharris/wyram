defmodule Wyram.Playground.Courses.Edges do
  @moduledoc """
  Edges to hang from. Each start stands in front of one kind:

  - `along`: a long shelf, with a post in the way on the right and an end on the left.
  - `thin` and `post`: a wall and a single column that are one block thick.
  - `roof`: a roof one block above the left half of an edge. The right half is free.
  - `catch`: a gap to run and jump over. The other side is one block higher, so the hands catch it.
  - `facing`: two walls to leap between.
  - `shaft`: two high walls that only have a slot 3 blocks up. Leaping between them leads nowhere.
  """
  alias Wyram.Playground.Course

  @stone "wyram:stone"
  @wood "wyram:wood"

  def course do
    %Course{
      id: "edges",
      starts: [
        {"along", {4.5, 0.0, 2.5}},
        {"thin", {15.5, 0.0, 2.5}},
        {"post", {21.5, 0.0, 2.5}},
        {"roof", {26.5, 0.0, 2.5}},
        {"catch", {35.5, 4.0, 11.5}},
        {"facing", {44.5, 0.0, 2.5}},
        {"shaft", {54.0, 0.0, 2.5}}
      ],
      boxes:
        [
          {0..9, 0..2, -4..-1, @stone},
          {8..8, 0..3, 0..0, @wood},
          {13..17, 0..2, -1..-1, @stone},
          {21..21, 0..2, -1..-1, @stone},
          {25..30, 0..1, -4..-1, @stone},
          {25..27, 3..3, -4..-1, @wood}
        ] ++ gap() ++ facing() ++ shaft()
    }
  end

  # Two steps lead up to the start.
  defp gap do
    [
      {34..36, 0..3, 0..12, @stone},
      {34..36, 0..1, 13..14, @wood},
      {34..36, 0..4, -13..-7, @stone}
    ]
  end

  defp facing, do: [{41..42, 0..2, -8..-1, @stone}, {46..47, 0..2, -8..-1, @stone}]

  defp shaft do
    [
      {51..56, 0..9, -7..-1, @stone},
      {53..54, 0..9, -6..-1, :air},
      {52..55, 3..4, -5..-2, :air}
    ]
  end
end
