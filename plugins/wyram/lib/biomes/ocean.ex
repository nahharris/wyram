defmodule Wyram.Biomes.Ocean do
  @moduledoc "Biomes of the sea and its floor."
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.Block.Submerged
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Air, Feature, Weather}

  defbiome OpenSea, id: "open_sea" do
    %{
      realm: :ocean,
      # Far from the climate of the kelp forest: deep and away from the coasts. So the sea is
      # wide instead of a patchwork of both.
      climate: %{elevation: 0.14, continentalness: 0.12, temperature: 0.44},
      surface: Blocks.Silt,
      soil: Blocks.Silt,
      rock: Blocks.Stone,
      water: Blocks.Water,
      # Little lives here. Far apart, a pale coral is the only light in the deep.
      features: [
        %Feature{
          kind: :boulder,
          block: Blocks.Stone,
          accent: Blocks.Stone,
          spacing: 56,
          density: 0.3,
          radius: 4,
          height: 4,
          support_depth: 6,
          salt: 711
        },
        %Feature{
          kind: :kelp,
          block: %Submerged{block: Blocks.MoonCoral, liquid: Blocks.Water},
          accent: %Submerged{block: Blocks.MoonCoral, liquid: Blocks.Water},
          spacing: 16,
          density: 0.06,
          radius: 3,
          height: 4,
          salt: 712
        },
        %Feature{
          kind: :kelp,
          block: %Submerged{block: Blocks.SeaGrass, liquid: Blocks.Water},
          accent: %Submerged{block: Blocks.SeaGrass, liquid: Blocks.Water},
          spacing: 16,
          density: 0.3,
          radius: 2,
          height: 3,
          salt: 713
        }
      ],
      structures: {Wyram.Remains, :ocean},
      # Mostly gray and still. Rain is rare, and then it often thunders.
      weather: %Weather{clouds: 0.5, rain: 0.12, storms: 0.5, fog: 0.32},
      air: %Air{haze: 1.5, color: {190, 211, 214}}
    }
  end

  defbiome KelpForest, id: "kelp_forest" do
    %{
      realm: :ocean,
      climate: %{elevation: 0.48, continentalness: 0.66, temperature: 0.56},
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
          spacing: 7,
          density: 0.58,
          radius: 3,
          height: 52,
          salt: 701
        },
        %Feature{
          kind: :kelp,
          block: %Submerged{block: Blocks.FireCoral, liquid: Blocks.Water},
          accent: %Submerged{block: Blocks.FireCoral, liquid: Blocks.Water},
          spacing: 7,
          density: 0.21,
          radius: 3,
          height: 5,
          salt: 702
        },
        %Feature{
          kind: :kelp,
          block: %Submerged{block: Blocks.MoonCoral, liquid: Blocks.Water},
          accent: %Submerged{block: Blocks.MoonCoral, liquid: Blocks.Water},
          spacing: 7,
          density: 0.24,
          radius: 3,
          height: 4,
          salt: 703
        },
        %Feature{
          kind: :kelp,
          block: %Submerged{block: Blocks.SeaGrass, liquid: Blocks.Water},
          accent: %Submerged{block: Blocks.SeaGrass, liquid: Blocks.Water},
          spacing: 7,
          density: 0.85,
          radius: 2,
          height: 3,
          salt: 704
        }
      ],
      structures: {Wyram.Remains, :ocean},
      weather: %Weather{clouds: 0.26, rain: 0.16, storms: 0.18, fog: 0.24},
      air: %Air{haze: 1.8, color: {194, 248, 240}}
    }
  end
end
