defmodule Wyram.Crownbacks.Pose do
  @moduledoc "Lay out the spine by walking joint to joint, preserving the length of each run."
  import Wyram.Crownbacks.Geometry

  def lay(body, pose) do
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

  defp walk({count, run}, start, curve, direction \\ 1) do
    Enum.map_reduce(1..count, start, fn i, point ->
      t = (i - 0.5) / count
      {yaw, rise, roll} = curve.(t)
      step = :math.sqrt(run * run - rise * rise)
      delta = mul({step * :math.sin(yaw), rise, step * :math.cos(yaw)}, direction / count)
      center = add(point, mul(delta, 0.5))

      {%{at: frame(center, yaw, roll), t: t, center: center, step: mul(delta, direction)},
       add(point, delta)}
    end)
  end
end
