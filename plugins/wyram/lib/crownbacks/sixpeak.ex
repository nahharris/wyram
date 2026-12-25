defmodule Wyram.Crownbacks.Sixpeak do
  @moduledoc "The grazer. Lengths are percentages of standing length, counts are per side."
  def body do
    %{
      breed: :sixpeak,
      skull: {24, 20},
      jaw: 20,
      horns: [5, 4, 3],
      neck: {7, 16},
      chest: {15, 40},
      loin: {4, 12},
      sacrum: {4, 10},
      tail: {12, 19},
      spine: 12,
      ribs: {34, 2, 3},
      blade: 18,
      hip: 13,
      foreleg: {9, 10, 11, 5},
      hindleg: {13, 14, 12, 5},
      foot: {2, 3, 4},
      loose: [{25, 20, 4}, {15, 10, 2.5}, {11, 7, 2}],
      fused: {9, 5, 1.5}
    }
  end
end
