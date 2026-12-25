defmodule Wyram.Playground.Courses.LowTunnels do
  @moduledoc "Tunnels one block high: a short one to duck under, a long one and one with two corners."
  alias Wyram.Playground.Course

  @rock "wyram:stone"

  def course do
    %Course{
      id: "low_tunnels",
      starts: [
        {"short", {2.5, 0.0, 4.5}},
        {"long", {9.5, 0.0, 4.5}},
        {"bend", {16.0, 0.0, 4.5}}
      ],
      boxes: [
        {0..4, 0..2, -1..-1, @rock},
        {1..3, 0..0, -1..-1, :air},
        {7..11, 0..2, -8..-1, @rock},
        {8..10, 0..0, -8..-1, :air},
        {14..22, 0..2, -8..-1, @rock},
        {15..16, 0..0, -5..-1, :air},
        {15..21, 0..0, -5..-4, :air},
        {20..21, 0..0, -8..-4, :air}
      ]
    }
  end
end
