defmodule Wyram.Biomes.Surface do
  @moduledoc """
  Biomes of the land. The woodland covers all of it in new worlds.

  Worlds made with other biomes keep them, as a saved world holds all of its settings.
  """
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.Blocks
  alias Wyram.WorldGen.Feature

  defbiome Woodland, id: "woodland" do
    %{
      realm: :surface,
      climate: %{temperature: 0.30, humidity: 0.66},
      surface: Blocks.Grass,
      soil: Blocks.ForestLoam,
      rock: Blocks.Granite,
      water: Blocks.Water,
      features: [
        %Feature{
          kind: :tree,
          block: Blocks.MantleOakLog,
          accent: Blocks.MantleOakLeaves,
          root: Blocks.MantleOakRoot,
          branch: Blocks.MantleOakBranch,
          spacing: 19,
          density: 0.8,
          radius: 8,
          height: 22,
          support_depth: 8,
          salt: 101
        },
        %Feature{
          kind: :boulder,
          block: Blocks.Granite,
          accent: Blocks.Granite,
          spacing: 64,
          density: 0.25,
          radius: 5,
          height: 7,
          support_depth: 24,
          salt: 107
        }
      ],
      structures: {Wyram.Remains, :woodland}
    }
  end
end
