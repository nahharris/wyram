defmodule Wyram.Blocks.Crust do
  @moduledoc "Collectible varieties from the geological atlas. See Wyram.WorldGen for their order."
  use Wyram.Plugin.Catalog, kind: :block
  import Wyram.Blocks.SurfaceArt

  # Granite
  terrain(RoseGranite, :rock, {199, 138, 132}, {144, 196, 190})
  terrain(WhiteGranite, :rock, {224, 217, 206}, {169, 162, 151})
  terrain(DarkGranite, :rock, {88, 77, 82}, {146, 135, 140})
  terrain(RedGranite, :rock, {154, 80, 70}, {212, 138, 128})

  # Basalt
  terrain(BlueBlackBasalt, :rock, {38, 46, 70}, {96, 104, 128})
  terrain(WeatheredBasalt, :rock, {117, 81, 65}, {175, 139, 123})

  # Gabbro
  terrain(BlackGabbro, :rock, {48, 48, 54}, {106, 106, 112})
  terrain(GreenBlackGabbro, :rock, {49, 65, 58}, {107, 123, 116})

  # Andesite
  terrain(GrayAndesite, :rock, {135, 129, 133}, {193, 187, 191})
  terrain(PaleAndesite, :rock, {190, 184, 183}, {248, 242, 241})
  terrain(VioletAndesite, :rock, {117, 103, 128}, {175, 161, 186})

  # Obsidian
  terrain(BlackObsidian, :marble, {35, 31, 48}, {93, 89, 106})
  terrain(MahoganyObsidian, :marble, {80, 37, 36}, {138, 95, 94})
  terrain(SnowflakeObsidian, :marble, {74, 69, 87}, {215, 209, 217})
  terrain(GoldenObsidian, :marble, {103, 77, 48}, {161, 135, 106})

  # Pumice
  terrain(GrayPumice, :pumice, {164, 158, 159}, {222, 216, 217})

  # Scoria
  terrain(RustScoria, :pumice, {151, 65, 43}, {209, 123, 101})
  terrain(BlackScoria, :pumice, {58, 50, 49}, {116, 108, 107})

  # Tuff
  terrain(CreamTuff, :rock, {222, 204, 166}, {167, 149, 224})
  terrain(GoldenTuff, :rock, {196, 149, 72}, {141, 207, 130})
  terrain(GreenTuff, :rock, {137, 141, 126}, {195, 199, 184})

  # Rhyolite
  terrain(RoseRhyolite, :slate, {201, 134, 134}, {146, 192, 192})
  terrain(CreamRhyolite, :slate, {220, 192, 162}, {165, 250, 220})
  terrain(RedBandedRhyolite, :slate, {163, 75, 57}, {221, 133, 115})

  # Diorite
  terrain(LightDiorite, :rock, {195, 197, 196}, {140, 142, 141})
  terrain(DarkDiorite, :rock, {85, 82, 87}, {143, 140, 145})

  # Pegmatite
  terrain(RosePegmatite, :rock, {212, 137, 149}, {157, 195, 207})
  terrain(MilkyPegmatite, :rock, {230, 222, 208}, {175, 167, 153})

  # Peridotite
  terrain(OlivePeridotite, :gravel, {129, 126, 65}, {187, 184, 123})
  terrain(DarkPeridotite, :gravel, {52, 73, 48}, {110, 131, 106})

  # Sandstone
  terrain(WhiteSandstone, :slate, {225, 214, 190}, {170, 159, 248})
  terrain(RedSandstone, :slate, {180, 93, 58}, {238, 151, 116})
  terrain(BrownSandstone, :slate, {137, 96, 71}, {195, 154, 129})
  terrain(BandedSandstone, :slate, {197, 137, 80}, {142, 195, 138})

  # Limestone
  terrain(BlueLimestone, :rock, {135, 150, 162}, {193, 208, 220})
  terrain(DarkLimestone, :rock, {98, 96, 97}, {156, 154, 155})
  terrain(ShellyLimestone, :rock, {201, 181, 148}, {146, 239, 206})

  # Shale
  terrain(CharcoalShale, :slate, {70, 65, 74}, {128, 123, 132})
  terrain(RustShale, :slate, {149, 80, 58}, {207, 138, 116})
  terrain(OliveShale, :slate, {121, 115, 68}, {179, 173, 126})

  # Conglomerate
  terrain(MixedConglomerate, :gravel, {152, 115, 94}, {210, 173, 152})
  terrain(PaleConglomerate, :gravel, {191, 179, 154}, {249, 237, 212})
  terrain(RedConglomerate, :gravel, {153, 81, 68}, {211, 139, 126})

  # Chalk
  terrain(IvoryChalk, :rock, {234, 219, 183}, {179, 164, 241})

  # Siltstone
  terrain(OchreSiltstone, :slate, {192, 139, 68}, {250, 197, 126})
  terrain(GraySiltstone, :slate, {145, 140, 133}, {203, 198, 191})

  # Mudstone
  terrain(RedMudstone, :rock, {140, 72, 56}, {198, 130, 114})
  terrain(GreenMudstone, :rock, {102, 122, 97}, {160, 180, 155})
  terrain(GrayMudstone, :rock, {115, 111, 108}, {173, 169, 166})

  # Breccia
  terrain(PaleBreccia, :gravel, {192, 172, 149}, {250, 230, 207})
  terrain(RedBreccia, :gravel, {173, 81, 68}, {231, 139, 126})
  terrain(DarkBreccia, :gravel, {83, 73, 68}, {141, 131, 126})

  # Ironstone
  terrain(UmberIronstone, :slate, {103, 67, 52}, {161, 125, 110})

  # Dolostone
  terrain(BuffDolostone, :rock, {198, 171, 134}, {143, 229, 192})
  terrain(GrayDolostone, :rock, {151, 146, 145}, {209, 204, 203})
  terrain(RoseDolostone, :rock, {189, 135, 128}, {247, 193, 186})

  # Quartzite
  terrain(WhiteQuartzite, :marble, {238, 232, 228}, {183, 177, 173})
  terrain(HoneyQuartzite, :marble, {221, 174, 92}, {166, 232, 150})
  terrain(RoseQuartzite, :marble, {228, 167, 173}, {173, 225, 231})

  # Marble
  terrain(GreenMarble, :marble, {73, 122, 100}, {131, 180, 158})
  terrain(BlackMarble, :marble, {40, 39, 50}, {98, 97, 108})
  terrain(PinkMarble, :marble, {232, 179, 170}, {177, 237, 228})
  terrain(GoldVeinedMarble, :marble, {203, 176, 119}, {242, 190, 64})

  # Slate
  terrain(BlueSlate, :slate, {76, 97, 123}, {134, 155, 181})
  terrain(GreenSlate, :slate, {83, 111, 97}, {141, 169, 155})
  terrain(PurpleSlate, :slate, {116, 92, 120}, {174, 150, 178})

  # Gneiss
  terrain(CreamGneiss, :marble, {148, 135, 121}, {206, 193, 179})
  terrain(RoseGneiss, :marble, {169, 112, 107}, {227, 170, 165})
  terrain(SilverGneiss, :marble, {147, 150, 162}, {205, 208, 220})

  # Schist
  terrain(SilverSchist, :slate, {162, 161, 167}, {220, 219, 225})
  terrain(BronzeSchist, :slate, {154, 114, 83}, {212, 172, 141})
  terrain(GarnetSchist, :slate, {134, 70, 92}, {192, 128, 150})

  # Phyllite
  terrain(SilverPhyllite, :slate, {181, 183, 190}, {239, 241, 248})
  terrain(SagePhyllite, :slate, {146, 155, 121}, {204, 213, 179})

  # Serpentinite
  terrain(ForestSerpentinite, :marble, {36, 81, 65}, {94, 139, 123})
  terrain(JadeSerpentinite, :marble, {71, 137, 117}, {129, 195, 175})

  # Hornfels
  terrain(CharcoalHornfels, :rock, {69, 65, 74}, {127, 123, 132})
  terrain(PlumHornfels, :rock, {104, 70, 73}, {162, 128, 131})

  # Deposits
  terrain(RockSalt, :salt, {230, 215, 200}, {175, 160, 145})
  terrain(Gypsum, :salt, {223, 217, 202}, {168, 162, 147})
  terrain(Travertine, :salt, {206, 171, 120}, {151, 229, 178})
  terrain(Coal, :salt, {38, 36, 42}, {96, 94, 100})
  terrain(Lignite, :salt, {79, 57, 46}, {137, 115, 104})

  # Ores
  terrain(Malachite, :rock, {53, 129, 97}, {111, 187, 155})
  terrain(Chalcopyrite, :rock, {183, 140, 59}, {241, 198, 117})
  terrain(Hematite, :rock, {136, 65, 55}, {194, 123, 113})
  terrain(Cassiterite, :rock, {96, 85, 99}, {154, 143, 157})
  terrain(Sphalerite, :rock, {151, 99, 72}, {209, 157, 130})
  terrain(Galena, :rock, {105, 109, 132}, {163, 167, 190})
  terrain(NativeSilver, :rock, {194, 201, 212}, {139, 146, 157})
  terrain(NativeGold, :rock, {237, 184, 59}, {182, 242, 117})

  # Gems
  terrain(ClearQuartz, :crystal, {221, 220, 232}, {166, 165, 177})
  terrain(MilkyQuartz, :crystal, {234, 222, 208}, {179, 167, 153})
  terrain(SmokyQuartz, :crystal, {145, 116, 108}, {203, 174, 166})
  terrain(Amethyst, :crystal, {135, 81, 179}, {193, 139, 237})
  terrain(ClearCalcite, :crystal, {211, 223, 222}, {156, 168, 167})
  terrain(HoneyCalcite, :crystal, {225, 161, 89}, {170, 219, 147})
  terrain(GreenFluorite, :crystal, {89, 182, 147}, {147, 240, 205})
  terrain(VioletFluorite, :crystal, {134, 84, 174}, {192, 142, 232})
  terrain(SilverMica, :crystal, {192, 189, 199}, {250, 247, 144})
  terrain(BronzeMica, :crystal, {187, 132, 84}, {245, 190, 142})
  terrain(WineGarnet, :crystal, {136, 40, 58}, {194, 98, 116})
  terrain(GreenGarnet, :crystal, {94, 135, 68}, {152, 193, 126})
  terrain(Aquamarine, :crystal, {98, 191, 206}, {156, 249, 151})
  terrain(Emerald, :crystal, {43, 170, 116}, {101, 228, 174})
  terrain(Ruby, :crystal, {203, 52, 77}, {148, 110, 135})
  terrain(Sapphire, :crystal, {49, 89, 194}, {107, 147, 139})
  terrain(Sulfur, :crystal, {232, 208, 70}, {177, 153, 128})

  # Soil
  terrain(SlateChips, :soil, {101, 99, 117}, {159, 157, 175})
  terrain(GrayClay, :soil, {142, 146, 150}, {200, 204, 208})
  terrain(VolcanicAsh, :soil, {99, 88, 87}, {157, 146, 145})

  # Transport
  terrain(Loess, :gravel, {196, 168, 121}, {141, 226, 179})

  # Altered
  terrain(VeiledGranite, :marble, {195, 171, 203}, {140, 229, 148})
  terrain(BuoyantGranite, :marble, {180, 163, 223}, {238, 221, 168})
  terrain(SkyGranite, :marble, {198, 195, 243}, {143, 140, 188})
  terrain(VeiledBasalt, :marble, {68, 72, 97}, {126, 130, 155})
  terrain(BuoyantBasalt, :marble, {58, 84, 112}, {116, 142, 170})
  terrain(SkyBasalt, :marble, {69, 121, 146}, {127, 179, 204})
  terrain(VeiledLimestone, :marble, {200, 183, 153}, {145, 241, 211})
  terrain(BuoyantLimestone, :marble, {231, 212, 159}, {176, 157, 217})
  terrain(SkyLimestone, :marble, {255, 241, 198}, {200, 186, 143})
  terrain(VeiledSlate, :marble, {88, 74, 108}, {146, 132, 166})
  terrain(BuoyantSlate, :marble, {106, 93, 154}, {164, 151, 212})
  terrain(SkySlate, :marble, {135, 122, 197}, {193, 180, 142})
end
