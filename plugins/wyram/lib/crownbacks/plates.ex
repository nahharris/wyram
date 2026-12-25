defmodule Wyram.Crownbacks.Plates do
  @moduledoc "Vaulted shields. The long front corner and scooped trailing edge survive a fall."
  import Wyram.Crownbacks.Geometry
  alias Wyram.Crownbacks.Breaks

  # Cross sections from front to rear. Each pair describes the two sides of the lip.
  @sections [
    {-0.30, -0.24},
    {-0.39, 0.03},
    {-0.4, 0.21},
    {-0.35, 0.33},
    {-0.27, 0.39},
    {-0.15, 0.4},
    {-0.05, 0.36},
    {0.01, 0.28},
    {0.04, 0.21},
    {0.02, 0.13},
    {-0.02, 0.01}
  ]

  # The digger's low crescent has an extra pair behind it. The browser's
  # rounded wedge ends in a short trailing corner.
  @outlines %{
    sixpeak: @sections,
    furrowhorn: [
      {-0.38, -0.23},
      {-0.4, 0.09},
      {-0.35, 0.29},
      {-0.23, 0.36},
      {-0.12, 0.35},
      {-0.1, 0.27},
      {-0.17, 0.14},
      {-0.24, -0.13}
    ],
    windcomb: [
      {-0.38, -0.21},
      {-0.4, 0.08},
      {-0.31, 0.32},
      {-0.19, 0.40},
      {-0.06, 0.35},
      {0.02, 0.25},
      {0.01, 0.14},
      {-0.06, 0.04}
    ]
  }
  def fallen(body, pose) do
    for {{_, width, _} = size, i} <- Enum.with_index(body.loose), s <- [-1, 1] do
      spacing = if length(body.loose) == 4, do: 0.25, else: 0.33
      joint = Enum.at(pose.chest, round(length(pose.chest) * (0.14 + i * spacing)))
      # Slide out from the local rib, independent of the roll of the torso.
      {x, _, z} = joint.center
      {a, _, b} = unit(joint.step)
      distance = s * (13 + width * 0.47 + i * 2 + if(pose.pose == :side, do: 6, else: 0))

      center =
        {x + distance * b, if(i == 1 and s == -1, do: 1.75, else: 0.6),
         z - distance * a + s * (4 - i * 3)}

      yaw = :math.atan2(a, b) + s * (0.31 + i * 1.18)
      roll = if i == 1 and s == -1, do: 3.02, else: s * (0.15 + i * 0.025)
      shield(body, size, frame(center, yaw, roll))
    end
  end

  # A plate on its own. It stands on the two corners of its scooped edge, sunk into the
  # ground, and leans back over its hollow side. So the scoop is a way in under the vault,
  # and the outline of the breed shows from afar.
  @lean 0.45
  # How far to turn a plate until both corners are level, and how high they stand.
  @stands %{sixpeak: {0.385, 4.5}, furrowhorn: {0.146, 3.6}, windcomb: {0.337, 3.5}}

  def standing(body) do
    {turn, height} = @stands[body.breed]
    {c, s} = {:math.cos(turn), :math.sin(turn)}
    {across, up} = {:math.sin(@lean), :math.cos(@lean)}

    at = fn {x, y, z} ->
      {rise, along} = {x * c - z * s, z * c + x * s}
      {y * up - rise * across, height + rise * up + y * across, along}
    end

    # Twice the strips, because wear would open the seams of a plate that stands alone.
    [plate(hd(body.loose), at, between(@outlines[body.breed])), Breaks.shield(body, at)]
  end

  def shield(body, size, at), do: plate(size, at, @outlines[body.breed])

  defp between([{a, b} = first, {c, d} = next | rest]),
    do: [first, {(a + c) / 2, (b + d) / 2} | between([next | rest])]

  defp between(last), do: last

  defp plate({length, width, thick}, at, outline) do
    lip = thick * 0.50
    span = length - 2 * lip

    sections =
      for {{low, high}, i} <- Enum.with_index(outline) do
        t = i / (length(outline) - 1)
        z = span * (t - 0.5)
        rise = :math.sin(:math.pi() * t) * width
        point = fn u, h -> at.({width * (low + u * (high - low)), h * rise, z}) end
        [point.(0, 0.035), point.(0.31, 0.165), point.(0.65, 0.19), point.(1, 0.04)]
      end

    # A thinner edge just behind the roll puts a trough around the dome.
    slab =
      for [a, b, c, d] <- sections do
        chain([{a, thick * 0.27}, {b, thick * 0.44}, {c, thick * 0.46}, {d, thick * 0.27}])
      end

    edge = fn p -> add(p, sub(at.({0, thick * 0.25, 0}), at.({0, 0, 0}))) end
    outline = Enum.map(sections, &hd/1) ++ Enum.map(Enum.reverse(sections), &List.last/1)
    rim = Enum.map(outline, edge)
    solid([slab, chain(for p <- rim ++ [hd(rim)], do: {p, lip})])
  end
end
