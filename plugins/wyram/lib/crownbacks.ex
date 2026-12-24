defmodule Wyram.Crownbacks do
  @moduledoc "One generation shares a distance and a salt across all its homes and strays."
  alias Wyram.Crownbacks.{Axial, Geometry, Limbs, Plates, Pose, Sixpeak, Skull}
  alias Wyram.WorldGen.Structure

  def desert, do: remains(1.0)
  def woodland, do: remains(0.15)

  defp remains(preference) do
    [first | rest] =
      for pose <- [:kneeling, :side, :curled] do
        skeleton(Sixpeak.body(), pose, Wyram.Blocks.Bone, 200)
      end

    [
      %Structure{
        salt: 501,
        distance: 1300,
        preference: preference,
        scale: {0.75, 1.5},
        max_slope: 0.25,
        follow_ground: true,
        offset: -1,
        parts: first,
        alternatives: rest
      }
    ]
  end

  def skeleton(body, position, block, length) do
    pose = Pose.lay(body, position)

    [
      Skull.bones(body, pose.head),
      Axial.bones(body, pose),
      Limbs.bones(body, pose),
      Plates.fallen(body, pose)
    ]
    |> Geometry.parts(block, length)
  end
end
