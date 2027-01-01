defmodule Wyram.WorldGen do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :worldgen
  alias Wyram.{Biomes, Blocks}
  alias Wyram.WorldGen.Islands
  alias Wyram.WorldGen.Carver

  defworldgen Wilderness do
    %{
      # Islands lie below, between and above the heights at which clouds drift.
      realms: %Wyram.WorldGen.Realms{highest_land: 650, skies: {548, 1000}},
      islands: %Islands{layers: [{548, 585}, {615, 735}, {765, 935}, {965, 1000}]},
      rift_spread: 96,
      geology: [
        # Granite
        Blocks.Granite,
        Blocks.RoseGranite,
        Blocks.WhiteGranite,
        Blocks.DarkGranite,
        Blocks.RedGranite,
        # Basalt
        Blocks.Basalt,
        Blocks.BlueBlackBasalt,
        Blocks.WeatheredBasalt,
        # Gabbro
        Blocks.BlackGabbro,
        Blocks.GreenBlackGabbro,
        # Andesite
        Blocks.GrayAndesite,
        Blocks.PaleAndesite,
        Blocks.VioletAndesite,
        # Obsidian
        Blocks.BlackObsidian,
        Blocks.MahoganyObsidian,
        Blocks.SnowflakeObsidian,
        Blocks.GoldenObsidian,
        # Pumice
        Blocks.Pumice,
        Blocks.GrayPumice,
        # Scoria
        Blocks.RustScoria,
        Blocks.BlackScoria,
        # Tuff
        Blocks.CreamTuff,
        Blocks.GoldenTuff,
        Blocks.GreenTuff,
        # Rhyolite
        Blocks.RoseRhyolite,
        Blocks.CreamRhyolite,
        Blocks.RedBandedRhyolite,
        # Diorite
        Blocks.LightDiorite,
        Blocks.DarkDiorite,
        # Pegmatite
        Blocks.RosePegmatite,
        Blocks.MilkyPegmatite,
        # Peridotite
        Blocks.OlivePeridotite,
        Blocks.DarkPeridotite,
        # Sandstone
        Blocks.Sandstone,
        Blocks.WhiteSandstone,
        Blocks.RedSandstone,
        Blocks.BrownSandstone,
        Blocks.BandedSandstone,
        # Limestone
        Blocks.Limestone,
        Blocks.BlueLimestone,
        Blocks.DarkLimestone,
        Blocks.ShellyLimestone,
        # Shale
        Blocks.CharcoalShale,
        Blocks.RustShale,
        Blocks.OliveShale,
        # Conglomerate
        Blocks.MixedConglomerate,
        Blocks.PaleConglomerate,
        Blocks.RedConglomerate,
        # Chalk
        Blocks.Chalk,
        Blocks.IvoryChalk,
        # Siltstone
        Blocks.PaleSiltstone,
        Blocks.OchreSiltstone,
        Blocks.GraySiltstone,
        # Mudstone
        Blocks.RedMudstone,
        Blocks.GreenMudstone,
        Blocks.GrayMudstone,
        # Breccia
        Blocks.PaleBreccia,
        Blocks.RedBreccia,
        Blocks.DarkBreccia,
        # Ironstone
        Blocks.Ironstone,
        Blocks.UmberIronstone,
        # Dolostone
        Blocks.BuffDolostone,
        Blocks.GrayDolostone,
        Blocks.RoseDolostone,
        # Quartzite
        Blocks.WhiteQuartzite,
        Blocks.HoneyQuartzite,
        Blocks.RoseQuartzite,
        # Marble
        Blocks.Marble,
        Blocks.GreenMarble,
        Blocks.BlackMarble,
        Blocks.PinkMarble,
        Blocks.GoldVeinedMarble,
        # Slate
        Blocks.Slate,
        Blocks.BlueSlate,
        Blocks.GreenSlate,
        Blocks.PurpleSlate,
        # Gneiss
        Blocks.CreamGneiss,
        Blocks.RoseGneiss,
        Blocks.SilverGneiss,
        # Schist
        Blocks.SilverSchist,
        Blocks.BronzeSchist,
        Blocks.GarnetSchist,
        # Phyllite
        Blocks.SilverPhyllite,
        Blocks.SagePhyllite,
        # Serpentinite
        Blocks.ForestSerpentinite,
        Blocks.JadeSerpentinite,
        # Hornfels
        Blocks.CharcoalHornfels,
        Blocks.PlumHornfels,
        # Deposits
        Blocks.RockSalt,
        Blocks.Gypsum,
        Blocks.Travertine,
        Blocks.Flowstone,
        Blocks.Coal,
        Blocks.Lignite,
        # Ores
        Blocks.Malachite,
        Blocks.Chalcopyrite,
        Blocks.Hematite,
        Blocks.Cassiterite,
        Blocks.Sphalerite,
        Blocks.Galena,
        Blocks.NativeSilver,
        Blocks.NativeGold,
        # Gems
        Blocks.ClearQuartz,
        Blocks.MilkyQuartz,
        Blocks.SmokyQuartz,
        Blocks.Amethyst,
        Blocks.ClearCalcite,
        Blocks.HoneyCalcite,
        Blocks.GreenFluorite,
        Blocks.VioletFluorite,
        Blocks.SilverMica,
        Blocks.BronzeMica,
        Blocks.WineGarnet,
        Blocks.GreenGarnet,
        Blocks.Aquamarine,
        Blocks.Emerald,
        Blocks.Ruby,
        Blocks.Sapphire,
        Blocks.Sulfur,
        # Soil
        Blocks.SlateChips,
        Blocks.ForestLoam,
        Blocks.PrairieLoam,
        Blocks.FloodSilt,
        Blocks.Peat,
        Blocks.FrozenLoam,
        Blocks.GrayClay,
        Blocks.VolcanicAsh,
        # Transport
        Blocks.GraniteGravel,
        Blocks.LimestoneGravel,
        Blocks.RiverGravel,
        Blocks.MoraineGravel,
        Blocks.Loess,
        Blocks.BlackSand,
        # Altered
        Blocks.VeiledGranite,
        Blocks.BuoyantGranite,
        Blocks.SkyGranite,
        Blocks.VeiledBasalt,
        Blocks.BuoyantBasalt,
        Blocks.SkyBasalt,
        Blocks.VeiledLimestone,
        Blocks.BuoyantLimestone,
        Blocks.SkyLimestone,
        Blocks.VeiledSlate,
        Blocks.BuoyantSlate,
        Blocks.SkySlate,
        # Resistant wood across older channels and ice in mountain valleys
        Blocks.PetrifiedArchwoodBark,
        Blocks.PetrifiedArchwoodWood,
        Blocks.BubbleIce
      ],
      borders: %Wyram.WorldGen.Field{scale: 28, octaves: 3, salt: 211},
      biomes: [
        # surface
        Biomes.Woodland,
        Biomes.Grasslands,
        Biomes.Needlewoods,
        Biomes.Wetlands,
        Biomes.Riverlands,
        Biomes.Sinklands,
        Biomes.Boughlands,
        Biomes.Tundra,
        Biomes.Icefields,
        Biomes.Rainforests,
        Biomes.Thornlands,
        Biomes.RedDesert,
        Biomes.SaltBasins,
        Biomes.Firelands,
        Biomes.HighRanges,
        Biomes.CloudForests,
        Biomes.ChaliceFields,
        Biomes.GlassReefs,
        Biomes.WinterGardens,
        Biomes.Coasts,
        # ocean
        Biomes.OpenSea,
        Biomes.KelpForest,
        # underworld
        Biomes.CrystalDark,
        # skies
        Biomes.HighMeadows
      ],
      # Small caves near the surface. Deeper down, rooms take their place.
      carvers: [%Carver{min_y: -96}]
    }
  end
end
