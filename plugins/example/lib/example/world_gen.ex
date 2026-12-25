defmodule Example.WorldGen do
  @moduledoc "Wyram's world with more variety below and above. The surface and the ocean stay as they are."
  use Wyram.Plugin.Catalog, kind: :worldgen
  alias Example.Biomes, as: Amber
  alias Wyram.Biomes

  defworldgen AmberWorld, id: "amber_world" do
    %{
      biomes: [
        Biomes.Woodland,
        Biomes.OpenSea,
        Biomes.CrystalDark,
        Amber.AmberCaves,
        Biomes.HighMeadows,
        Amber.AmberIslands
      ]
    }
  end
end
