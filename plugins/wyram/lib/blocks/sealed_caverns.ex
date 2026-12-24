defmodule Wyram.Blocks.SealedCaverns do
  @moduledoc "Blocks that lead to the sealed caverns of the crystal dark."
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.Material

  # A vein of violet crystal in the dark rock. All veins lead to a cavern without a way in.
  defblock VioletVein do
    template Wyram.Blocks.Solid

    capability %Material{
                 mode: :emissive,
                 icon: %Icon{
                   palette: %{
                     a: {62, 64, 83},
                     b: {52, 54, 71},
                     c: {42, 43, 60},
                     e: {33, 34, 48},
                     g: {134, 62, 206},
                     o: {17, 17, 27},
                     q: {196, 122, 255},
                     t: {90, 93, 116},
                     u: {112, 116, 142},
                     w: {244, 220, 255}
                   },
                   drawing: """
                   ......oooo......
                   ....ooutttoo....
                   ..oogttttqwtoo..
                   outtqwqttqgttuto
                   oaautgqwqgttucco
                   oaaaauttgtuccccg
                   ogaaaaauuccccgqw
                   owqgaaaaccccgqgo
                   ogqwqaaaccgqwgco
                   oaagqwgagqwgccco
                   obaaaagqwqgcceco
                   oaaaaaagqccccceo
                   .ooaaagqgccceoo.
                   ...ooaqwgcoo....
                   .....oogoo......
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   # The rock glows too, so it is drawn darker than it looks.
                   palette: %{
                     a: {17, 19, 30},
                     b: {13, 14, 23},
                     c: {22, 25, 40},
                     g: {84, 30, 150},
                     q: {158, 78, 236},
                     w: {236, 204, 255}
                   },
                   # The vein leaves every side in the middle, so it runs on from block to block.
                   side: [
                     {4,
                      """
                      aacgqaab
                      acaagqab
                      baaggwgc
                      ggagqwqg
                      qwqwqgaq
                      agqgaaca
                      aabqgaab
                      aaagqaaa
                      """},
                     {3,
                      """
                      aabqgaca
                      abaqwgaa
                      baaagqaa
                      gqgagwqg
                      qgwqqqgq
                      aaagwqab
                      caagqgaa
                      aacgqaab
                      """},
                     {3,
                      """
                      acagqaab
                      aabgqgaa
                      agaaqwga
                      gqwgqgag
                      qgqwgaqq
                      aagqaagc
                      abaqgaaa
                      baagqcaa
                      """}
                   ]
                 }
               },
               override: true
  end
end
