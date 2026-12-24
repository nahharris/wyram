defmodule Wyram.WorldGen do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :worldgen
  alias Wyram.Biomes
  alias Wyram.WorldGen.Carver

  defworldgen Wilderness do
    %{
      borders: %Wyram.WorldGen.Field{scale: 28, octaves: 3, salt: 211},
      biomes: [
        # surface
        Biomes.Woodland,
        Biomes.RedDesert,
        # ocean
        Biomes.OpenSea,
        # underworld
        Biomes.CrystalDark,
        # skies
        Biomes.SkyMeadow
      ],
      # Small caves near the surface. Deeper down, rooms take their place.
      carvers: [%Carver{min_y: -96}]
    }
  end
end
