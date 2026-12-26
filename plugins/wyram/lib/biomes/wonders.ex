defmodule Wyram.Biomes.Wonders do
  @moduledoc "The great flowers, the wind-scoured reefs, the sheltered ice and the sea edge."
  use Wyram.Plugin.Catalog, kind: :biome
  import Wyram.Biomes.Surface.Family
  alias Wyram.Blocks
  alias Wyram.WorldGen.{Air, Weather}

  family(ChaliceFields, :chalice_fields,
    climate: %{temperature: 0.68, humidity: 0.54},
    weather: %Weather{clouds: 0.37, rain: 0.25, storms: 0.53, fog: 0.13},
    air: %Air{haze: 0.94, color: {255, 245, 227}},
    surface: Blocks.PrairieLoamGrass,
    soil: Blocks.PrairieLoam,
    rock: Blocks.Basalt,
    woods: [WingMaple: :UmbrellaTree],
    local: [
      Blocks.ChaliceStem,
      Blocks.RedPetal,
      Blocks.ChaliceHusk,
      Blocks.NightPetal,
      Blocks.ChaliceBud,
      Blocks.PetalFall
    ]
  )

  family(GlassReefs, :glass_reefs,
    climate: %{temperature: 0.72, humidity: 0.12},
    weather: %Weather{clouds: 0.10, rain: 0.04, storms: 0.46, fog: 0.02},
    air: %Air{haze: 0.69, color: {255, 238, 217}},
    surface: Blocks.SaltCrust,
    soil: Blocks.QuartzSand,
    rock: Blocks.Basalt,
    local: [
      Blocks.PaleSiltstone,
      Blocks.AmberSailglass,
      Blocks.GreenSailglass,
      Blocks.FrostedSailglass,
      Blocks.GlassChips,
      Blocks.LeeBroom
    ]
  )

  family(WinterGardens, :winter_gardens,
    climate: %{temperature: 0.14, humidity: 0.62},
    weather: %Weather{clouds: 0.57, rain: 0.19, storms: 0.08, fog: 0.33},
    air: %Air{haze: 1.21, color: {217, 244, 255}},
    rock: Blocks.Basalt,
    woods: [CopperHazel: :DwarfWillow, MantleOak: :PanePlum],
    local: [
      Blocks.RoofIce,
      Blocks.Steamstone,
      Blocks.WinterBloom,
      Blocks.IceBlossom,
      Blocks.SpringMoss,
      Blocks.TreeFern
    ]
  )

  family(Coasts, :coasts,
    climate: %{temperature: 0.52, humidity: 0.68},
    weather: %Weather{clouds: 0.44, rain: 0.29, storms: 0.42, fog: 0.27},
    air: %Air{haze: 1.04, color: {232, 246, 255}},
    surface: Blocks.ShellSand,
    soil: Blocks.QuartzSand,
    rock: Blocks.Basalt,
    woods: [
      CopperHazel: :DwarfWillow,
      SeamElm: :ArchMangrove,
      WhiteBirch: :RedPalm,
      FlagAlder: :FlagPine,
      MantleOak: :FlagAlder
    ],
    local: [
      Blocks.Ice,
      Blocks.Pumice,
      Blocks.MoonShell,
      Blocks.BlackSand,
      Blocks.FloodSilt,
      Blocks.Chalk
    ]
  )
end
