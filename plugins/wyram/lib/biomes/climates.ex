defmodule Wyram.Biomes.Climates do
  @moduledoc "The cold plain and its ice, the tropical forest and the last trees before the dunes."
  use Wyram.Plugin.Catalog, kind: :biome
  import Wyram.Biomes.Surface.Family
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Air, Weather}

  family(Tundra, :tundra,
    climate: %{temperature: 0.12, humidity: 0.38},
    weather: %Weather{clouds: 0.48, rain: 0.12, storms: 0.09, fog: 0.12},
    air: %Air{haze: 0.88, color: {233, 240, 255}},
    surface: Blocks.HeathTurf,
    soil: Blocks.FrozenLoam,
    local: [
      Blocks.Peat,
      Blocks.SnowCrust,
      Blocks.FrostCotton,
      Blocks.CrustLichen,
      Blocks.WillowCarpet,
      Blocks.SunCup
    ]
  )

  family(Icefields, :icefields,
    climate: %{temperature: 0.03, humidity: 0.61},
    weather: %Weather{clouds: 0.55, rain: 0.14, storms: 0.04, fog: 0.22},
    air: %Air{haze: 1.25, color: {220, 243, 255}},
    surface: Blocks.PackedSnow,
    soil: Blocks.Ice,
    local: [
      Blocks.PackedSnow,
      Blocks.Ice,
      Blocks.BubbleIce,
      Blocks.AshIce,
      Blocks.MoraineGravel,
      Blocks.NoonIce
    ]
  )

  family(Rainforests, :rainforests,
    climate: %{temperature: 0.83, humidity: 0.92},
    weather: %Weather{clouds: 0.71, rain: 0.61, storms: 0.51, fog: 0.42},
    air: %Air{haze: 1.54, color: {235, 255, 223}},
    rock: Blocks.Basalt,
    woods: [
      MantleOak: :WallCeiba,
      SeamElm: :LadderFig,
      WhiteBirch: :RedPalm,
      RedWillow: :SkirtTupelo
    ],
    local: [
      Blocks.FloodSilt,
      Blocks.FloodSiltGrass,
      Blocks.TreeFern,
      Blocks.CurtainVine,
      Blocks.ScarletPalmFruit,
      Blocks.SkyLeaf
    ]
  )

  family(Thornlands, :thornlands,
    climate: %{temperature: 0.79, humidity: 0.19},
    weather: %Weather{clouds: 0.19, rain: 0.06, storms: 0.46, fog: 0.03},
    air: %Air{haze: 1.05, color: {255, 243, 217}},
    rock: Blocks.RedRock,
    soil: Blocks.RedClay,
    surface: Blocks.RedClayGrass,
    woods: [CopperHazel: :BottleTree, WingMaple: :UmbrellaTree],
    local: [
      Blocks.Sand,
      Blocks.SandstoneGravel,
      Blocks.HookScrub,
      Blocks.CandleThorn,
      Blocks.DryGrass,
      Blocks.CompassBriar
    ]
  )

  family(RedDesert, :red_desert,
    climate: %{temperature: 0.91, humidity: 0.05},
    weather: %Weather{clouds: 0.10, rain: 0.01, storms: 0.26, fog: 0.01},
    air: %Air{haze: 1.21, color: {255, 232, 199}},
    surface: Blocks.Sand,
    soil: Blocks.SandstoneGravel,
    rock: Blocks.RedRock,
    woods: [
      WhiteBirch: :GoldPoplar,
      CopperHazel: :RopeJuniper,
      WingMaple: :UmbrellaTree,
      RedWillow: :WellFig,
      FlagAlder: :SmokeTamarisk
    ],
    local: [
      Blocks.DryGrass,
      Blocks.HookScrub,
      Blocks.Ochre,
      Blocks.Ironstone,
      Blocks.RibbonStone,
      Blocks.Cactus
    ]
  )
end
