defmodule Wyram.Crownbacks.Skull do
  @moduledoc "Blunt muzzle, paired galleries and grinding jaws under the crown."
  import Wyram.Crownbacks.Geometry

  def bones(%{breed: :sixpeak} = body, at) do
    {depth, width} = body.skull
    # Tip the muzzle toward the ground while leaving the orbit above the cheek.
    p = fn {x, y, z} -> at.({x * width / 20, y * width / 20 + z * 0.085, z * depth / 24}) end

    # Bore through the face before adding the rims, teeth and jaw.
    [
      core([
        beam(p.({-4, 0.5, -5}), p.({4, 0.5, -5}), 5.4),
        beam(p.({0, 1, -7}), p.({0, -1.5, -19}), {6, 5}),
        for(s <- [-1, 1], do: cheek(p, s))
      ]),
      for(s <- [-1, 1], do: openings(p, s)),
      cut(p.({0, 0, 2}), p.({0, 0, -6}), 2.3),
      for s <- [-1, 1] do
        [jaw(body, p, s), crown(p, s, body.horns)]
      end
    ]
  end

  def bones(body, at) do
    {length, width} = body.skull
    shovel = body.breed == :furrowhorn
    {roof, lip, brow} = if shovel, do: {1.5, 3.9, 2.8}, else: {4.2, 1.6, 5.3}
    side = width / 2 - 1.7

    [
      core([
        beam(at.({-side + 2, 0, -4}), at.({side - 2, 0, -4}), 3.7),
        beam(at.({0, roof - 1, -6}), at.({0, -1, -length + 3}), {3.7, 3}),
        beam(at.({-lip, -1.6, -length + 1.5}), at.({lip, -1.6, -length + 1.5}), 1.5)
      ]),
      for s <- [-1, 1] do
        p = fn x, y, z -> at.({s * x, y, z}) end

        core([
          chain([
            {p.(side, 0, -2), 1.7},
            {p.(side, -1.4, -7), 1.45},
            {p.(lip, -1.9, -length + 2), 1.45}
          ]),
          chain([
            {p.(side - 1, brow, -3), 1.75},
            {p.(side - 0.4, brow - 0.4, -8), 1.45},
            {p.(lip, 0, -length + 2), 1.75}
          ])
        ])
      end,
      cut(at.({0, 0, 2}), at.({0, 0, -6}), 1.8),
      for s <- [-1, 1] do
        [
          cut(
            at.({s * 9, brow - 2.3, -6.5}),
            at.({s * 2.6, brow - 2.3, -6.5}),
            if(shovel, do: 1.65, else: 2.2)
          ),
          cut(at.({s * 1.9, -0.4, -length - 1}), at.({s * 1.7, roof - 1, -9}), 1.4),
          cut(at.({s * 6, -3.25, -7}), at.({s * 3, -3.6, -15}), 1.48)
        ]
      end,
      for s <- [-1, 1] do
        [
          mandible(body, at, s, side, shovel),
          crown(at, s, body.horns, side, brow, shovel)
        ]
      end
    ]
  end

  defp mandible(%{jaw: length} = body, at, s, side, shovel) do
    chin = if shovel, do: 1.05, else: 1.85
    y = if shovel, do: -4.6, else: -5.8

    [
      solid(
        chain([
          {at.({s * side, -1, -2}), 1.45},
          {at.({s * side, y, -2.6}), 1.55},
          {at.({s * (side - 1), y, -13}), 1.1},
          {at.({s * 2, y, -length - 1}), chin},
          {at.({0, y, -length - 1}), chin}
        ])
      ),
      for i <- 0..6//every(body, 1.45) do
        x = s * (side - 0.2 * i)
        z = -5.5 - 1.45 * i
        beam(at.({x, -2.1, z}), at.({x, y, z}), {0.59, 0.51})
      end
    ]
  end

  defp crown(at, s, side_lengths, side, brow, shovel) do
    for {len, i} <- Enum.with_index(side_lengths) do
      x = if shovel, do: side - 2 + i * 1.95, else: side - 1.25 + i * 0.85
      y = brow + 0.45 - i * if(shovel, do: 1.45, else: 2.55)
      base = at.({s * x, y, -2})
      dir = unit(sub(at.({s * (x + 0.13), y + if(shovel, do: 0.09, else: 0.31), -1}), base))
      collar = add(base, mul(dir, len * 0.23))
      tip = add(base, mul(dir, len))
      point = mix(collar, tip, 0.55)

      [
        solid(beam(base, collar, {1.42, 1.22})),
        beam(collar, point, {0.97, 0.5}),
        beam(point, tip, {0.5, 0.12})
      ]
    end
  end

  defp cheek(p, s) do
    [
      beam(p.({s * 4, 0, -9}), p.({s * 2, -1.7, -19}), {4.4, 3.7}),
      chain([
        {p.({s * 7, 0, -2}), 2.6},
        {p.({s * 8, -1.8, -7}), 1.9},
        {p.({s * 6, -2.2, -12}), 1.6},
        {p.({s * 4, -3.3, -18}), 1.4}
      ]),
      beam(p.({s * 6, 4.2, -4}), p.({s * 6.5, 3.1, -11}), {2.3, 1.6})
    ]
  end

  defp openings(p, s) do
    [
      cut(p.({s * 12, 1.6, -8.3}), p.({s * 3.8, 1.1, -8.3}), {3.1, 2.55}),
      cut(p.({s * 3.1, -1.7, -25}), p.({s * 3, 0, -11.5}), {2.4, 2}),
      cut(p.({s * 7, -4.9, -8}), p.({s * 4.5, -5.1, -17.5}), 1.94),
      cut(p.({s * 7, -1.1, -22}), p.({s * 3.1, -1.7, -20.5}), 1.42)
    ]
  end

  defp jaw(%{jaw: length} = body, p, s) do
    [
      solid(
        chain([
          {p.({s * 6.5, -1, -3}), 1.95},
          {p.({s * 6.7, -6.0, -4.1}), 2.65},
          {p.({s * 5.1, -7.9, -13}), 1.55},
          {p.({s * 2.7, -7, -length}), 1.55},
          {p.({0, -6.7, -length - 0.5}), 1.55}
        ])
      ),
      for i <- 0..6//every(body, 1.6) do
        t = i / 6

        beam(
          p.({s * (6.8 - 2.3 * t), -2.85, -8 - i * 1.6}),
          p.({s * (6.3 - 2.3 * t), -6.3, -8.2 - i * 1.6}),
          {0.62, 0.56}
        )
      end
    ]
  end

  defp crown(p, s, lengths) do
    for {len, i} <- Enum.with_index(lengths) do
      root = p.({s * (3.2 + 2.85 * i), 5.95 - 1.12 * i - 0.63 * i * i, -1.75 - 0.24 * i})
      r = 1.72 - i * 0.18
      # A short flared collar gives way to a backward hook.
      {pieces, _} =
        Enum.map_reduce(
          [{0.20, 1.05, 1, 0.98}, {0.35, 0.52, 0.72, 0.52}, {0.45, -0.13, 0.52, 0.16}],
          root,
          fn {fraction, rise, a, b}, point ->
            direction = sub(p.({s * 0.26, rise, 1}), p.({0, 0, 0})) |> unit()
            tip = add(point, mul(direction, len * fraction))
            {beam(point, tip, {r * a, r * b}), tip}
          end
        )

      pieces
    end
  end
end
