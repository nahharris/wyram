defmodule Wyram.Biomes.Surface do
  @moduledoc """
  Woodland covers the land in new worlds. The stand and the enchanted stretches of
  wood have independent scales. All seven trees share a single planting grid.
  """
  use Wyram.Plugin.Catalog, kind: :biome
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Feature, Field, Grove}

  defbiome Woodland, id: "woodland" do
    %{
      realm: :surface,
      climate: %{temperature: 0.30, humidity: 0.66},
      surface: Blocks.ForestLoamGrass,
      soil: Blocks.ForestLoam,
      rock: Blocks.Granite,
      water: Blocks.Water,
      grove: %Grove{
        stands: %Field{scale: 380, octaves: 3, salt: 717},
        magic: %Field{scale: 640, octaves: 3, salt: 719},
        fringe: [
          Blocks.MantleOakFringe,
          Blocks.WhiteBirchFringe,
          Blocks.CopperHazelFringe,
          Blocks.FlagAlderFringe,
          Blocks.RedWillowFringe,
          Blocks.WingMapleFringe,
          Blocks.SeamElmFringe
        ],
        floor: [
          Blocks.Bluebell,
          Blocks.Bracken,
          Blocks.Reed,
          Blocks.PottersStar,
          Blocks.RainComb,
          Blocks.Hookberry,
          Blocks.WoodlandGrass,
          Blocks.LeafLitter,
          Blocks.CushionMoss,
          Blocks.CutTurf,
          Blocks.Puffcap
        ],
        beds: [
          Blocks.SandyLoam,
          Blocks.Sandstone,
          Blocks.GraniteGravel,
          Blocks.RedClay,
          Blocks.Slate,
          Blocks.Limestone,
          Blocks.Cobbles,
          Blocks.SandyLoamGrass,
          Blocks.WetMud,
          Blocks.RedClayGrass,
          Blocks.GraniteGravelGrass
        ],
        lantern: Blocks.LanternBark
      },
      features: [
        %Feature{
          kind: :spreading_tree,
          block: Blocks.MantleOakLog,
          accent: Blocks.MantleOakLeaves,
          root: Blocks.MantleOakRoot,
          branch: Blocks.MantleOakBranch,
          spacing: 17,
          density: 0.87,
          radius: 9,
          height: 22,
          support_depth: 8,
          salt: 101
        },
        %Feature{
          kind: :slender_tree,
          block: Blocks.WhiteBirchLog,
          accent: Blocks.WhiteBirchLeaves,
          root: Blocks.WhiteBirchRoot,
          branch: Blocks.WhiteBirchBranch,
          spacing: 17,
          density: 0.92,
          radius: 5,
          height: 17,
          support_depth: 8,
          salt: 102
        },
        %Feature{
          kind: :stool_tree,
          block: Blocks.CopperHazelLog,
          accent: Blocks.CopperHazelLeaves,
          root: Blocks.CopperHazelRoot,
          branch: Blocks.CopperHazelBranch,
          spacing: 17,
          density: 0.95,
          radius: 4,
          height: 6,
          support_depth: 8,
          salt: 103
        },
        %Feature{
          kind: :tiered_tree,
          block: Blocks.FlagAlderLog,
          accent: Blocks.FlagAlderLeaves,
          root: Blocks.FlagAlderRoot,
          branch: Blocks.FlagAlderBranch,
          spacing: 17,
          density: 0.88,
          radius: 6,
          height: 15,
          support_depth: 8,
          salt: 104
        },
        %Feature{
          kind: :weeping_tree,
          block: Blocks.RedWillowLog,
          accent: Blocks.RedWillowLeaves,
          root: Blocks.RedWillowRoot,
          branch: Blocks.RedWillowBranch,
          spacing: 17,
          density: 0.84,
          radius: 7,
          height: 14,
          support_depth: 8,
          salt: 105
        },
        %Feature{
          kind: :paired_tree,
          block: Blocks.WingMapleLog,
          accent: Blocks.WingMapleLeaves,
          root: Blocks.WingMapleRoot,
          branch: Blocks.WingMapleBranch,
          spacing: 17,
          density: 0.83,
          radius: 7,
          height: 19,
          support_depth: 8,
          salt: 106
        },
        %Feature{
          kind: :vase_tree,
          block: Blocks.SeamElmLog,
          accent: Blocks.SeamElmLeaves,
          root: Blocks.SeamElmRoot,
          branch: Blocks.SeamElmBranch,
          spacing: 17,
          density: 0.83,
          radius: 8,
          height: 24,
          support_depth: 8,
          salt: 108
        },
        %Feature{
          kind: :boulder,
          block: Blocks.Granite,
          accent: Blocks.Granite,
          spacing: 56,
          density: 0.44,
          radius: 7,
          height: 8,
          support_depth: 24,
          salt: 107
        }
      ],
      structures: {Wyram.Remains, :woodland}
    }
  end
end
