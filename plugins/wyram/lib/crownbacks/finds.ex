defmodule Wyram.Crownbacks.Finds do
  @moduledoc """
  What is left of the adults, always bones that still lie as they grew.

  The ground is at height zero. Each find has sunk about halfway into it.
  """
  import Wyram.Crownbacks.Geometry
  alias Wyram.Crownbacks.{Axial, Limbs, Plates, Pose, Skull}

  # How the head and neck lie: height at the shoulders, roll, turn and drop of the neck,
  # how many chest joints follow and how much they turn and drop.
  @heads %{
    sixpeak: {2.2, 0.16, 0.5, -0.9, 6, 0.18, 2.6},
    furrowhorn: {1.6, 0.42, -0.62, -0.5, 6, -0.3, 2.2},
    windcomb: {0.7, 0.12, 1.15, -1.0, 2, -0.12, 0.6}
  }

  def bones(body, :skull_and_neck) do
    {height, roll, turn, drop, joints, bend, sink} = @heads[body.breed]
    start = {0, height, 0}
    {neck, head} = Pose.run(body.neck, start, fn t -> {turn * t, drop, roll} end, -1)

    {chest, _} =
      Pose.run(body.chest, start, fn t ->
        {bend, sink * elem(body.chest, 1) / -16, roll * (1 - t)}
      end)

    # The ribs broke off close to the spine, some shorter than others.
    left = [4, 3, 5, 3, 4, 2, 3, 4]

    snapped =
      for i <- 0..joints, s <- [-1, 1], do: {{i, s}, Enum.at(left, rem(2 * i + max(s, 0), 8))}

    [
      Skull.bones(body, frame(head, turn * 1.1, roll)),
      Axial.portion(body, %{neck: neck, chest: chest}, 0..(joints - 1), Map.new(snapped))
    ]
  end

  # The grazer lies on its belly. Its high spines stand above a barrel of ribs whose lower
  # half is in the ground. One blade has stayed in place, and a plate leans on the far side.
  def bones(body, :ribcage) do
    {chest, _} = Pose.run(body.chest, {0, 12.6, -20}, fn t -> {0.1 * t, -4, 0.07} end)

    snapped = %{
      {1, -1} => 5,
      {3, -1} => 4,
      {4, -1} => 3,
      {5, -1} => 5,
      {9, -1} => 1,
      {11, -1} => 4,
      {2, 1} => 6,
      {8, 1} => 4,
      {12, 1} => 3
    }

    [
      Axial.portion(body, %{chest: chest}, 0..12, snapped),
      Limbs.blade(body, hd(chest).at, 1),
      Plates.shield(body, hd(body.loose), frame({-16.5, 3.2, -3}, 0.2, 1.05))
    ]
  end

  # The digger lies on its back. The ribs close over an open hollow like a basket.
  def bones(body, :upturned) do
    {chest, back} =
      Pose.run(body.chest, {0, -4.6, -16}, fn t -> {0.22 * t, 2.2, 2.98} end)

    {loin, _} = Pose.run(body.loin, back, fn _ -> {0.26, 0.2, 2.98} end)

    snapped = %{
      {0, 1} => 4,
      {2, -1} => 5,
      {3, -1} => 3,
      {5, 1} => 6,
      {6, 1} => 4,
      {7, 1} => 1,
      {9, -1} => 4,
      {10, 1} => 3
    }

    [
      Axial.portion(body, %{chest: chest, loin: loin}, 0..13, snapped),
      Plates.shield(body, hd(body.loose), frame({17, 2.4, 5}, 0.5, 2.8))
    ]
  end

  # The browser lies on its flank. One row of ribs arches over, the other is below the ground.
  def bones(body, :rolled) do
    {chest, _} = Pose.run(body.chest, {0, 2.4, -18}, fn t -> {-0.3 * t, -1.4, 1.2} end)

    snapped = %{
      {1, 1} => 6,
      {3, 1} => 4,
      {4, 1} => 5,
      {7, 1} => 3,
      {9, 1} => 1,
      {2, -1} => 5,
      {6, -1} => 4
    }

    [
      Axial.portion(body, %{chest: chest}, 0..11, snapped),
      Plates.shield(body, hd(body.loose), frame({-11, 1.4, 6}, 0.4, 0.5))
    ]
  end

  def bones(body, :foreleg), do: Limbs.foreleg(body)

  # The heavy tail still hangs from the hips. Its thin end is gone.
  def bones(body, :hindquarters) do
    {loin, back} = Pose.run(body.loin, {0, 4.4, -10}, fn _ -> {0, 0.2, 0.24} end)
    {sacrum, root} = Pose.run(body.sacrum, back, fn t -> {0.1 * t, -0.6, 0.24} end)

    {tail, _} =
      Pose.run(body.tail, root, fn t ->
        {0.1 + 1.25 * t, -elem(root, 1) * (1.7 - 1.3 * t), 0.2}
      end)

    [
      Axial.portion(body, %{loin: loin, sacrum: sacrum, tail: Enum.take(tail, 19)}),
      Limbs.hindquarters(body, Enum.at(sacrum, 1).at)
    ]
  end
end
