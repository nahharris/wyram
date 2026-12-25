defmodule Wyram.Crownbacks.Axial do
  @moduledoc "Vertebrae with projecting spines and one pair of ribs per thoracic joint."
  import Wyram.Crownbacks.Geometry
  alias Wyram.Crownbacks.Pose

  def bones(body, pose) do
    axial(body, pose, 0..(length(pose.chest) - 1), %{})
  end

  def forequarters(body, pose) do
    axial(body, %{pose | loin: [], sacrum: [], tail: []}, 0..8, %{})
  end

  @nothing %{neck: [], chest: [], loin: [], sacrum: [], tail: []}

  @doc """
  Only some runs of the spine. `section` selects the joints of the chest. `snapped` gives the
  number of points, of eight, that are left of a rib by its joint and side. One leaves none.
  """
  def portion(body, runs, section \\ 0..-1//1, snapped \\ %{}),
    do: axial(body, Map.merge(@nothing, runs), section, snapped)

  def arches(body) do
    pose = Pose.lay(body, :kneeling)

    chest =
      for joint <- pose.chest do
        {x, y, z} = joint.center
        center = {x, y - 8, z - 4}
        %{joint | center: center, at: frame(center, 0, 0.08)}
      end

    # All twelve arches still spring from the spine. Three lost their lower ends.
    portion(body, %{chest: chest}, 4..9, %{{5, 1} => 6, {8, 1} => 5, {7, -1} => 6})
  end

  def neck(body, which) do
    lengths = if which == :single, do: [Enum.at(body.neck, 3)], else: body.neck

    {bones, _} =
      Enum.map_reduce(lengths, -Enum.sum(lengths) / 2, fn span, z ->
        # A joint on its own lies higher, so that one can see and walk through it.
        height = if which == :single, do: 1.0, else: 0.4
        at = frame({0, height, z + span / 2}, 0, 0.16)
        {flared(at, span), z + span}
      end)

    bones
  end

  # A young joint is too small for its passage. It keeps the waist and the swept flares.
  defp cervical(%{breed: :windcomb, grain: _}, j, detail) do
    half = max(0.3, length_of(j.step) / 2 - 0.6)
    end_at = fn t -> add(j.center, mul(j.step, t)) end

    [
      beam(end_at.(-0.5), j.center, {2.1, 1.35}),
      beam(j.center, end_at.(0.5), {1.35, 2.3}),
      if detail do
        [
          beam(j.at.({0, 1, 0}), j.at.({0, 4.1, 0.9 * half}), {0.9, 0.6}),
          for(s <- [-1, 1], do: beam(j.center, j.at.({s * 4.6, 0.9, half}), {0.9, 0.55}))
        ]
      else
        []
      end
    ]
  end

  defp cervical(%{breed: :windcomb}, j, _) do
    # Pitch the rings with the joint so their openings face one another.
    {_, rise, _} = j.step
    length = length_of(j.step)
    sin = rise / length
    cos = :math.sqrt(1 - sin * sin)
    flared(fn {x, y, z} -> j.at.({x, y * cos + z * sin, z * cos - y * sin}) end, length)
  end

  defp cervical(%{breed: :furrowhorn}, j, detail), do: vertebra(j, 2, 1.65, detail)
  defp cervical(_, j, detail), do: vertebra(j, 2.25, 3, detail)

  # A low solid body below the arch, unequal swept flares and a continuous
  # passage three percent of standing length across.
  defp flared(at, span) do
    half = max(0.1, span / 2 - 1.12)

    ring = fn i, radius, z ->
      angle = i * :math.pi() / 4
      at.({radius * :math.sin(angle), 0.8 + radius * :math.cos(angle), z})
    end

    [
      core([
        for s <- [-1, 1] do
          z = s * half

          [
            chain(for i <- 0..8, do: {ring.(i, 2.65, z), 1.0}),
            beam(
              at.({s * 1.9, 0.5, -half}),
              at.({s * (4.55 + s * 0.65), 1.7, half}),
              {1.25, 0.77}
            )
          ]
        end,
        for i <- 0..7 do
          beam(ring.(i, 2.1, -half), ring.(i, 2.1, half), if(i == 4, do: 1.45, else: 0.86))
        end
      ]),
      cut(at.({0, 0.8, -span / 2}), at.({0, 0.8, span / 2}), 1.5)
    ]
  end

  defp caudal(%{breed: :furrowhorn}, j, detail),
    do: vertebra(j, 0.45 + 2.55 * (1 - j.t), 3.2 * (1 - j.t), detail)

  defp caudal(%{breed: :windcomb}, j, detail),
    do: vertebra(j, 1.4 - j.t, 1.65 * (1 - j.t), detail)

  defp caudal(_, j, detail), do: vertebra(j, 1.65 - 1.19 * j.t, 2.1 * (1 - j.t), detail)

  defp axial(body, pose, section, snapped) do
    [
      row(body, pose.neck, &cervical(body, &1, &2)),
      row(
        body,
        pose.chest,
        &vertebra(&1, 2.1, body.spine * (1 - 0.72 * abs(&1.t - 0.2) / 0.8), &2)
      )
      |> Enum.slice(section),
      row(body, pose.loin, &vertebra(&1, 1.9, 3.4, &2)),
      row(body, pose.sacrum, &vertebra(&1, 2, 2.5, &2)),
      row(body, pose.tail, &caudal(body, &1, &2)),
      ribs(body, pose, section, snapped)
    ]
  end

  # Calls `make` with each joint and whether it shows its processes.
  defp row(body, joints, make) do
    for {joint, i} <- Enum.with_index(joints),
        do: make.(joint, rem(i, every(body, length_of(joint.step))) == 0)
  end

  defp vertebra(%{step: delta, center: c} = joint, r, height, detail) do
    # Wider front lip, lower body, transverse processes and a blade leaning aft.
    [
      beam(sub(c, mul(delta, 0.33)), add(c, mul(delta, 0.34)), {r, r * 0.84}),
      if(detail, do: processes(joint, r, height), else: [])
    ]
  end

  defp processes(%{at: at}, r, height) do
    [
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
  @bows %{
    sixpeak: @arc,
    furrowhorn: [
      {1.2, 0, 0},
      {5, -0.3, 0.4},
      {8.5, -2.2, 1},
      {10, -5.4, 1.7},
      {10, -9, 2.1},
      {9, -12, 2.3},
      {7, -14, 2.4},
      {5, -14.5, 2.3}
    ],
    windcomb: [
      {1, 0, 0},
      {4, -0.6, 2},
      {7, -3, 4.2},
      {8.4, -7, 6.4},
      {8, -11, 7.5},
      {6.2, -14.5, 8.2},
      {4, -17, 8.6},
      {1.7, -18, 9}
    ]
  }

  defp ribs(body, pose, section, snapped) do
    arc = @bows[body.breed]
    {longest, diameter, free} = body.ribs

    arc_length =
      for [a, b] <- Enum.chunk_every(arc, 2, 1, :discard), reduce: 0 do
        length -> length + length_of(sub(a, b))
      end

    for {joint, i} <- Enum.with_index(pose.chest),
        i in section,
        rem(i, every(body, length_of(joint.step))) == 0,
        s <- [-1, 1] do
      count = length(pose.chest)
      short = max(0, i + 1 - (count - free))
      scale = longest / arc_length * (1 - 0.72 * (joint.t - 0.42) ** 2)
      whole = length(arc) - short
      left = min(whole, Map.get(snapped, {i, s}, whole))

      points =
        for {{x, y, z}, k} <- arc |> Enum.take(left) |> Enum.with_index() do
          r =
            case k do
              0 -> 1.2
              1 -> 1.0
              _ -> 1 - 0.24 * (k / 7) ** 3
            end

          {joint.at.({s * x * scale, y * scale, z * scale}), r * diameter / 2}
        end

      [chain(points), if(left < whole, do: broken(points), else: [])]
    end
  end

  defp broken(points) do
    case Enum.take(points, -2) do
      [{from, _}, {to, r}] -> splinter(from, to, r)
      _ -> []
    end
  end
end
