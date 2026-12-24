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
                     i: {138, 188, 219},
                     j: {123, 175, 209},
                     k: {160, 204, 229},
                     w: {214, 236, 247},
                     n: {90, 143, 182},
                     m: {108, 160, 196}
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
