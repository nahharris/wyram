defmodule Wyram.Blocks.Remains do
  @moduledoc "Old gray bone and the warm sheen of the youngest Crownbacks."
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Geometry, Material}
  alias Wyram.Shape.Connecting

  defblock WeatheredBone do
    template Wyram.Blocks.Solid
    capability %Wyram.Capability.Tags{names: ["wyram:bone"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     a: {154, 152, 145},
                     b: {176, 174, 166},
                     c: {128, 126, 120},
                     d: {201, 197, 185},
                     e: {91, 89, 84},
                     o: {54, 53, 50}
                   },
                   drawing: """
                   ......oooo......
                   ....oodbbboo....
                   ..oodbbcabbboo..
                   odbbbaedbbbbbbbo
                   oabbdbbbbbaaccco
                   oaaabbbdaaacccco
                   oacaabdaaccccceo
                   oaeeaaaaccecccco
                   oabcaabacceeccco
                   oaaaacaaacacccco
                   oaabaeecacccceeo
                   oaaaabaccccccceo
                   .ooaaaaacccccoo.
                   ...ooaaacccoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {162, 160, 153},
                     b: {177, 175, 168},
                     c: {145, 143, 136},
                     d: {189, 186, 177},
                     e: {103, 102, 98}
                   },
                   side: [
                     {5,
                      """
                      aaaabaaa
                      accaabba
                      aecaaaba
                      abdbaaaa
                      aaaaaaca
                      baaaacca
                      bbaaaaab
                      aaacaaaa
                      """},
                     {4,
                      """
                      abaacaaa
                      aaaaaaaa
                      caaaacca
                      abaaaeec
                      aabaacdb
                      abcaaaba
                      aacbaaaa
                      aaaaabaa
                      """},
                     {1,
                      """
                      aaaacaaa
                      aabacaaa
                      aaacccaa
                      aaceecba
                      aceedbaa
                      abdbcaaa
                      aaaacbaa
                      baaaaaaa
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock BrightBone do
    template Wyram.Blocks.Solid
    capability %Wyram.Capability.Tags{names: ["wyram:bone"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     a: {246, 216, 187},
                     b: {255, 237, 215},
                     c: {223, 178, 146},
                     d: {255, 252, 240},
                     e: {203, 151, 123},
                     o: {98, 66, 53}
                   },
                   drawing: """
                   ......oooo......
                   ....ooddddoo....
                   ..oodddbbbbboo..
                   odbbbbbbbbbbbbbo
                   oaddbbbbbbbaacco
                   oaabddbbbaacccco
                   obaabaddacccccco
                   oabaabaacccccceo
                   oaabaaaacccceeeo
                   oaaabaaaccceecco
                   oaaaaabaccecccco
                   oaaaaaaaccccccco
                   .ooaaaaacccccoo.
                   ...ooaaacccoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {249, 225, 203},
                     b: {255, 236, 216},
                     c: {242, 211, 185},
                     d: {255, 245, 231}
                   },
                   side: [
                     {4,
                      """
                      aaaaaaaa
                      abbaaaaa
                      aabbbaaa
                      aaaabbaa
                      aaaaaaaa
                      caaaaaaa
                      aaccaaaa
                      aaaaaaaa
                      """},
                     {1,
                      """
                      aaaaaaaa
                      aaaaaaca
                      aaaaaaaa
                      abbaaaaa
                      aabddbaa
                      aaaabbba
                      aaaaaaaa
                      aacaaaaa
                      """}
                   ]
                 }
               },
               override: true
  end

  # Bright bone thinner than a block, for shafts and ribs, for fine ribs and toes, and for
  # points. They meet every other bone and the ground, and leave the rest of their place open.
  defblock BrightBoneShaft do
    template Wyram.Blocks.BrightBone

    capability %Geometry{shape: %Connecting{width: 6, holds: ["wyram:bone", "wyram:soil"]}}
  end

  defblock BrightBoneSlender do
    template Wyram.Blocks.BrightBone

    capability %Geometry{shape: %Connecting{width: 4, holds: ["wyram:bone", "wyram:soil"]}}
  end

  defblock BrightBoneTip do
    template Wyram.Blocks.BrightBone

    capability %Geometry{shape: %Connecting{width: 2, holds: ["wyram:bone", "wyram:soil"]}}
  end
end
