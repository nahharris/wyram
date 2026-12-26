defmodule Wyram.Blocks.Climates do
  @moduledoc "From the first willow sprays above the ice to the last gold poplar in a dry gorge."
  use Wyram.Plugin.Catalog, kind: :block
  import Wyram.Blocks.SurfaceArt

  # The heath has a silver-green mat over the same blue-gray soil seen in a cut.
  terrain(FrozenLoam, :soil, {104, 108, 117}, {154, 181, 188})
  turf(HeathTurf, {104, 108, 117}, {145, 151, 99})
  flora(FrostCotton, :flower, {124, 134, 93}, {250, 251, 236})
  flora(CrustLichen, :carpet, {139, 80, 47}, {226, 152, 64})
  flora(WillowCarpet, :shrub, {135, 60, 57}, {172, 192, 163})
  flora(SunCup, :flower, {88, 112, 72}, {255, 197, 48})

  # Blue lanes also use ordinary slippery Ice. The dark ash and pale bubbles
  # make the two sides of a lane recognizable even under cloud.
  terrain(PackedSnow, :snow, {225, 237, 244}, {247, 251, 249})
  terrain(BubbleIce, :ice, {112, 168, 191}, {206, 247, 249})
  terrain(AshIce, :ice, {93, 119, 133}, {49, 58, 71})
  terrain(MoraineGravel, :gravel, {100, 103, 114}, {137, 130, 125})
  terrain(NoonIce, :ice, {75, 190, 202}, {255, 244, 163})

  # Keep the trunk, cut ends, limbs and foliage of each wood together.
  wood(WallCeiba, {115, 113, 95}, {225, 192, 137}, {46, 106, 57}, {126, 168, 74})
  wood(RedPalm, {163, 136, 96}, {233, 168, 113}, {45, 120, 74}, {152, 189, 73})
  wood(SkirtTupelo, {73, 65, 54}, {157, 135, 118}, {36, 92, 70}, {108, 158, 94})
  flora(CurtainVine, :fern, {36, 91, 44}, {111, 157, 67})
  flora(ScarletPalmFruit, :carpet, {118, 47, 25}, {244, 62, 25})
  flora(SkyLeaf, :fern, {29, 98, 75}, {107, 228, 238})

  terrain(SandstoneGravel, :gravel, {168, 110, 76}, {203, 150, 92})
  wood(BottleTree, {112, 121, 85}, {224, 189, 126}, {108, 121, 53}, {182, 176, 81})
  flora(HookScrub, :shrub, {105, 75, 50}, {142, 143, 67})
  flora(CandleThorn, :spike, {60, 104, 63}, {224, 149, 58})
  flora(CompassBriar, :shrub, {105, 72, 49}, {216, 205, 108})

  terrain(RibbonStone, :rock, {173, 74, 51}, {250, 159, 68})
  wood(GoldPoplar, {164, 141, 102}, {229, 199, 147}, {182, 129, 22}, {251, 204, 55})
  wood(RopeJuniper, {102, 70, 54}, {164, 110, 112}, {72, 93, 66}, {140, 158, 95})
  wood(SmokeTamarisk, {99, 64, 64}, {193, 135, 117}, {126, 127, 106}, {212, 153, 144})
end
