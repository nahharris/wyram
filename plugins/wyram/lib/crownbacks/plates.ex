defmodule Wyram.Crownbacks.Plates do
  @moduledoc "Vaulted shields. The long front corner and scooped trailing edge survive a fall."
  import Wyram.Crownbacks.Geometry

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

  def fallen(body, pose) do
    for {{_, width, _} = size, i} <- Enum.with_index(body.loose), s <- [-1, 1] do
      joint = Enum.at(pose.chest, round(length(pose.chest) * (0.14 + i * 0.33)))
      # Slide out from the local rib, independent of the roll of the torso.
      {x, _, z} = joint.center
      {a, _, b} = unit(joint.step)
      distance = s * (13 + width * 0.47 + i * 2 + if(pose.pose == :side, do: 6, else: 0))

      center =
        {x + distance * b, if(i == 1 and s == -1, do: 1.75, else: 0.6),
         z - distance * a + s * (4 - i * 3)}

      yaw = :math.atan2(a, b) + s * (0.31 + i * 1.18)
      roll = if i == 1 and s == -1, do: 3.02, else: s * (0.15 + i * 0.025)
      shield(size, frame(center, yaw, roll))
    end
  end

  def shield({length, width, thick}, at) do
    lip = thick * 0.50
    span = length - 2 * lip

    sections =
      for {{low, high}, i} <- Enum.with_index(@sections) do
        t = i / 10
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
    [slab, chain(for p <- rim ++ [hd(rim)], do: {p, lip})]
  end
end
