defmodule Wyram.Crownbacks.Breaks do
  @moduledoc """
  What the oldest pieces lost: a torn rim, a snapped shaft, a few long cracks.

  Wear pits every surface alike. These breaks are the same at every site of a piece, stay
  clear of the marks that name it, and lie within its outline, so no site moves.
  """
  import Wyram.Crownbacks.Geometry

  @doc "`at` is the frame in which the piece was built."
  def skull(%{breed: :sixpeak}, at) do
    [
      # The tip of one high horn, a bite out of the brow, and a crack along the roof.
      lost(at.({4.7, 7.6, 2.4}), at.({4.9, 7.9, 4}), 1.3),
      lost(at.({-8.6, 4.9, -6.2}), at.({-8.2, 5.2, -4.4}), 1.7),
      crack(at, [
        {-4.6, 5.4, -3},
        {-2, 5.7, -6.5},
        {-2.6, 5, -9.5},
        {0.6, 4.7, -11.5},
        {1, 3.8, -16}
      ])
    ]
  end

  def skull(%{breed: breed, skull: {length, width}, horns: [horn | _]}, at) do
    {roof, brow} = if breed == :furrowhorn, do: {1.5, 2.8}, else: {4.2, 5.3}
    side = width / 2 - 1.7

    [
      lost(
        at.({side - 1, brow + 0.6, 0.7 * horn - 2}),
        at.({side - 1, brow + 1, horn - 2.1}),
        0.6
      ),
      lost(at.({1.2 - side, brow + 1.5, -5.4}), at.({1 - side, brow + 1.3, -6.6}), 1.1),
      crack(at, [
        {-1.8, roof + 2, -4.5},
        {0.4, roof + 2.6, -6.5},
        {-0.5, roof + 1.9, -9},
        {0.8, roof * 0.5 + 2, -length + 6}
      ])
    ]
  end

  # One runner of the knee has a piece out of it. A crack winds along the shaft from there.
  def thigh do
    [
      lost({1.9, 2.5, 6.1}, {2.3, 2.9, 5}, 0.95),
      for(
        [{a, b}, {c, d}] <-
          Enum.chunk_every(
            [{4.6, 0.3}, {3, 0.9}, {1.8, 0.5}, {0.2, 1.4}, {-1.6, 1.9}],
            2,
            1,
            :discard
          ),
        do: lost(around(a, b), around(c, d), 0.24)
      )
    ]
  end

  defp around(z, angle) do
    # The shaft is thinnest just behind the middle.
    r = 1.12 + 0.08 * abs(z)
    {r * :math.sin(angle), 1.4 + r * :math.cos(angle), z}
  end

  # The highest edge of the plate is torn. The scoop and its two corners stay.
  def shield(%{loose: [{length, width, thick} | _]}, at) do
    [
      lost(
        at.({0.43 * width, 0, -0.08 * length}),
        at.({0.4 * width, 0.05 * width, 0}),
        0.46 * thick
      ),
      crack(at, [
        {0.33 * width, 0.12 * width + 0.45 * thick, -0.03 * length},
        {0.2 * width, 0.17 * width + 0.45 * thick, 0.04 * length},
        {0.1 * width, 0.18 * width + 0.45 * thick, -0.01 * length},
        {-0.02 * width, 0.17 * width + 0.45 * thick, 0.05 * length}
      ])
    ]
  end

  # The ulna has snapped between elbow and wrist. Both halves lie in place.
  def arm, do: lost({2.2, 1.7, 1}, {2.6, 1.4, 1.3}, 0.64)

  # All three toes still rise from the wrist. One has lost the point of its claw.
  def claws, do: lost({3.75, 1, -2.8}, {3.9, 0.7, -3.1}, 0.5)

  # Two of the arches over the passage have fallen in, and one flare is gone.
  def neck(:run) do
    [
      lost({1.6, 3.6, -5.6}, {2.6, 3.2, -4.6}, 1.35),
      lost({-1.4, 3.7, 5.2}, {-0.4, 4, 6.1}, 1.35),
      lost({5.6, 2.4, 11.8}, {5.9, 2.4, 12.4}, 1.5)
    ]
  end

  def neck(:single) do
    at = fn p -> p end

    [
      lost({-2.6, 4, 1.4}, {-1.6, 4.6, 2}, 0.95),
      crack(at, [{2.6, 3.7, -1.6}, {2.9, 2.6, -0.4}, {2.7, 3, 0.7}, {3.1, 1.6, 1.8}])
    ]
  end

  # Wide enough to see at the smallest size, and only as deep.
  defp crack(at, points),
    do: for(part <- chain(for p <- points, do: {at.(p), 0.42}), do: lost_part(part))

  defp lost_part(part), do: %{part | block: :lost}
end
