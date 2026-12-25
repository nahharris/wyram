defmodule Example.Coilbacks do
  @moduledoc """
  A small lineage: long bodies in a coil, with a pair of short ribs on every joint.

  Three generations, each with a block, a distance and a salt of its own. See "Remains of your
  own" in `docs/world-generation.md`.
  """
  alias Example.Blocks
  alias Wyram.WorldGen.{Hall, Part, Structure}

  def underworld do
    hall = %Hall{open: 0.6, partly: 0.25, margin: {6, 24}, headroom: {6, 14}}
    for remains <- generations(1.0), do: %{remains | hall: hall}
  end

  # Only the youngest fit on an island.
  def skies, do: [List.last(generations(0.6))]

  # The same bones for every age. The older ones are larger, rarer and more worn.
  def generations(preference) do
    [
      %Structure{
        salt: 900,
        distance: 2400,
        wear: 0.9,
        scale: {1.4, 2.0},
        parts: piece(Blocks.DullAmber),
        alternatives: [skull(Blocks.DullAmber, {0, 8, 0})]
      },
      %Structure{
        salt: 901,
        distance: 1100,
        wear: 0.2,
        scale: {1.0, 1.4},
        parts: whole(Blocks.PaleAmber)
      },
      %Structure{salt: 902, distance: 450, scale: {0.25, 0.35}, parts: whole(Blocks.BrightAmber)}
    ]
    |> Enum.map(&%{&1 | preference: preference, follow_ground: true, max_slope: 0.3, offset: -1})
  end

  # Four arches of the back, half sunk in the ground.
  defp piece(block) do
    [
      %Part{block: block, from: {0, 34, -36}, to: {0, 34, 36}, radius: 6},
      %Part{
        block: block,
        from: {0, 34, -30},
        via: {44, 40, -30},
        to: {34, -6, -30},
        radius: {4.5, 3},
        mirror: true,
        repeat: 4,
        step: {0, 0, 20}
      }
    ]
  end

  defp whole(block), do: skull(block, {60, 7, 0}) ++ Enum.flat_map(0..27, &joint(block, &1))

  # One joint of the coil, and its two ribs. The body gets thinner toward the tail.
  defp joint(block, index) do
    {from, to} = {place(index), place(index + 1)}
    thick = 5 - index * 0.14
    {x, _, z} = from
    long = :math.sqrt(x * x + z * z)

    ribs =
      for side <- [1, -1] do
        out = 1 + side * 13 / long
        %Part{block: block, from: from, to: {x * out, -3, z * out}, radius: {thick * 0.5, 0.8}}
      end

    [%Part{block: block, from: from, to: to, radius: {thick, thick - 0.14}} | ribs]
  end

  # A spiral that ends near the middle.
  defp place(index) do
    angle = index * 0.33
    reach = 60 - index * 1.6
    {reach * :math.cos(angle), 9, reach * :math.sin(angle)}
  end

  # A long snout with an eye on either side.
  defp skull(block, {x, y, z}) do
    [
      %Part{block: block, from: {x, y, z}, to: {x, y - 2, z - 26}, radius: {9, 4}},
      %Part{from: {x + 8, y + 3, z - 6}, to: {x + 5, y + 3, z - 6}, radius: 2.5},
      %Part{from: {x - 8, y + 3, z - 6}, to: {x - 5, y + 3, z - 6}, radius: 2.5}
    ]
  end
end
