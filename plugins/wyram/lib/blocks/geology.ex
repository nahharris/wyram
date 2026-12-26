defmodule Wyram.Blocks.Geology do
  @moduledoc "Mineral beds and the plants that follow the last salt, fire, ice and fog."
  use Wyram.Plugin.Catalog, kind: :block
  import Wyram.Blocks.SurfaceArt
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Material, Tags}

  # A dry white plate and a pink crystal that can be carried away separately.
  terrain(SaltCrust, :salt, {226, 219, 203}, {248, 244, 233})
  terrain(RoseSalt, :crystal, {209, 134, 133}, {248, 205, 178})
  flora(SaltGrass, :grass, {109, 119, 66}, {206, 203, 127})
  flora(RedSamphire, :shrub, {97, 94, 53}, {198, 54, 62})

  terrain(Basalt, :rock, {55, 55, 64}, {89, 84, 91})
  terrain(RedCinder, :gravel, {132, 64, 46}, {187, 98, 58})
  terrain(BlackSand, :sand, {60, 51, 49}, {86, 71, 62})
  terrain(Steamstone, :rock, {208, 175, 125}, {245, 223, 177})
  wood(Kilnwood, {88, 78, 77}, {137, 61, 47}, {155, 74, 34}, {235, 138, 54})

  # A closed crust. Only narrow seams keep their light in the dark. Each
  # drawing meets its neighbors at the same four places along the edges.
  defblock EmberCrust do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {28, 24, 31},
                     l: {92, 82, 83},
                     m: {67, 60, 65},
                     d: {44, 39, 46},
                     r: {169, 55, 30},
                     a: {227, 77, 24},
                     f: {255, 172, 47}
                   },
                   drawing: """
                   ......oooo......
                   ....oollrmoo....
                   ..oolmllafmmoo..
                   oolllmrfmmmmlmoo
                   ommllafmmmlmrado
                   ormrammmmllrafdo
                   ofarmllmmlroaddo
                   odarmmmmoraddddo
                   odrafmmoaadddddo
                   oddrammoroddddro
                   oddrammoodddrafo
                   omarmmmooorfaddo
                   .oorammoorfddoo.
                   ...oorroaadoo...
                   .....ooaroo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   afterglow: [:f, :a],
                   palette: %{
                     l: {82, 73, 75},
                     m: {56, 50, 57},
                     d: {38, 33, 40},
                     r: {125, 48, 38},
                     a: {221, 65, 26},
                     f: {254, 157, 43}
                   },
                   side: [
                     {5,
                      """
                      mmdarmml
                      mlmardlm
                      lmrfrdmd
                      aafrdmra
                      drrafarm
                      mdmdraml
                      mllmradm
                      mmdaarmm
                      """},
                     {3,
                      """
                      mmdarmml
                      mmdrarmm
                      mllrammd
                      armmrraa
                      rardrfdm
                      mraaafdm
                      lmdarmml
                      mmdarmmm
                      """},
                     {2,
                      """
                      mmdarmml
                      mdardmlm
                      drfrmmmd
                      aarmmraa
                      mrafardm
                      lmrdarmm
                      mldardll
                      mmdarmmm
                      """}
                   ]
                 }
               },
               override: true
  end

  terrain(RidgeSlate, :slate, {79, 89, 107}, {131, 144, 155})
  terrain(Marble, :marble, {193, 193, 188}, {142, 146, 154})
  turf(AlpineTurf, {70, 51, 40}, {128, 157, 91})

  # The yew and the spruce share a dark crown. A lighter sage tip gives
  # away the yew through the mist. Myrtle has a much warmer, peeling bark.
  wood(CombYew, {95, 68, 69}, {141, 66, 76}, {36, 84, 74}, {117, 171, 130})
  wood(CrookLaurel, {91, 89, 54}, {158, 123, 74}, {59, 107, 53}, {151, 183, 74})
  wood(LidMyrtle, {156, 86, 49}, {198, 125, 107}, {81, 122, 83}, {168, 192, 97})
  flora(CloudLichen, :carpet, {115, 150, 121}, {205, 219, 184})
  flora(WetMoss, :carpet, {43, 77, 49}, {113, 152, 59})
  flora(OrchidMat, :flower, {77, 134, 70}, {221, 134, 192})
  flora(MistThread, :grass, {100, 152, 130}, {175, 238, 229})
end
