defmodule Wyram.Biomes.Geology do
  @moduledoc "Dry salt pans, cooling flows and the two sides of the cloud line."
  use Wyram.Plugin.Catalog, kind: :biome
  import Wyram.Biomes.Surface.Family
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Air, Weather}

  family(SaltBasins, :salt_basins,
    climate: %{temperature: 0.72, humidity: 0.09},
    weather: %Weather{clouds: 0.08, rain: 0.015, storms: 0.18, fog: 0.03},
    air: %Air{haze: 1.2, color: {255, 247, 235}},
    surface: Blocks.SaltCrust,
    soil: Blocks.FloodSilt,
    rock: Blocks.Sandstone,
    woods: [CopperHazel: :SmokeTamarisk],
    local: [
      Blocks.SaltCrust,
      Blocks.RoseSalt,
      Blocks.QuartzSand,
      Blocks.FloodSilt,
      Blocks.SaltGrass,
      Blocks.RedSamphire
    ]
  )

  family(Firelands, :firelands,
    climate: %{temperature: 0.92, humidity: 0.39},
    weather: %Weather{clouds: 0.48, rain: 0.15, storms: 0.47, fog: 0.14},
    air: %Air{haze: 1.36, color: {255, 230, 212}},
    surface: Blocks.RedCinder,
    soil: Blocks.BlackSand,
    rock: Blocks.Basalt,
    woods: [WhiteBirch: :Kilnwood, WingMaple: :UmbrellaTree, MantleOak: :WallCeiba],
    local: [
      Blocks.Basalt,
      Blocks.RedCinder,
      Blocks.BlackSand,
      Blocks.Steamstone,
      Blocks.EmberCrust,
      Blocks.TreeFern
    ]
  )

  family(HighRanges, :high_ranges,
    climate: %{temperature: 0.21, humidity: 0.38},
    weather: %Weather{clouds: 0.24, rain: 0.24, storms: 0.31, fog: 0.12},
    air: %Air{haze: 0.69, color: {227, 240, 255}},
    surface: Blocks.AlpineTurf,
    woods: [
      SeamElm: :BlackSpruce,
      WingMaple: :AmberLarch,
      FlagAlder: :FlagPine,
      MantleOak: :WingMaple
    ],
    local: [
      Blocks.RidgeSlate,
      Blocks.Marble,
      Blocks.AlpineTurf,
      Blocks.PackedSnow,
      Blocks.MoraineGravel,
      Blocks.WillowCarpet
    ]
  )

  family(CloudForests, :cloud_forests,
    climate: %{temperature: 0.43, humidity: 0.86},
    weather: %Weather{clouds: 0.71, rain: 0.42, storms: 0.12, fog: 0.63},
    air: %Air{haze: 2.18, color: {225, 246, 240}},
    woods: [
      FlagAlder: :CombYew,
      WhiteBirch: :CrookLaurel,
      CopperHazel: :LidMyrtle,
      SeamElm: :BlackSpruce
    ],
    local: [
      Blocks.Basalt,
      Blocks.Peat,
      Blocks.CloudLichen,
      Blocks.WetMoss,
      Blocks.OrchidMat,
      Blocks.MistThread
    ]
  )
end
