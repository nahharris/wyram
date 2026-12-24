defmodule Wyram.WorldGen do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :worldgen
  alias Wyram.Biomes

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
        Biomes.Depths,
        # skies
        Biomes.SkyMeadow
      ]
    }
  end
end
