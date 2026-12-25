defmodule Wyram.Crownbacks.Pose do
  @moduledoc "Lay out the spine by walking joint to joint, preserving the length of each run."
  import Wyram.Crownbacks.Geometry

  def lay(%{breed: :sixpeak} = body, pose) do
    {height, roll, bend} =
      case pose do
        :kneeling -> {18.8, 0.06, 0.002}
        :curled -> {18.0, -0.14, 0.028}
        :side -> {9.6, 1.43, -0.006}
      end

    start = {0, height, -16}

    {neck, head} =
      walk(
        body.neck,
        start,
        fn t ->
          turn = if pose == :curled, do: -1.57 * t, else: -0.24 * t
          {turn, (height - 9.2) * (0.78 + 0.44 * t), roll * (1 - 0.26 * t)}
        end,
        -1
      )

    {chest, back} =
      walk(body.chest, start, fn t ->
        {bend * 40 * t, 5 * :math.sin(4.7 * t) - 4, roll}
      end)

    {loin, pelvis} = walk(body.loin, back, fn t -> {bend * (40 + 12 * t), -1, roll} end)
    {sacrum, root} = walk(body.sacrum, pelvis, fn t -> {bend * (52 + 10 * t), -1.3, roll} end)

    {tail, _} =
      walk(body.tail, root, fn t ->
        turn = if pose == :curled, do: 2.25 * t, else: 0.28 * t
        {bend * 62 + turn, if(pose == :side, do: -4, else: -12 - 6 * t), roll}
      end)

    head_yaw = if pose == :curled, do: -1.96, else: -0.17

    %{
      pose: pose,
      head: frame(head, head_yaw, roll * 0.74),
      neck: neck,
      chest: chest,
      loin: loin,
      sacrum: sacrum,
      tail: tail
    }
  end

  def lay(body, pose) do
    # Shoulder height, roll, turn of the back, turn of the neck, tail sweep.
    {height, roll, bend, turn, sweep} =
      case pose do
        :furrow -> {10.4, 0.035, 0.03, -0.12, 0.42}
        :braced -> {12, -0.10, -0.25, 0.62, -1.65}
        :banked -> {9.6, 0.32, 0.68, -1.08, 1.72}
        :stretch -> {18.5, 0.08, 0.04, -0.13, 3.75}
        :loop -> {17.8, -0.16, 0.52, -2.32, 3.8}
        :reclined -> {15.4, 0.47, -0.47, 1.12, -4.15}
      end

    digger = body.breed == :furrowhorn
    start = {0, height, if(digger, do: -21, else: -12)}
    drop = if digger, do: 0.7, else: 6.7
    chin = if digger, do: 5.3, else: 7.3

    {neck, head} =
      walk(
        body.neck,
        start,
        fn t ->
          {turn * t, (height - chin) * (1.6 - 1.2 * t), roll * (1 - t)}
        end,
        -1
      )

    {chest, back} =
      walk(body.chest, start, fn t ->
        {bend * t, -drop, roll}
      end)

    {loin, pelvis} = walk(body.loin, back, fn t -> {bend * (1 + 0.22 * t), -0.6, roll} end)
    {sacrum, root} = walk(body.sacrum, pelvis, fn t -> {bend * (1.22 + 0.23 * t), -0.5, roll} end)

    {tail, _} =
      walk(body.tail, root, fn t ->
        {bend * 1.45 + sweep * t, (1.1 - elem(root, 1)) * (1.85 - 1.7 * t), roll}
      end)

    %{
      pose: pose,
      head: frame(head, turn, 0),
      neck: neck,
      chest: chest,
      loin: loin,
      sacrum: sacrum,
      tail: tail
    }
  end

  @doc "Joints along one run of the spine, and the point where it ends."
  def run(spans, start, curve, direction \\ 1), do: walk(spans, start, curve, direction)

  defp walk(run, start, curve, direction \\ 1)

  # The browser bends on five long joints between a short atlas and base.
  defp walk(spans, start, curve, direction) when is_list(spans) do
    run = Enum.sum(spans)

    Enum.zip(Enum.scan([0 | spans], &+/2), spans)
    |> Enum.map_reduce(start, fn {distance, span}, point ->
      joint(point, (distance + span / 2) / run, curve, direction, run, span / run)
    end)
  end

  defp walk({count, run}, start, curve, direction) do
    Enum.map_reduce(1..count, start, fn i, point ->
      t = (i - 0.5) / count
      joint(point, t, curve, direction, run, 1 / count)
    end)
  end

  defp joint(point, t, curve, direction, run, fraction) do
    {yaw, rise, roll} = curve.(t)
    step = :math.sqrt(run * run - rise * rise)
    delta = mul({step * :math.sin(yaw), rise, step * :math.cos(yaw)}, direction * fraction)
    center = add(point, mul(delta, 0.5))

    {%{at: frame(center, yaw, roll), t: t, center: center, step: mul(delta, direction)},
     add(point, delta)}
  end
end
