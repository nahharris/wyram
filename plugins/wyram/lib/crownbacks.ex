defmodule Wyram.Crownbacks do
  @moduledoc "One generation shares a distance and a salt across all its homes and strays."
  alias Wyram.Blocks

  alias Wyram.Crownbacks.{
    Axial,
    Furrowhorn,
    Geometry,
    Limbs,
    Plates,
    Pose,
    Sixpeak,
    Skull,
    Windcomb
  }

  alias Wyram.WorldGen.{Hall, Structure}

  def desert, do: remains(1.0)
  def woodland, do: remains(0.15)

  # Most of them lie below the ground. A cave has opened around many, some reach into one
  # with their head or their tail, and a few have never been seen.
  @hall %Hall{open: 0.55, partly: 0.3, margin: {8, 40}, headroom: {8, 24}}
  def underworld, do: for(site <- remains(1.0), do: %{site | hall: @hall})

  # A few sank to the floor of the sea: about a quarter as many as lie below the ground.
  def ocean, do: remains(0.03)

  # Only the youngest are small enough to lie on an island.
  def skies, do: Enum.filter(remains(0.5), &(&1.salt == 502))

  defp remains(preference) do
    # A slot is equally likely at any winning site. Keep four pieces, three
    # whole poses and four young forms per breed, with the grazer first.
    breeds = [
      {Sixpeak.body(), [skull: 710, arches: 700, thigh: 1486, shield: 875],
       [kneeling: 60, side: 52, curled: 40]},
      {Furrowhorn.body(), [arm: 960, claws: 1590, skull: 950, shield: 1180],
       [furrow: 55, braced: 52, banked: 40]},
      {Windcomb.body(), [neck: 620, joint: 1710, skull: 915, shield: 980],
       [stretch: 53, loop: 50, reclined: 40]}
    ]

    pieces =
      for {body, finds, _} <- breeds,
          {piece, length} <- finds,
          do: skeleton(body, piece, Blocks.WeatheredBone, length)

    old =
      for {body, _, poses} <- breeds,
          {pose, _} <- poses,
          do: skeleton(body, pose, Blocks.Bone, 200)

    young =
      for {body, _, poses} <- breeds,
          {pose, length} <- poses ++ [picked_over: 52],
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
    Geometry.parts(bones(body, position), block, length, body.breed)
  end

  # Center each surviving piece on the ground, with a little of its roll intact.
  defp bones(body, :arm), do: Limbs.arm(body)
  defp bones(body, :claws), do: Limbs.claws(body)
  defp bones(body, :neck), do: Axial.neck(body, :run)
  defp bones(body, :joint), do: Axial.neck(body, :single)

  defp bones(%{breed: breed} = body, :skull) when breed != :sixpeak,
    do: Skull.bones(body, Geometry.frame({0, 1, 9}, 0, -0.18))

  defp bones(body, :skull), do: Skull.bones(body, Geometry.frame({0, 1.8, 10.5}, 0, -0.17))
  defp bones(body, :arches), do: Axial.arches(body)
  defp bones(body, :thigh), do: Limbs.thigh(body)

  defp bones(body, :shield),
    do: Plates.shield(body, hd(body.loose), Geometry.frame({0, -1.3, 0}, 0, 0.14))

  # Someone has taken the plates and the hindquarters. The fresh edges
  # have the same finish as the rest of the animal.
  defp bones(body, :picked_over) do
    pose =
      Pose.lay(body, %{sixpeak: :kneeling, furrowhorn: :furrow, windcomb: :stretch}[body.breed])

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
