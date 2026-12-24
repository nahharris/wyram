defmodule Wyram.WorldGen do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :worldgen
  alias Wyram.Biomes

  defworldgen Wilderness do
    %{
      biomes: [
        # surface
        Biomes.Woodland,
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
