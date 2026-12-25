defmodule Wyram.Crownbacks do
  @moduledoc "One generation shares a distance and a salt across all its homes and strays."
  alias Wyram.Block.Submerged
  alias Wyram.Blocks

  alias Wyram.Crownbacks.{
    Axial,
    Breaks,
    Finds,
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

  def desert, do: surface(1.0, Blocks.Cactus, 0.38, 0.23)
  # The woodland now carries the entire surface population. Keep the spacing
  # of the three generations when a square has fewer suitable places.
  def woodland, do: surface(0.30, Blocks.MantleOakLeaves, 0.56, 0.37)

  defp surface(preference, sprout, old, middle) do
    [pieces, portions, young] = remains(preference)

    [
      %{pieces | soil_cover: old, sprout: sprout},
      %{portions | soil_cover: middle, sprout: sprout},
      young
    ]
  end

  # A square gets up to 32 tries. Even a half percent leaves occasional deep finds.
  @hall %Hall{open: 0.12, partly: 0.23, margin: {8, 40}, headroom: {8, 24}}
  def underworld, do: for(site <- remains(0.005), do: %{site | burial: nil, hall: @hall})

  def ocean do
    for site <- remains(0.04) do
      if site.salt == 502 do
        # Leave enough water over the center for the tallest young skeleton.
        [first | rest] = for parts <- Structure.choices(site), do: Enum.map(parts, &submerge/1)
        %{site | parts: first, alternatives: rest, water_depth: {24, 48}}
      else
        %{site | water_depth: {1, 48}}
      end
    end
  end

  defp submerge(%{block: block} = part) when block in [nil, Blocks.BrightBone], do: part

  defp submerge(part),
    do: %{part | block: %Submerged{block: part.block, liquid: Blocks.Water}}

  # Only the youngest are small enough to lie on an island.
  def skies, do: for(site <- remains(0.15), site.salt == 502, do: %{site | burial: nil})

  defp remains(preference) do
    # A slot is equally likely at any winning site. Keep four pieces, three
    # broken portions and four young forms per breed, with the grazer first.
    breeds = [
      {Sixpeak.body(), [skull: 710, arches: 700, thigh: 1486, shield: 875],
       [:skull_and_neck, :ribcage, :foreleg], [kneeling: 60, side: 52, curled: 40]},
      {Furrowhorn.body(), [arm: 960, claws: 1590, skull: 950, shield: 1180],
       [:skull_and_neck, :upturned, :hindquarters], [furrow: 55, braced: 52, banked: 40]},
      {Windcomb.body(), [neck: 620, joint: 1710, skull: 915, shield: 980],
       [:skull_and_neck, :rolled, :foreleg], [stretch: 53, loop: 50, reclined: 40]}
    ]

    pieces =
      for {body, finds, _, _} <- breeds,
          {piece, length} <- finds,
          do: skeleton(body, piece, Blocks.WeatheredBone, length)

    old =
      for {body, _, portions, _} <- breeds,
          portion <- portions,
          do: skeleton(body, portion, Blocks.Bone, 200)

    young =
      for {body, _, _, poses} <- breeds,
          {pose, length} <- poses ++ [picked_over: 52],
          do: skeleton(body, pose, Blocks.BrightBone, length)

    [
      population(500, 3000, {0.4, 2.0}, pieces, preference, 1.0, 0.65, {0.72, 14}),
      population(501, 1300, {0.75, 1.5}, old, preference, 0.32, 0.25, {0.66, 7}),
      population(502, 500, {0.75, 1.0}, young, preference, 0.0, 0.35, {0.60, 3})
    ]
  end

  defp population(salt, distance, scale, [first | rest], preference, wear, slope, burial) do
    %Structure{
      salt: salt,
      distance: distance,
      preference: preference,
      scale: scale,
      max_slope: slope,
      follow_ground: true,
      offset: -1,
      wear: wear,
      burial: burial,
      parts: first,
      alternatives: rest
    }
  end

  def skeleton(body, position, block, length) do
    # The young ones are so small that their detail depends on the size of a block.
    body = if length <= 60, do: Map.put(body, :grain, length / 100), else: body
    Geometry.parts(bones(body, position), block, length, body.breed)
  end

  # Center each surviving piece on the ground, with a little of its roll intact.
  defp bones(body, :arm), do: [Limbs.arm(body), Breaks.arm()]
  defp bones(body, :claws), do: [Limbs.claws(body), Breaks.claws()]
  defp bones(body, :neck), do: [Axial.neck(body, :run), Breaks.neck(:run)]
  defp bones(body, :joint), do: [Axial.neck(body, :single), Breaks.neck(:single)]

  defp bones(body, :skull) do
    at =
      if body.breed == :sixpeak,
        do: Geometry.frame({0, 1.8, 10.5}, 0, -0.17),
        else: Geometry.frame({0, 1, 9}, 0, -0.18)

    [Skull.bones(body, at), Breaks.skull(body, at)]
  end

  defp bones(body, :arches), do: Axial.arches(body)
  defp bones(body, :thigh), do: [Limbs.thigh(body), Breaks.thigh()]

  defp bones(body, :shield), do: Plates.standing(body)

  # Adults come apart. What still holds together lies around the anchor.
  @portions [:skull_and_neck, :ribcage, :upturned, :rolled, :foreleg, :hindquarters]
  defp bones(body, find) when find in @portions, do: Geometry.centered(Finds.bones(body, find))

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
