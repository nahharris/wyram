defmodule Wyram.Crownbacks.Skull do
  @moduledoc "Blunt muzzle, paired galleries and grinding jaws under the crown."
  import Wyram.Crownbacks.Geometry

  def bones(body, at) do
    {depth, width} = body.skull
    p = fn {x, y, z} -> at.({x * width / 20, y * width / 20, z * depth / 24}) end

    # Bore through the face before adding the rims, teeth and jaw.
    [
      beam(p.({-4, 0.5, -5}), p.({4, 0.5, -5}), 5.4),
      beam(p.({0, 1, -7}), p.({0, -1.5, -19}), {6, 5}),
      for(s <- [-1, 1], do: cheek(p, s)),
      for(s <- [-1, 1], do: openings(p, s)),
      cut(p.({0, 0, 2}), p.({0, 0, -6}), 2.3),
      for s <- [-1, 1] do
        [jaw(p, s, body.jaw), crown(p, s, body.horns)]
      end
    ]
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
      cut(p.({s * 9, -4.8, -9}), p.({s * 2, -4.8, -16}), 1.75)
    ]
  end

  defp jaw(p, s, length) do
    [
      chain([
        {p.({s * 6, -1, -3}), 1.65},
        {p.({s * 6.3, -5.6, -4.4}), 2.45},
        {p.({s * 4.7, -6.5, -13}), 1.42},
        {p.({s * 2.1, -6.3, -length}), 1.65},
        {p.({0, -6, -length - 0.5}), 1.55}
      ]),
      for i <- 0..6 do
        t = i / 6

        beam(
          p.({s * (5.6 - 1.3 * t), -3.6, -8 - i * 1.35}),
          p.({s * (5.6 - 1.3 * t), -4.85, -8.2 - i * 1.35}),
          {0.69, 0.57}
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
