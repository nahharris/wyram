defmodule Wyram.Engine.WorldGenerator.Earlier do
  @moduledoc """
  Reads settings that a world saved before they had their present form.

  A world keeps the settings that it was made with, so each form that `density-4` ever
  had must stay readable. At first, features, structures and rooms were tuples.
  """

  @doc "The same settings with a name for each value."
  @spec named(map()) :: map()
  def named(settings), do: Map.update!(settings, :biomes, &Enum.map(&1, fn b -> biome(b) end))

  defp biome(biome),
    do: %{
      biome
      | features: Enum.map(biome.features, &feature/1),
        structures: Enum.map(biome.structures, &structure/1),
        rooms: rooms(biome.rooms)
    }

  # Trees had neither roots nor branches in the very first form.
  defp feature({kind, block, accent, spacing, density, {radius, height, salt, depth, hangs}}),
    do:
      feature({kind, block, accent, spacing, density, {radius, height, salt, depth, hangs, 0, 0}})

  defp feature({kind, block, accent, spacing, density, size}) do
    {radius, height, salt, support_depth, hangs, root, branch} = size

    %{
      kind: kind,
      block: block,
      accent: accent,
      root: root,
      branch: branch,
      spacing: spacing,
      density: density,
      radius: radius,
      height: height,
      salt: salt,
      support_depth: support_depth,
      hangs: hangs
    }
  end

  defp feature(%{} = feature), do: feature

  defp structure({spacing, density, {search, follow_ground, hall}, salt, offset, size, choices}) do
    {smallest, largest, max_slope, wear} = size

    structure(%{
      spacing: spacing,
      density: density,
      search: search,
      follow_ground: follow_ground,
      hall: hall(hall),
      salt: salt,
      offset: offset,
      scale: {smallest, largest},
      max_slope: max_slope,
      wear: wear,
      choices: choices
    })
  end

  defp structure(%{} = structure) do
    structure
    |> Map.put_new(:burial, nil)
    |> Map.put_new(:water_depth, nil)
    |> Map.put_new(:overgrowth, {0.0, 0})
  end

  defp hall(nil), do: nil

  defp hall({open, partly, margin, headroom}),
    do: %{open: open, partly: partly, margin: margin, headroom: headroom}

  defp rooms({{density, passages, ramps, entrances}, radius, height, sealed}),
    do: %{
      density: density,
      passages: passages,
      ramps: ramps,
      entrances: entrances,
      radius: radius,
      height: height,
      sealed: sealed(sealed)
    }

  defp rooms(rooms), do: rooms

  defp sealed(nil), do: nil

  defp sealed({distance, trail, reach, salt, features}),
    do: %{
      distance: distance,
      trail: trail,
      reach: reach,
      salt: salt,
      features: Enum.map(features, &feature/1)
    }
end
