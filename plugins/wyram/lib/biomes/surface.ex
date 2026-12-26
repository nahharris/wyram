defmodule Wyram.Biomes.Surface.Family do
  @moduledoc false
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Feature, Field, Grove}

  # The DSL takes literal settings. Expand the shared grid once per declaration,
  # substituting a whole wood at a time, including its roots and loose leaves.
  defmacro family(name, profile, opts) do
    woods = Keyword.get(opts, :woods, [])

    part = fn wood, suffix ->
      species = Keyword.get(woods, wood, wood)
      {:__aliases__, [], [:Wyram, :Blocks, String.to_atom(Atom.to_string(species) <> suffix)]}
    end

    {spacing, height, density} =
      case profile do
        :chalice_fields -> {23, 16, 0.82}
        :glass_reefs -> {18, 24, 0.94}
        :winter_gardens -> {26, 14, 0.88}
        profile when profile in [:thornlands, :red_desert] -> {24, 7, 0.57}
        :icefields -> {36, 12, 0.66}
        _ -> {56, 8, 0.44}
      end

    structures =
      case profile do
        :woodland -> quote(do: {Wyram.Remains, :woodland})
        :boughlands -> quote(do: {Wyram.UpperPasture, :grove})
        _ -> []
      end

    quote do
      defbiome unquote(name), id: unquote(Atom.to_string(profile)) do
        %{
          realm: :surface,
          climate: unquote(opts[:climate]),
          weather: unquote(opts[:weather]),
          air: unquote(opts[:air]),
          surface: unquote(Keyword.get(opts, :surface, quote(do: Blocks.ForestLoamGrass))),
          soil: unquote(Keyword.get(opts, :soil, quote(do: Blocks.ForestLoam))),
          rock: unquote(Keyword.get(opts, :rock, quote(do: Blocks.Granite))),
          water: Blocks.Water,
          grove: %Grove{
            profile: unquote(profile),
            local: unquote(opts[:local]),
            stands: %Field{scale: 380, octaves: 3, salt: 717},
            magic: %Field{scale: 640, octaves: 3, salt: 719},
            fringe: [
              unquote(part.(:MantleOak, "Fringe")),
              unquote(part.(:WhiteBirch, "Fringe")),
              unquote(part.(:CopperHazel, "Fringe")),
              unquote(part.(:FlagAlder, "Fringe")),
              unquote(part.(:RedWillow, "Fringe")),
              unquote(part.(:WingMaple, "Fringe")),
              unquote(part.(:SeamElm, "Fringe"))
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
              block: unquote(part.(:MantleOak, "Log")),
              accent: unquote(part.(:MantleOak, "Leaves")),
              root: unquote(part.(:MantleOak, "Root")),
              branch: unquote(part.(:MantleOak, "Branch")),
              spacing: 17,
              density: 0.87,
              radius: 9,
              height: unquote(if profile == :rainforests, do: 36, else: 22),
              support_depth: 8,
              salt: 101
            },
            %Feature{
              kind: :slender_tree,
              block: unquote(part.(:WhiteBirch, "Log")),
              accent: unquote(part.(:WhiteBirch, "Leaves")),
              root: unquote(part.(:WhiteBirch, "Root")),
              branch: unquote(part.(:WhiteBirch, "Branch")),
              spacing: 17,
              density: 0.92,
              radius: 5,
              height: 17,
              support_depth: 8,
              salt: 102
            },
            %Feature{
              kind: :stool_tree,
              block: unquote(part.(:CopperHazel, "Log")),
              accent: unquote(part.(:CopperHazel, "Leaves")),
              root: unquote(part.(:CopperHazel, "Root")),
              branch: unquote(part.(:CopperHazel, "Branch")),
              spacing: 17,
              density: 0.95,
              radius: 4,
              height: unquote(if profile == :thornlands, do: 12, else: 6),
              support_depth: 8,
              salt: 103
            },
            %Feature{
              kind: :tiered_tree,
              block: unquote(part.(:FlagAlder, "Log")),
              accent: unquote(part.(:FlagAlder, "Leaves")),
              root: unquote(part.(:FlagAlder, "Root")),
              branch: unquote(part.(:FlagAlder, "Branch")),
              spacing: 17,
              density: 0.88,
              radius: 6,
              height: 15,
              support_depth: 8,
              salt: 104
            },
            %Feature{
              kind: :weeping_tree,
              block: unquote(part.(:RedWillow, "Log")),
              accent: unquote(part.(:RedWillow, "Leaves")),
              root: unquote(part.(:RedWillow, "Root")),
              branch: unquote(part.(:RedWillow, "Branch")),
              spacing: 17,
              density: 0.84,
              radius: 7,
              height: 14,
              support_depth: 8,
              salt: 105
            },
            %Feature{
              kind: :paired_tree,
              block: unquote(part.(:WingMaple, "Log")),
              accent: unquote(part.(:WingMaple, "Leaves")),
              root: unquote(part.(:WingMaple, "Root")),
              branch: unquote(part.(:WingMaple, "Branch")),
              spacing: 17,
              density: 0.83,
              radius: 7,
              height: 19,
              support_depth: 8,
              salt: 106
            },
            %Feature{
              kind: :vase_tree,
              block: unquote(part.(:SeamElm, "Log")),
              accent: unquote(part.(:SeamElm, "Leaves")),
              root: unquote(part.(:SeamElm, "Root")),
              branch: unquote(part.(:SeamElm, "Branch")),
              spacing: 17,
              density: 0.83,
              radius: unquote(if profile in [:boughlands, :rainforests], do: 11, else: 8),
              height: 24,
              support_depth: 8,
              salt: 108
            },
            %Feature{
              kind: :boulder,
              block: Blocks.Granite,
              accent:
                unquote(
                  if profile in [:thornlands, :red_desert],
                    do: quote(do: Blocks.Cactus),
                    else: quote(do: Blocks.Granite)
                ),
              spacing: unquote(spacing),
              density: unquote(density),
              radius: 7,
              height: unquote(height),
              support_depth: 24,
              salt: 107
            }
          ],
          structures: unquote(structures)
        }
      end
    end
  end
end

defmodule Wyram.Biomes.Surface do
  @moduledoc "Woodland and its six neighbors share a geology, a planting grid and the old remains."
  use Wyram.Plugin.Catalog, kind: :biome
  import Wyram.Biomes.Surface.Family
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Air, Weather}

  family(Woodland, :woodland,
    climate: %{temperature: 0.30, humidity: 0.66},
    weather: %Weather{},
    air: %Air{},
    local: []
  )

  family(Grasslands, :grasslands,
    climate: %{temperature: 0.63, humidity: 0.26},
    weather: %Weather{clouds: 0.2, rain: 0.1, storms: 0.3, fog: 0.04},
    air: %Air{haze: 0.85, color: {255, 251, 237}},
    woods: [WingMaple: :UmbrellaTree],
    local: [
      Blocks.PrairieLoam,
      Blocks.PrairieLoamGrass,
      Blocks.DryGrass,
      Blocks.RedPoppy,
      Blocks.BlueFlax,
      Blocks.RainkeeperLeaf
    ]
  )

  family(Needlewoods, :needlewoods,
    climate: %{temperature: 0.19, humidity: 0.50},
    weather: %Weather{clouds: 0.51, rain: 0.26, storms: 0.18, fog: 0.19},
    air: %Air{haze: 1.1, color: {224, 240, 255}},
    woods: [SeamElm: :BlackSpruce, WingMaple: :AmberLarch, FlagAlder: :FlagPine],
    local: [
      Blocks.NeedleLitter,
      Blocks.SnowCrust,
      Blocks.Fireweed,
      Blocks.BellCone,
      Blocks.CharredWood,
      Blocks.Peat
    ]
  )

  family(Wetlands, :wetlands,
    climate: %{temperature: 0.49, humidity: 0.82},
    weather: %Weather{clouds: 0.62, rain: 0.45, storms: 0.36, fog: 0.44},
    air: %Air{haze: 1.65, color: {223, 249, 238}},
    woods: [SeamElm: :KneeCypress],
    local: [
      Blocks.Peat,
      Blocks.FloodSilt,
      Blocks.FenMat,
      Blocks.Cane,
      Blocks.MarshMarigold,
      Blocks.Cottongrass
    ]
  )

  family(Riverlands, :riverlands,
    climate: %{temperature: 0.51, humidity: 0.61},
    weather: %Weather{clouds: 0.39, rain: 0.25, storms: 0.3, fog: 0.22},
    air: %Air{haze: 1.18, color: {241, 250, 255}},
    local: [
      Blocks.FloodSilt,
      Blocks.FloodSiltGrass,
      Blocks.RiverGravel,
      Blocks.QuartzSand,
      Blocks.RedOsier,
      Blocks.RiverMint
    ]
  )

  family(Sinklands, :sinklands,
    climate: %{temperature: 0.71, humidity: 0.46},
    weather: %Weather{clouds: 0.38, rain: 0.24, storms: 0.31, fog: 0.18},
    air: %Air{haze: 1.08, color: {252, 249, 242}},
    woods: [RedWillow: :WellFig],
    local: [
      Blocks.Chalk,
      Blocks.LimestoneGravel,
      Blocks.Flowstone,
      Blocks.SpringMoss,
      Blocks.BirdsNestFern,
      Blocks.TreeFern
    ]
  )

  family(Boughlands, :boughlands,
    climate: %{temperature: 0.74, humidity: 0.75},
    weather: %Weather{clouds: 0.49, rain: 0.35, storms: 0.29, fog: 0.29},
    air: %Air{haze: 1.25, color: {243, 255, 232}},
    woods: [SeamElm: :LadderFig, WingMaple: :DropPear],
    local: [
      Blocks.WovenBough,
      Blocks.ForkHumus,
      Blocks.BasketMoss,
      Blocks.SunOrchid,
      Blocks.Fallfruit,
      Blocks.TreeFern
    ]
  )
end
