defmodule Wyram.WorldGen do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :worldgen
  alias Wyram.Biomes

  defworldgen Wilderness do
    %{biomes: [Biomes.Woodland, Biomes.OpenSea, Biomes.Depths, Biomes.SkyMeadow]}
  end
end
