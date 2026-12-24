defmodule Wyram.Biomes.Surface do
  @moduledoc "Biomes of the land."
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Air, Feature, Field, Weather}

  defbiome RedDesert, id: "red_desert" do
    %{
      realm: :surface,
      climate: %{temperature: 0.64, humidity: 0.26},
      surface: Blocks.Sand,
      soil: Blocks.RedRock,
      rock: Blocks.RedRock,
      water: Blocks.Water,
      mesas: %{field: %Field{scale: 112, octaves: 4, salt: 201}, height: 111},
      bands: [
        %{from: 12, block: Blocks.Ironstone},
        %{from: 18, block: Blocks.RedRock},
        %{from: 29, block: Blocks.Ochre},
        %{from: 33, block: Blocks.RedRock},
        %{from: 41, block: Blocks.Ironstone},
        %{from: 44, block: Blocks.RedRock},
        %{from: 57, block: Blocks.Ochre},
        %{from: 65, block: Blocks.Ironstone},
        %{from: 67, block: Blocks.RedRock},
        %{from: 81, block: Blocks.Ironstone},
        %{from: 87, block: Blocks.RedRock},
        %{from: 92, block: Blocks.Ochre},
        %{from: 94, block: Blocks.RedRock},
        %{from: 102, block: Blocks.Ironstone},
        %{from: 105, block: Blocks.Ochre}
      ],
      features: [
        %Feature{
          kind: :cactus,
          block: Blocks.Cactus,
          accent: Blocks.Cactus,
          spacing: 16,
          density: 0.52,
          radius: 2,
          height: 8,
          salt: 209
        }
      ],
      structures: {Wyram.Crownbacks, :desert},
      weather: %Weather{clouds: 0.1, rain: 0.025, storms: 0.6, fog: 0.03},
      air: %Air{haze: 1.5, color: {255, 224, 194}}
    }
  end

  defbiome Woodland, id: "woodland" do
    %{
      realm: :surface,
      climate: %{temperature: 0.30, humidity: 0.66},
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
