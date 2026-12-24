defmodule Wyram.Crownbacks.Axial do
  @moduledoc "Vertebrae with projecting spines and one pair of ribs per thoracic joint."
  import Wyram.Crownbacks.Geometry

  def bones(body, pose) do
    axial(body, pose, 0..(length(pose.chest) - 1))
  end

  def forequarters(body, pose) do
    axial(body, %{pose | loin: [], sacrum: [], tail: []}, 0..8)
  end

  def arches(body) do
    pose = Wyram.Crownbacks.Pose.lay(body, :kneeling)

    chest =
      for joint <- pose.chest do
        {x, y, z} = joint.center
        center = {x, y - 8, z - 4}
        %{joint | center: center, at: frame(center, 0, 0.08)}
      end

    axial(body, %{pose | chest: chest, neck: [], loin: [], sacrum: [], tail: []}, 4..9)
  end

  defp axial(body, pose, section) do
    [
      for(j <- pose.neck, do: vertebra(j, 2.25, 3)),
      for(
        j <- Enum.slice(pose.chest, section),
        do: vertebra(j, 2.1, body.spine * (1 - 0.72 * abs(j.t - 0.2) / 0.8))
      ),
      for(j <- pose.loin, do: vertebra(j, 1.9, 3.4)),
      for(j <- pose.sacrum, do: vertebra(j, 2, 2.5)),
      for(j <- pose.tail, do: vertebra(j, 1.65 - 1.19 * j.t, 2.1 * (1 - j.t))),
      ribs(body, pose, section)
    ]
  end

  defp vertebra(%{at: at, step: delta, center: c}, r, height) do
    # Wider front lip, lower body, transverse processes and a blade leaning aft.
    [
      beam(sub(c, mul(delta, 0.33)), add(c, mul(delta, 0.34)), {r, r * 0.84}),
      beam(at.({-1.65 * r, 0, 0}), at.({1.65 * r, 0, 0}), r * 0.44),
      beam(at.({0, r * 0.38, 0}), at.({0, height, 0.32 * height}), {0.57 * r, 0.35 * r}),
      ball(at.({0, height, 0.32 * height}), r * 0.38)
    ]
  end

  # The dry lower ends turn back in, with a gap where cartilage once was.
  @arc [
    {1.3, 0, 0},
    {5.5, -0.7, 1.1},
    {9.1, -4.4, 2.5},
    {10.8, -9.7, 3.7},
    {10.4, -15.3, 4.1},
    {8.8, -19.8, 3.8},
    {5.6, -22.8, 3.1},
    {1.8, -23.6, 2.3}
  ]
  defp ribs(body, pose, section) do
    {longest, diameter, free} = body.ribs

    arc_length =
      for [a, b] <- Enum.chunk_every(@arc, 2, 1, :discard), reduce: 0 do
        length -> length + length_of(sub(a, b))
      end

    for {joint, i} <- Enum.with_index(pose.chest), i in section, s <- [-1, 1] do
      count = length(pose.chest)
      short = max(0, i + 1 - (count - free))
      scale = longest / arc_length * (1 - 0.72 * (joint.t - 0.42) ** 2)
      points = Enum.take(@arc, length(@arc) - short)

      for {{x, y, z}, k} <- Enum.with_index(points) do
        r =
          case k do
            0 -> 1.2
            1 -> 1.0
            _ -> 1 - 0.24 * (k / 7) ** 3
          end

        {joint.at.({s * x * scale, y * scale, z * scale}), r * diameter / 2}
      end
      |> chain()
    end
  end
end
