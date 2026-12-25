defmodule Wyram.Biomes.Ocean do
  @moduledoc "Biomes of the sea and its floor."
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.Block.Submerged
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Air, Feature, Weather}

  defbiome OpenSea, id: "open_sea" do
    %{
      realm: :ocean,
      climate: %{elevation: 0.14, temperature: 0.44},
      surface: Blocks.Dirt,
      soil: Blocks.Dirt,
      rock: Blocks.Stone,
      water: Blocks.Water,
      structures: {Wyram.Remains, :ocean}
    }
  end

  defbiome KelpForest, id: "kelp_forest" do
    %{
      realm: :ocean,
      climate: %{elevation: 0.36, temperature: 0.56},
      elevation_offset: 32,
      surface: Blocks.ShellSand,
      soil: Blocks.ShellSand,
      rock: Blocks.Stone,
      water: Blocks.Water,
      features: [
        %Feature{
          kind: :kelp,
          block: %Submerged{block: Blocks.Kelp, liquid: Blocks.Water},
          accent: %Submerged{block: Blocks.KelpBlade, liquid: Blocks.Water},
          spacing: 5,
          density: 0.52,
          radius: 1,
          height: 52,
          salt: 701
        },
        %Feature{
          kind: :cluster,
          block: %Submerged{block: Blocks.FireCoral, liquid: Blocks.Water},
          accent: %Submerged{block: Blocks.FireCoral, liquid: Blocks.Water},
          spacing: 16,
          density: 0.52,
          radius: 2,
          height: 4,
          support_depth: 2,
          salt: 702
        },
        %Feature{
          kind: :boulder,
          block: %Submerged{block: Blocks.MoonCoral, liquid: Blocks.Water},
          accent: %Submerged{block: Blocks.MoonCoral, liquid: Blocks.Water},
          spacing: 17,
          density: 0.48,
          radius: 1,
          height: 2,
          support_depth: 2,
          salt: 703
        }
      ],
      structures: {Wyram.Remains, :ocean},
      weather: %Weather{clouds: 0.26, rain: 0.16, storms: 0.18, fog: 0.24},
      air: %Air{haze: 1.8, color: {194, 248, 240}}
    }
  end
end
