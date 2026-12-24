defmodule Wyram.Biomes.Ocean do
  @moduledoc "Biomes of the sea and its floor."
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.Blocks

  defbiome OpenSea, id: "open_sea" do
    %{
      realm: :ocean,
      surface: Blocks.Dirt,
      soil: Blocks.Dirt,
      rock: Blocks.Stone,
      water: Blocks.Water
    }
  end
end
