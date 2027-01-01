defmodule Wyram.WorldGen do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :worldgen
  alias Wyram.Biomes
  alias Wyram.WorldGen.Islands
  alias Wyram.WorldGen.Carver

  defworldgen Wilderness do
    %{
      # Islands lie below, between and above the heights at which clouds drift.
      realms: %Wyram.WorldGen.Realms{highest_land: 532, skies: {548, 1000}},
      islands: %Islands{layers: [{548, 585}, {615, 735}, {765, 935}, {965, 1000}]},
      rift_spread: 96,
      borders: %Wyram.WorldGen.Field{scale: 28, octaves: 3, salt: 211},
      biomes: [
        # surface
        Biomes.Woodland,
        Biomes.Grasslands,
        Biomes.Needlewoods,
        Biomes.Wetlands,
        Biomes.Riverlands,
        Biomes.Sinklands,
        Biomes.Boughlands,
        Biomes.Tundra,
        Biomes.Icefields,
        Biomes.Rainforests,
        Biomes.Thornlands,
        Biomes.RedDesert,
        Biomes.SaltBasins,
        Biomes.Firelands,
        Biomes.HighRanges,
        Biomes.CloudForests,
        Biomes.ChaliceFields,
        Biomes.GlassReefs,
        Biomes.WinterGardens,
        Biomes.Coasts,
        # ocean
        Biomes.OpenSea,
        Biomes.KelpForest,
        # underworld
        Biomes.CrystalDark,
        # skies
        Biomes.HighMeadows
      ],
      # Small caves near the surface. Deeper down, rooms take their place.
      carvers: [%Carver{min_y: -96}]
    }
  end
end
