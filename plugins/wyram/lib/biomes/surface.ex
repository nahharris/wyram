defmodule Wyram.Biomes.Surface do
  @moduledoc "Biomes of the land."
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.Blocks
  alias Wyram.WorldGen.Feature

  defbiome Woodland, id: "woodland" do
    %{
      realm: :surface,
      surface: Blocks.Grass,
      soil: Blocks.Dirt,
      rock: Blocks.Stone,
      water: Blocks.Water,
      features: [
        %Feature{
          kind: :tree,
          block: Blocks.Wood,
          accent: Blocks.Leaves,
          spacing: 32,
          density: 0.4,
          radius: 4,
          height: 14,
          support_depth: 16,
          salt: 101
        },
        %Feature{
          kind: :tree,
          block: Blocks.Wood,
          accent: Blocks.Leaves,
          spacing: 128,
          density: 0.18,
          radius: 12,
          height: 48,
          support_depth: 24,
          salt: 103
        },
        %Feature{
          kind: :boulder,
          block: Blocks.Stone,
          accent: Blocks.Stone,
          spacing: 64,
          density: 0.25,
          radius: 5,
          height: 7,
          support_depth: 24,
          salt: 107
        }
      ],
      structures: {Wyram.Crownbacks, :woodland}
    }
  end
end
