defmodule Wyram.Crownbacks.Furrowhorn do
  @moduledoc "The digger. Lengths are percentages of standing length, counts are per side."
  def body do
    %{
      breed: :furrowhorn,
      skull: {19, 15},
      jaw: 16,
      horns: [3.5, 4],
      neck: {7, 13},
      chest: {14, 33},
      loin: {2, 5},
      sacrum: {4, 10},
      tail: {24, 32},
      spine: 4,
      ribs: {22, 1.6, 4},
      blade: 14,
      hip: 13,
      foreleg: {7, 9, 11, 3},
      hindleg: {8, 10, 9, 3},
      foot: {2, 3, 5},
      loose: [{17, 11, 3}, {11, 7, 2}, {9, 6, 2}, {8, 5, 1.5}],
      fused: {7, 4, 1.5}
    }
  end
end
