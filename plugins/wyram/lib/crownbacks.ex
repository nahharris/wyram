defmodule Wyram.Crownbacks do
  @moduledoc "One generation shares a distance and a salt across all its homes and strays."
  alias Wyram.Blocks
  alias Wyram.Crownbacks.{Axial, Geometry, Limbs, Plates, Pose, Sixpeak, Skull}
  alias Wyram.WorldGen.Structure

  def desert, do: remains(1.0)
  def woodland, do: remains(0.15)

  defp remains(preference) do
    body = Sixpeak.body()
    poses = [:kneeling, :side, :curled]

    # Length is the size of the animal each piece came from, before scaling.
    pieces =
      for {piece, length} <- [skull: 710, arches: 700, thigh: 1486, shield: 875],
          do: skeleton(body, piece, Blocks.WeatheredBone, length)

    old = for pose <- poses, do: skeleton(body, pose, Blocks.Bone, 200)

    young =
      for {pose, length} <- [kneeling: 60, side: 52, curled: 40, picked_over: 52],
          do: skeleton(body, pose, Blocks.BrightBone, length)

    [
      population(500, 3000, {0.4, 2.0}, pieces, preference, 1.0),
      population(501, 1300, {0.75, 1.5}, old, preference, 0.0),
      population(502, 500, {0.75, 1.0}, young, preference, 0.0, 0.35)
    ]
  end

  defp population(salt, distance, scale, [first | rest], preference, wear, slope \\ 0.25) do
    %Structure{
      salt: salt,
      distance: distance,
      preference: preference,
      scale: scale,
      max_slope: slope,
      follow_ground: true,
      offset: -1,
      wear: wear,
      parts: first,
      alternatives: rest
    }
  end

  def skeleton(body, position, block, length) do
    Geometry.parts(bones(body, position), block, length)
  end

  # Center each surviving piece on the ground, with a little of its roll intact.
  defp bones(body, :skull), do: Skull.bones(body, Geometry.frame({0, 1.8, 10.5}, 0, -0.17))
  defp bones(body, :arches), do: Axial.arches(body)
  defp bones(body, :thigh), do: Limbs.thigh(body)

  defp bones(body, :shield),
    do: Plates.shield(hd(body.loose), Geometry.frame({0, -1.3, 0}, 0, 0.14))

  # Someone has taken the plates and the hindquarters. The fresh edges
  # have the same finish as the rest of the animal.
  defp bones(body, :picked_over) do
    pose = Pose.lay(body, :kneeling)

    [
      Skull.bones(body, pose.head),
      Axial.forequarters(body, pose),
      Limbs.bones(body, pose, :front)
    ]
  end

  defp bones(body, position) do
    pose = Pose.lay(body, position)

    [
      Skull.bones(body, pose.head),
      Axial.bones(body, pose),
      Limbs.bones(body, pose),
      Plates.fallen(body, pose)
    ]
  end
end
