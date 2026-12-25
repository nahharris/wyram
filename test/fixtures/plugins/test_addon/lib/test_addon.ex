defmodule TestAddon do
  @moduledoc "Test-only content package loaded after a world already exists."
  use Wyram.Plugin
  catalog TestAddon.BlockCatalog
  catalog TestAddon.Biomes
  catalog TestAddon.WorldGen
end

defmodule TestAddon.BlockCatalog do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Capability.Material

  defblock Prism, id: "prism" do
    template TestTerrain.Blocks.Violet
    capability %Material{color: {33, 211, 177}}, override: true
  end
end

defmodule TestAddon.Biomes do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :biome

  defbiome Deep, id: "deep" do
    %{realm: :underworld, rock: TestAddon.Blocks.Prism}
  end
end

defmodule TestAddon.WorldGen do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :worldgen

  defworldgen Both, id: "both" do
    %{biomes: [TestTerrain.Biomes.Plain, TestAddon.Biomes.Deep]}
  end
end
