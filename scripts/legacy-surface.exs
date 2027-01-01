defmodule Wyram.Test.LegacySurface do
  @moduledoc """
  Settings of the two earlier Surface rosters. Both keep their original terrain.
  The red desert still provides a test of mesas and bands. Blocks are named by their ids
  because an installed plugin has no modules for biomes that it no longer ships.
  """
  alias Wyram.Block.Ref
  alias Wyram.Engine.WorldGenerator
  alias Wyram.WorldGen.{Air, Biome, Feature, Field, Weather}

  # Salt of the remains, how much of them soil covers in the desert, and what sprouts there.
  # The youngest bones carry neither. The giant trees, with other salts, grew only in the
  # woodland.
  @desert_growth %{
    500 => {0.38, "cactus"},
    501 => {0.23, "cactus"},
    502 => {0.0, nil},
    510 => {0.38, "cactus"}
  }

  @burial %{500 => {0.72, 14}, 501 => {0.66, 7}, 502 => {0.60, 3}, 510 => {0.72, 14}}
  @distance %{500 => 3000, 501 => 1300, 510 => 2400}

  @doc "Restore just the old burial rates for a comparison on the same terrain."
  def earlier_burial(%Biome{realm: :surface} = biome) do
    sites =
      for site <- biome.structures do
        %{site | burial: Map.get(@burial, site.salt, site.burial)}
      end

    %{biome | structures: sites}
  end

  def earlier_burial(biome), do: biome

  @doc "The first Woodland build, before its six neighbors arrived."
  def woodland(config) do
    biomes = Enum.filter(config.biomes, &(&1.realm != :surface or &1.id == "wyram:woodland"))

    biomes =
      for b <- biomes do
        if b.realm == :surface do
          sites =
            for s <- b.structures, do: %{s | distance: Map.get(@distance, s.salt, s.distance)}

          earlier_burial(%{b | structures: sites})
        else
          b
        end
      end

    WorldGenerator.normalize(%{
      config
      | biomes: biomes,
        geology: [],
        rift_spread: 0,
        realms: %{config.realms | highest_land: 532}
    })
  end

  @doc "Rebuild an earlier registry without the new woods, local materials or their liquid states."
  def earlier_blocks(config, blocks, other_additions \\ []) do
    # Only strip the six neighbors' additions. Later families reuse old blocks,
    # including ice, cactus and the ochre in the original desert.
    neighbors = ~w(grasslands needlewoods wetlands riverlands sinklands boughlands)a

    local =
      for b <- config.biomes,
          b.grove,
          b.grove.profile in neighbors,
          ref <- b.grove.local,
          do: ref.local_id

    woods =
      ~w(umbrella_tree black_spruce amber_larch flag_pine knee_cypress well_fig ladder_fig drop_pear)

    added = other_additions ++ local ++ Enum.map(woods, &(&1 <> "_"))

    blocks
    |> Enum.sort_by(&elem(&1, 1))
    |> Enum.map(&elem(&1, 0))
    |> Enum.reject(&String.starts_with?(String.replace_prefix(&1, "wyram:", ""), added))
    |> Enum.with_index(1)
    |> Map.new()
  end

  @doc "The original mixed Surface with woodland and red desert."
  def restore(config) do
    [%Biome{id: "wyram:woodland"} = woodland | others] = woodland(config).biomes

    woodland = %{
      woodland
      | grove: nil,
        structures: Enum.map(woodland.structures, &former_trees/1)
    }

    biomes = [former_woodland(woodland), red_desert(woodland.structures) | others]

    WorldGenerator.normalize(%{
      config
      | biomes: biomes,
        geology: [],
        rift_spread: 0,
        realms: %{config.realms | highest_land: 532}
    })
  end

  # Preserve the original geometry, including cuts and run order, with its original materials.
  defp former_trees(%{salt: salt} = site) when salt in 510..512 do
    [parts | alternatives] =
      for choice <- Wyram.WorldGen.Structure.choices(site) do
        for part <- choice do
          case part.block do
            nil -> part
            %Ref{local_id: id} -> %{part | block: block(former_material(id))}
          end
        end
      end

    %{site | parts: parts, alternatives: alternatives}
  end

  defp former_trees(site), do: site

  defp former_material("weathered_" <> _), do: "dead_wood"
  defp former_material("forest_loam_grass"), do: "grass"

  defp former_material(id) do
    id
    |> String.replace(~r/^petrified_(archwood|wellheart|broadmast)_/, "petrified_")
    |> String.replace(~r/^(archwood|wellheart|broadmast|mantle_oak)_/, "")
    |> String.replace(~r/^log$/, "wood")
  end

  defp former_woodland(woodland) do
    %{
      woodland
      | surface: block("grass"),
        soil: block("dirt"),
        rock: block("stone"),
        structures: Enum.map(woodland.structures, &former_site/1),
        water: block("water"),
        features: [
          %Feature{
            kind: :tree,
            block: block("wood"),
            accent: block("leaves"),
            root: block("root"),
            branch: block("branch"),
            spacing: 19,
            density: 0.8,
            radius: 8,
            height: 22,
            support_depth: 8,
            salt: 101
          },
          %Feature{
            kind: :boulder,
            block: block("stone"),
            accent: block("stone"),
            spacing: 64,
            density: 0.25,
            radius: 5,
            height: 7,
            support_depth: 24,
            salt: 107
          }
        ]
    }
  end

  defp former_site(%{salt: salt} = site) when salt in [500, 501, 510],
    do: %{site | preference: 0.15, sprout: block("leaves")}

  defp former_site(%{salt: 502} = site), do: %{site | preference: 0.15}
  defp former_site(site), do: site

  defp red_desert(woodland_remains) do
    Biome.new!(%{
      id: "wyram:red_desert",
      realm: :surface,
      climate: %{temperature: 0.64, humidity: 0.26},
      surface: block("sand"),
      soil: block("red_rock"),
      rock: block("red_rock"),
      water: block("water"),
      mesas: %{field: %Field{scale: 112, octaves: 4, salt: 201}, height: 111},
      bands: bands(),
      features: [
        %Feature{
          kind: :cactus,
          block: block("cactus"),
          accent: block("cactus"),
          spacing: 16,
          density: 0.52,
          radius: 2,
          height: 8,
          salt: 209
        }
      ],
      structures: remains(woodland_remains),
      weather: %Weather{clouds: 0.1, rain: 0.025, storms: 0.6, fog: 0.03},
      air: %Air{haze: 1.5, color: {255, 224, 194}}
    })
  end

  defp bands do
    for {from, id} <- [
          {12, "ironstone"},
          {18, "red_rock"},
          {29, "ochre"},
          {33, "red_rock"},
          {41, "ironstone"},
          {44, "red_rock"},
          {57, "ochre"},
          {65, "ironstone"},
          {67, "red_rock"},
          {81, "ironstone"},
          {87, "red_rock"},
          {92, "ochre"},
          {94, "red_rock"},
          {102, "ironstone"},
          {105, "ochre"}
        ],
        do: %{from: from, block: block(id)}
  end

  # The desert was the home of the same bones and stone trunks that stray into the woodland.
  defp remains(strays) do
    found =
      for %{salt: salt} = site <- strays, is_map_key(@desert_growth, salt) do
        {soil, sprout} = Map.fetch!(@desert_growth, salt)
        %{site | preference: 1.0, soil_cover: soil, sprout: sprout && block(sprout)}
      end

    true = length(found) == map_size(@desert_growth)
    found
  end

  defp block(id), do: Ref.new!("wyram", id)
end
