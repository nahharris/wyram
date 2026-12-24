defmodule Wyram.Biomes do
  @moduledoc "One plain biome for each realm, over the public generation pipeline; specialized biomes follow later."
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.WorldGen.{Air, Feature, Part, Structure, Weather}
  alias Wyram.Blocks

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
      # One horned beast to validate colossal structures. It does not settle the first
      # lineage, its materials or where its remains belong.
      structures: [
        %Structure{
          spacing: 1024,
          density: 0.6,
          scale: {0.9, 1.2},
          salt: 3025,
          parts: [
            # spine, neck and tail
            %Part{
              block: Blocks.Bone,
              from: {0, 30, -50},
              via: {0, 52, 0},
              to: {0, 22, 60},
              radius: 5
            },
            %Part{
              block: Blocks.Bone,
              from: {0, 30, -50},
              via: {0, 34, -85},
              to: {0, 22, -106},
              radius: 5
            },
            %Part{
              block: Blocks.Bone,
              from: {0, 22, 60},
              via: {0, 10, 110},
              to: {40, -2, 150},
              radius: {5, 1}
            },
            %Part{
              block: Blocks.Bone,
              from: {0, 33, -30},
              to: {0, 50, -26},
              radius: {2.5, 1},
              repeat: 7,
              step: {0, 0, 10}
            },
            # ribs
            %Part{
              block: Blocks.Bone,
              from: {2, 35, -38},
              via: {48, 44, -38},
              to: {26, -10, -38},
              radius: {3.5, 2},
              mirror: true,
              repeat: 7,
              step: {0, 0, 11}
            },
            # folded front legs
            %Part{
              block: Blocks.Bone,
              from: {8, 36, -48},
              to: {30, 16, -58},
              radius: {4, 6},
              mirror: true
            },
            %Part{
              block: Blocks.Bone,
              from: {30, 16, -58},
              to: {44, 5, -30},
              radius: {5, 4},
              mirror: true
            },
            %Part{
              block: Blocks.Bone,
              from: {44, 5, -30},
              to: {46, 1, -74},
              radius: {4, 3.5},
              mirror: true
            },
            %Part{
              block: Blocks.Horn,
              from: {51, 1, -74},
              to: {53, -2, -90},
              radius: {2.5, 0.6},
              mirror: true,
              repeat: 3,
              step: {-5, 0, 0}
            },
            # pelvis and folded hind legs
            %Part{
              block: Blocks.Bone,
              from: {0, 22, 60},
              to: {22, 20, 66},
              radius: {7, 6},
              mirror: true
            },
            %Part{
              block: Blocks.Bone,
              from: {22, 20, 66},
              to: {46, 14, 32},
              radius: {6, 5},
              mirror: true
            },
            %Part{
              block: Blocks.Bone,
              from: {46, 14, 32},
              to: {42, 2, 72},
              radius: {4.5, 3.5},
              mirror: true
            },
            %Part{
              block: Blocks.Bone,
              from: {42, 2, 72},
              to: {46, 0, 50},
              radius: {4, 2.5},
              mirror: true
            },
            # skull, hollowed through the mouth, eyes and nostrils
            %Part{block: Blocks.Bone, from: {0, 22, -108}, to: {0, 19, -124}, radius: {15, 12}},
            %Part{block: Blocks.Bone, from: {0, 20, -124}, to: {0, 18, -156}, radius: {11, 6}},
            %Part{from: {0, 19, -108}, to: {0, 17, -122}, radius: {11, 8}},
            %Part{from: {0, 9, -112}, to: {0, 10, -162}, radius: {8, 4}},
            %Part{from: {7, 23, -122}, to: {21, 23, -124}, radius: {4.5, 6.5}, mirror: true},
            %Part{from: {3, 20, -156}, to: {7, 24, -164}, radius: 2.5, mirror: true},
            # jaw and teeth
            %Part{
              block: Blocks.Bone,
              from: {12, 10, -106},
              via: {15, 0, -130},
              to: {2, 1, -158},
              radius: {4, 3},
              mirror: true
            },
            %Part{
              block: Blocks.Horn,
              from: {9, 14, -128},
              to: {9, 5, -129},
              radius: {2, 0.5},
              mirror: true,
              repeat: 5,
              step: {-1, -0.6, -6}
            },
            # crown of horns
            %Part{
              block: Blocks.Horn,
              from: {11, 31, -112},
              via: {44, 46, -96},
              to: {46, 66, -138},
              radius: {5, 0.8},
              mirror: true
            },
            %Part{
              block: Blocks.Horn,
              from: {6, 34, -110},
              via: {14, 52, -96},
              to: {12, 66, -112},
              radius: {3.5, 0.8},
              mirror: true
            }
          ]
        }
      ]
    }
  end

  defbiome OpenSea, id: "open_sea" do
    %{
      realm: :ocean,
      surface: Blocks.Dirt,
      soil: Blocks.Dirt,
      rock: Blocks.Stone,
      water: Blocks.Water
    }
  end

  defbiome Depths, id: "depths" do
    %{
      realm: :underworld,
      rock: Blocks.Stone,
      weather: %Weather{clouds: 0, rain: 0, fog: 0},
      air: %Air{haze: 3, color: {190, 180, 185}}
    }
  end

  defbiome SkyMeadow, id: "sky_meadow" do
    %{
      realm: :skies,
      surface: Blocks.Grass,
      soil: Blocks.Dirt,
      rock: Blocks.Stone,
      features: [
        %Feature{
          kind: :boulder,
          block: Blocks.Stone,
          accent: Blocks.Stone,
          spacing: 64,
          density: 0.2,
          radius: 4,
          height: 6,
          support_depth: 16,
          salt: 109
        }
      ],
      weather: %Weather{clouds: 0.2, rain: 0.05, fog: 0.1}
    }
  end
end
