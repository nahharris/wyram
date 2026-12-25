defmodule Wyram.Crownbacks.Windcomb do
  @moduledoc "The browser. Lengths are percentages of standing length, counts are per side."
  def body do
    %{
      breed: :windcomb,
      skull: {20, 14},
      jaw: 16,
      horns: [5, 4.5],
      neck: [2, 5.4, 5.4, 5.4, 5.4, 5.4, 2],
      chest: {13, 36},
      loin: {3, 9},
      sacrum: {3, 9},
      tail: {18, 44},
      spine: 7,
      ribs: {27, 2, 5},
      blade: 23,
      hip: 14,
      foreleg: {15, 18, 20, 10},
      hindleg: {17, 16, 15, 9},
      foot: {2, 2, 6},
      loose: [{20, 15, 3}, {12, 9, 2}, {9, 6, 1.5}],
      fused: {6, 4, 1}
    }
  end
end
