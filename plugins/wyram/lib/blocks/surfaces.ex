defmodule Wyram.Blocks.Surfaces do
  @moduledoc false
  # Blocks that change how a character moves. They are only there to build with: no biome uses them.
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Material, Surface}

  defblock Ice do
    template Wyram.Blocks.Solid
    capability %Surface{slipperiness: 0.8}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     c: {112, 158, 192},
                     v: {180, 212, 230},
                     a: {150, 192, 218},
                     b: {128, 174, 206},
                     h: {184, 216, 234},
                     n: {84, 128, 164},
                     t: {200, 226, 239},
                     w: {244, 251, 253},
                     o: {36, 62, 88},
                     u: {226, 241, 248},
                     e: {92, 138, 174},
                     g: {150, 190, 216}
                   },
                   drawing: """
                   ......oooo......
                   ....ooutttoo....
                   ..ootttwttttoo..
                   outttwwttttvttuo
                   oaauttttttwttcco
                   ohaaauttwtuccgco
                   ohhaaaauucccggco
                   oahaanaaccccgcco
                   oaaannaaccccccco
                   oaaanaahcgccnceo
                   oabaaahhggccnnco
                   oaaaaahaccccccco
                   .ooaaaaaccceoo..
                   ...ooaabccoo....
                   .....ooaeoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     i: {164, 203, 225},
                     j: {150, 191, 216},
                     k: {182, 215, 233},
                     w: {224, 240, 248},
                     n: {116, 162, 194},
                     m: {136, 179, 207}
                   },
                   side: [
                     {6,
                      """
                      iiiiikii
                      ijiikwii
                      iiikwiii
                      iiikiiji
                      jiiiiiii
                      iiiiiiki
                      iiijikii
                      iiiiiiii
                      """},
                     {6,
                      """
                      iiijiiii
                      iiiiiiik
                      kiiiiiii
                      iiiiijii
                      iiikiiii
                      iikwiiii
                      ikiiiiji
                      iiiiiiii
                      """},
                     # Cracks run through it.
                     {2,
                      """
                      iiniiiki
                      iiiniiii
                      ikinkiii
                      iiiinnii
                      iiiniknn
                      jiniiiii
                      iniiiiji
                      niiiikii
                      """},
                     # Air that froze inside.
                     {1,
                      """
                      iiiiiiii
                      iikkiiii
                      ikmmkiki
                      iikkiiii
                      iiiiikki
                      ikiikmmk
                      iiiiikki
                      iiiiiiii
                      """}
                   ]
                 }
               },
               override: true
  end
end
