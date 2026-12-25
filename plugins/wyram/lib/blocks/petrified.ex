defmodule Wyram.Blocks.Petrified do
  @moduledoc "Wood of the oldest trees, turned to stone: bark, pale wood, dark rings and a heart."
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.Material

  # The same block lies in standing and in fallen trunks, so no drawing has a
  # direction of its own. The rings come from the layers of the trunk.

  defblock PetrifiedBark, id: "petrified_bark" do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     a: {104, 88, 78},
                     b: {126, 109, 95},
                     c: {84, 70, 64},
                     e: {60, 49, 47},
                     o: {36, 29, 29}
                   },
                   drawing: """
                   ......oooo......
                   ....oobbbboo....
                   ..oobbbebbbboo..
                   obbebbbbbebbbbbo
                   oaabbebbbbbeccco
                   oaeaabbbbbccecco
                   oaeaaabbcceccceo
                   oaaaeaaacceccceo
                   oeaaeaaaccccecco
                   oaeaaaeaceccecco
                   oaeaaaeaceccccco
                   oaaaeaaaccceccco
                   .ooaeaaacceccoo.
                   ...ooaeacceoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {104, 88, 78},
                     b: {124, 107, 94},
                     c: {86, 72, 65},
                     d: {60, 49, 47},
                     e: {142, 125, 108}
                   },
                   # Plates with cracks between them, which meet at the edges.
                   side: [
                     {6,
                      """
                      abadaaca
                      aaadabaa
                      baadaaab
                      dddcaadd
                      aabaddaa
                      abaadaba
                      aacadaaa
                      daaadacd
                      """},
                     {5,
                      """
                      aabdaaab
                      abadacaa
                      aaaddaba
                      ddcaadda
                      abaaadab
                      aabaadaa
                      caaabdaa
                      dabaadcd
                      """},
                     # A plate that came off.
                     {2,
                      """
                      abadaaca
                      aaadabaa
                      baddddab
                      ddcbebdd
                      aadbbdaa
                      abaddaba
                      aacadaaa
                      daaadacd
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock PetrifiedWood, id: "petrified_wood" do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     a: {191, 170, 142},
                     b: {209, 191, 164},
                     c: {168, 146, 120},
                     d: {150, 120, 97},
                     e: {176, 154, 127},
                     o: {72, 58, 48}
                   },
                   drawing: """
                   ......oooo......
                   ....oobddboo....
                   ..oobdbbbbdboo..
                   obbdbbdddbbdbbbo
                   oaabdbbbbbdbccco
                   oaaaabdddbccccco
                   oaaaaabbbcccccco
                   oaaaaaaaccccccco
                   oaeaaaaacccceeco
                   oaaaaeeaccccccco
                   oaaaaaaacceeccco
                   oaeeaaaaccccccco
                   .ooaaaaaccceeoo.
                   ...ooaaacccoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {191, 170, 142},
                     b: {204, 185, 157},
                     c: {176, 154, 127},
                     d: {158, 135, 109},
                     e: {219, 203, 180}
                   },
                   side: [
                     {7,
                      """
                      aabaaaca
                      acaaabaa
                      aacaaaab
                      baacaaaa
                      aaaaccaa
                      aabaaacc
                      caaabaaa
                      aacaaaba
                      """},
                     {5,
                      """
                      abaaaaac
                      aaacaaba
                      caaaacaa
                      acabaaac
                      aacaabaa
                      baaacaaa
                      aabaaaca
                      aaaabaaa
                      """},
                     # A seam of clear stone.
                     {2,
                      """
                      aabaaaca
                      acaaebaa
                      aacaeaab
                      baaeaaaa
                      aaeadcaa
                      aaeaaacc
                      caaeaaaa
                      aacaaaba
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock PetrifiedRing, id: "petrified_ring" do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     a: {133, 104, 84},
                     b: {152, 122, 99},
                     c: {113, 87, 72},
                     d: {96, 72, 61},
                     e: {120, 93, 76},
                     o: {52, 39, 35}
                   },
                   drawing: """
                   ......oooo......
                   ....oobddboo....
                   ..oobdbbbbdboo..
                   obbdbbdddbbdbbbo
                   oaabdbbbbbdbccco
                   oaaaabdddbccccco
                   oaaaaabbbcccccco
                   oaaaaaaaccccccco
                   oaeaaaaacccceeco
                   oaaaaeeaccccccco
                   oaaaaaaacceeccco
                   oaeeaaaaccccccco
                   .ooaaaaaccceeoo.
                   ...ooaaacccoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {133, 104, 84},
                     b: {150, 120, 97},
                     c: {116, 89, 73},
                     d: {98, 74, 62}
                   },
                   side: [
                     {6,
                      """
                      aacaabaa
                      abaacaaa
                      aaabaaca
                      caaaabaa
                      aacaaaab
                      baaadaaa
                      aabaaaca
                      acaaabaa
                      """},
                     {4,
                      """
                      abaaacaa
                      aaacaaab
                      caabaaaa
                      aaaadcaa
                      abaaacaa
                      aacaaaba
                      aaabaaac
                      caaaabaa
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock PetrifiedHeart, id: "petrified_heart" do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     a: {142, 92, 96},
                     b: {166, 113, 106},
                     c: {116, 74, 88},
                     d: {208, 152, 98},
                     e: {98, 62, 78},
                     o: {54, 33, 43}
                   },
                   drawing: """
                   ......oooo......
                   ....oobddboo....
                   ..oobdbbbbdboo..
                   obbdbbdddbbdbbbo
                   oaabdbbbbbdbccco
                   oaaaabdddbccccco
                   oaaaaabbbcccccco
                   oaaaaaaaccccccco
                   oaeaaaaacccceeco
                   oaaaaeeaccccccco
                   oaaaaaaacceeccco
                   oaeeaaaaccccccco
                   .ooaaaaaccceeoo.
                   ...ooaaacccoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {142, 92, 96},
                     b: {162, 109, 104},
                     c: {118, 76, 89},
                     d: {204, 148, 96},
                     e: {222, 200, 172}
                   },
                   # Faded bands of color, as stone keeps them where wood was densest.
                   side: [
                     {10,
                      """
                      aabaacaa
                      acaabaab
                      abacaaca
                      caaabaaa
                      aacaaaba
                      baabacaa
                      aaacaaab
                      acaaabaa
                      """},
                     {3,
                      """
                      aabaacaa
                      acaadaab
                      abadbaca
                      aadbaaca
                      cadaabaa
                      aabaaaca
                      acaacaab
                      aaabaaca
                      """},
                     {1,
                      """
                      abaacaaa
                      aacaaeab
                      caabeaca
                      aabeacaa
                      aaeabaac
                      baeacaaa
                      aacaaaba
                      acaabaca
                      """}
                   ]
                 }
               },
               override: true
  end
end
