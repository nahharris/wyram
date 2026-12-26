defmodule Wyram.Blocks.Desert do
  @moduledoc "Sand, beds of desert rock and the ribbed stems of cacti."
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.Material

  defblock Sand do
    template Wyram.Blocks.Solid
    capability %Wyram.Capability.Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     a: {222, 161, 99},
                     b: {231, 173, 111},
                     c: {207, 143, 84},
                     d: {246, 198, 137},
                     e: {182, 113, 66},
                     o: {77, 46, 31}
                   },
                   drawing: """
                   ......oooo......
                   ....oobbbboo....
                   ..oobbdbbdbboo..
                   obbbbabbbbabbbbo
                   oaabbbbbbbbbccco
                   obaaabbbbbccccco
                   oaaaadbbcccccceo
                   oabaaaaaccceccco
                   oaaacaaaccccccco
                   oabaaaabccccceco
                   oaaaaadaceccccco
                   oacaaaaacccccceo
                   .ooaabaacccccoo.
                   ...ooaaacccoo...
                   .....ooccoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {221, 164, 105},
                     b: {230, 176, 115},
                     c: {211, 150, 95},
                     d: {239, 188, 129},
                     e: {196, 135, 86}
                   },
                   side: [
                     {6,
                      """
                      aaabaaab
                      bbaaaaca
                      aaacaaab
                      abaabaad
                      aabaaaab
                      caaabbaa
                      aabaacaa
                      abaaabaa
                      """},
                     {4,
                      """
                      baaaabba
                      aabaaacb
                      acaaabaa
                      aaabaaaa
                      bbaaacaa
                      aaabaaba
                      abaaaaba
                      aaaabaaa
                      """},
                     {1,
                      """
                      aabaaaaa
                      aaaabaac
                      abacccaa
                      aaacedba
                      baaabbaa
                      abaacaaa
                      aacaaaba
                      abaaaabb
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock RedRock, id: "red_rock" do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     a: {181, 78, 49},
                     b: {196, 90, 56},
                     c: {166, 67, 45},
                     d: {216, 108, 65},
                     e: {133, 56, 42},
                     o: {64, 30, 27}
                   },
                   drawing: """
                   ......oooo......
                   ....oobbbboo....
                   ..oobbddbbbboo..
                   obbdbbbbbbbbbbbo
                   oaabbbdbbbbbccco
                   oaaaabbbbbccccco
                   oaaaabbbccccccco
                   occcaaaacccceeeo
                   oaaccccceeeeccco
                   obbaaaaaccccccco
                   oaaabbbacccceeeo
                   ocaaaaaaccccccco
                   .ooaacaacceeeoo.
                   ...ooaaaceeoo...
                   .....ooceoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {173, 83, 56},
                     b: {184, 94, 62},
                     c: {159, 72, 52},
                     d: {199, 109, 72},
                     e: {142, 66, 53}
                   },
                   upright: true,
                   side: [
                     {5,
                      """
                      aaabaaaa
                      bbaaabbb
                      aaaacaaa
                      ccaaaaac
                      aaabaaaa
                      bbbbbaab
                      aaabaaad
                      acaacaaa
                      """},
                     {3,
                      """
                      aabbbbaa
                      baaaaaab
                      aaccaaaa
                      ccaaaccc
                      abaaabba
                      aaabbbba
                      abdaaaaa
                      aaaaccaa
                      """},
                     {1,
                      """
                      baaaacaa
                      aaabbcaa
                      aabbbcba
                      abaacaaa
                      caaceacc
                      aaacaaaa
                      abaaabbb
                      aabbaaaa
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock Ochre do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     a: {218, 126, 69},
                     b: {231, 144, 84},
                     c: {201, 108, 57},
                     d: {246, 172, 101},
                     e: {171, 84, 46},
                     o: {80, 40, 24}
                   },
                   drawing: """
                   ......oooo......
                   ....oobbbboo....
                   ..oobbddbbbboo..
                   obbdbbbbbbbbbbbo
                   oaabbbdbbbbbccco
                   oaaaabbbbbccccco
                   oaaaabbbccccccco
                   occcaaaacccceeeo
                   oaaccccceeeeccco
                   obbaaaaaccccccco
                   oaaabbbacccceeeo
                   ocaaaaaaccccccco
                   .ooaacaacceeeoo.
                   ...ooaaaceeoo...
                   .....ooceoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {209, 127, 67},
                     b: {222, 144, 82},
                     c: {192, 111, 60},
                     d: {233, 159, 94},
                     e: {171, 84, 46}
                   },
                   upright: true,
                   side: [
                     {4,
                      """
                      aaabbbaa
                      acaaaaaa
                      aaabcaaa
                      bbbaaabb
                      abdbbaaa
                      aaaaaaaa
                      aacacaac
                      caaaaaaa
                      """},
                     {3,
                      """
                      aabbaaaa
                      aaabbbba
                      baaaaaba
                      aaaaaacc
                      ccacaaaa
                      aaaabbaa
                      bbbbbaab
                      aaaaacaa
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock Ironstone do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     a: {137, 56, 45},
                     b: {154, 68, 50},
                     c: {122, 48, 43},
                     d: {180, 84, 54},
                     e: {95, 40, 40},
                     o: {52, 25, 27}
                   },
                   drawing: """
                   ......oooo......
                   ....oobbbboo....
                   ..oobbddbbbboo..
                   obbdbbbbbbbbbbbo
                   oaabbbdbbbbbccco
                   oaaaabbbbbccccco
                   oaaaabbbccccccco
                   occcaaaacccceeeo
                   oaaccccceeeeccco
                   obbaaaaaccccccco
                   oaaabbbacccceeeo
                   ocaaaaaaccccccco
                   .ooaacaacceeeoo.
                   ...ooaaaceeoo...
                   .....ooceoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {131, 63, 51},
                     b: {145, 71, 55},
                     c: {118, 55, 49},
                     d: {160, 85, 60},
                     e: {102, 48, 46}
                   },
                   upright: true,
                   side: [
                     {5,
                      """
                      aabaaaaa
                      baaaacaa
                      aaacccca
                      aacaabaa
                      aaaabbbb
                      bbaaaaba
                      aaabcaaa
                      caaaccca
                      """},
                     {2,
                      """
                      aaaaaaca
                      bbaacaaa
                      aaaceacc
                      accaaaab
                      aacaabba
                      bbdaaaaa
                      aaabbabb
                      acaaaaaa
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock Cactus do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     a: {67, 121, 76},
                     b: {107, 150, 80},
                     c: {43, 88, 65},
                     d: {211, 194, 114},
                     e: {32, 68, 54},
                     o: {20, 44, 36}
                   },
                   drawing: """
                   ......oooo......
                   ....oobbbboo....
                   ..oobbbaaabboo..
                   obbbbabababbbbbo
                   oabbbbbaabbbccco
                   oabaabbabbccceco
                   ocabdabacccecaeo
                   odabcabacaecceco
                   ocabcaabccedceco
                   ocabcaabcaecceco
                   ocabdaabcaecceco
                   ocabcaabccedceco
                   .ooacaabcaeccoo.
                   ...oocabceaoo...
                   .....oobcoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {67, 121, 76},
                     b: {107, 150, 80},
                     c: {43, 88, 65},
                     d: {211, 194, 114},
                     e: {32, 68, 54}
                   },
                   upright: true,
                   side: [
                     {3,
                      """
                      cabacaba
                      cadacaba
                      caaacaba
                      cabacada
                      cabacaaa
                      cabacaba
                      cadacaba
                      caaacaba
                      """},
                     {2,
                      """
                      cabacada
                      cabacaaa
                      cabacaba
                      cadacaba
                      caaacaba
                      cabacada
                      cabacaaa
                      cabacaba
                      """}
                   ],
                   top: """
                   accbbcca
                   cabbabac
                   cbcaacbc
                   babbbbab
                   bababbab
                   cbcaacbc
                   cababbac
                   accbbcca
                   """
                 }
               },
               override: true
  end
end
