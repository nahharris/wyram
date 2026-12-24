defmodule Wyram.Blocks.Ground do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.Material

  defblock Grass do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     p: {112, 108, 104},
                     v: {90, 126, 68},
                     k: {72, 48, 32},
                     i: {68, 98, 54},
                     h: {146, 108, 74},
                     j: {90, 61, 40},
                     w: {236, 226, 184},
                     d: {118, 82, 54},
                     t: {112, 150, 82},
                     o: {34, 38, 26},
                     u: {142, 178, 104},
                     g: {92, 128, 70},
                     e: {96, 65, 43}
                   },
                   drawing: """
                   ......oooo......
                   ....ooututoo....
                   ..ootuttwttvoo..
                   outvttuttttutvto
                   ogguttutvtttuiio
                   ogggguttvtuiiiio
                   ogdgggguuiiiijio
                   ogddgdggiijiijjo
                   oddddddgijjjjjjo
                   odhddddejjjkjjjo
                   odddedddjjjjjpjo
                   oeddddddjkjjjjjo
                   .ooddhddjjjkjoo.
                   ...oodedjjjoo...
                   .....oodkoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     a: {98, 133, 74},
                     b: {108, 144, 80},
                     c: {84, 118, 66},
                     d: {130, 162, 94},
                     e: {150, 154, 98},
                     f: {118, 82, 54},
                     g: {96, 65, 43},
                     h: {142, 104, 72},
                     k: {122, 118, 112},
                     w: {226, 218, 178}
                   },
                   top: [
                     {8,
                      """
                      abacbaab
                      bacabdba
                      cabbaabc
                      abdabcab
                      bacabbad
                      abbacaba
                      dabcabbc
                      abababda
                      """},
                     {6,
                      """
                      babacbab
                      abdbabca
                      bcabbaba
                      abbacbdb
                      cbabdaba
                      babcabac
                      abababba
                      bcbabdab
                      """},
                     # Worn down to the soil.
                     {1,
                      """
                      abacbaab
                      bacabeba
                      cabeefgc
                      abeffhge
                      bacefgeb
                      abbaceba
                      dabcabbc
                      abababda
                      """},
                     {1,
                      """
                      abacbaab
                      bawabdba
                      cabbaabc
                      abdabcwb
                      bacabbad
                      wbbacaba
                      dabcwbbc
                      abababda
                      """}
                   ],
                   side: [
                     {4,
                      """
                      babdabab
                      abacbaba
                      cbacgabc
                      gfcgffcf
                      fgffhfgf
                      ffhgfffg
                      gfffhgff
                      fhfgfffg
                      """},
                     {3,
                      """
                      abdababd
                      bacbabca
                      acgabcba
                      cffcgcga
                      ffgffffc
                      hfffgffg
                      ffgfffhf
                      gfffhgff
                      """},
                     # Stones that the soil no longer holds.
                     {1,
                      """
                      babdabab
                      cbagcaba
                      gcffgcbc
                      ffgfffcf
                      fkkfhfgf
                      gkkgffkg
                      fgffhgff
                      fhfgfffg
                      """}
                   ],
                   bottom: """
                   fgffhfgf
                   ffhgfffg
                   gffffgfh
                   fhfgffff
                   ffgffhgf
                   hfffgfff
                   fgfhffgf
                   ffgfffhg
                   """
                 }
               },
               override: true
  end

  defblock Dirt do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     p: {146, 142, 136},
                     v: {122, 86, 58},
                     k: {68, 45, 30},
                     q: {108, 105, 101},
                     h: {136, 97, 66},
                     j: {86, 58, 38},
                     d: {114, 79, 52},
                     t: {146, 106, 73},
                     o: {44, 29, 20},
                     u: {164, 124, 88},
                     e: {92, 62, 41}
                   },
                   drawing: """
                   ......oooo......
                   ....ooutttoo....
                   ..ootvttutttoo..
                   outtttvttpptutto
                   oddutvttqtttujjo
                   oddhduttutujjjjo
                   odedddduujjjkjjo
                   odddddedjjjjjjjo
                   odppddddkjjjjkjo
                   odqqdhddjjjjjjjo
                   odddddddjjkjqjjo
                   oedddeddjjjjjjko
                   .oodhdddjkjjjoo.
                   ...ooddejjjoo...
                   .....oodkoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     f: {118, 82, 54},
                     g: {96, 65, 43},
                     h: {142, 104, 72},
                     k: {122, 118, 112},
                     r: {164, 136, 98}
                   },
                   side: [
                     {5,
                      """
                      fgffhfgf
                      ffhgfffg
                      gffffgfh
                      fhfgffff
                      ffgffhgf
                      hfffgfff
                      fgfhffgf
                      ffgfffhg
                      """},
                     {4,
                      """
                      ffgffffh
                      hffffgff
                      fgfhffgf
                      fffgffff
                      gfffffhg
                      ffhfgfff
                      fgffffgf
                      fffhgfff
                      """},
                     {1,
                      """
                      fgffhfgf
                      ffhgfffg
                      gfkkfgfh
                      fhkkgfff
                      ffggfhgf
                      hfffgkff
                      fgfhffgf
                      ffgfffhg
                      """},
                     # Roots of something long gone.
                     {1,
                      """
                      frffhfgf
                      frhgfffg
                      grrffgfh
                      fhrgffff
                      ffgrrhgf
                      hfffgrff
                      fgfhfrrf
                      ffgfffhg
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock Stone do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     c: {94, 96, 105},
                     v: {138, 140, 147},
                     a: {124, 126, 133},
                     b: {104, 106, 114},
                     h: {142, 144, 151},
                     n: {62, 64, 75},
                     t: {158, 160, 166},
                     o: {40, 42, 52},
                     u: {180, 182, 188},
                     e: {76, 78, 88}
                   },
                   drawing: """
                   ......oooo......
                   ....ooutttoo....
                   ..ootttvttttoo..
                   outtvntttvvttuto
                   oaautvnnttttucco
                   ohaaauttnvucccco
                   oaabnaauuccecceo
                   oabanhaaccccceco
                   oaaannbacencceco
                   ohaaaanbccnncceo
                   oabbaaaaecccncco
                   oaaahaabcceccnco
                   .ooaaabaccceeoo.
                   ...ooaabcccoo...
                   .....ooaeoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     k: {126, 128, 134},
                     l: {108, 110, 118},
                     m: {146, 148, 154},
                     n: {80, 82, 92},
                     o: {122, 130, 100}
                   },
                   side: [
                     {6,
                      """
                      kkmmkkkl
                      klkkkmkk
                      lllkkkkk
                      kkkkkllk
                      mkkkkklk
                      kkmkkkkk
                      kllkkkmm
                      kkkkklkk
                      """},
                     {6,
                      """
                      kkkkkkmk
                      kklkkkkk
                      kkllkkkm
                      mkkkkkkk
                      kkkkmkkl
                      klkkkkll
                      kkkmkkkk
                      kkkkkklk
                      """},
                     # Cracked.
                     {2,
                      """
                      kknmkkkl
                      kkknmkkk
                      lkknnmkk
                      kkkkknnl
                      mkknmmkn
                      kknkkkkk
                      knlkkkmm
                      nkkkklkk
                      """},
                     # A corner broke off.
                     {1,
                      """
                      nnnlmkkk
                      nnlmkkkk
                      nlmkkmkk
                      lmkkkkkl
                      mkkkkkkk
                      kkmkkllk
                      kkkkkkkk
                      klkkkkmk
                      """},
                     # Lichen.
                     {1,
                      """
                      kkmmkkkl
                      klkookkk
                      lkkoookk
                      kkkkooko
                      mkokkklk
                      kkmkkkkk
                      kllkkomm
                      kkkkklkk
                      """}
                   ]
                 }
               },
               override: true
  end

  # Bleached by more years than anyone could count.
  defblock Bone do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     c: {180, 164, 134},
                     v: {216, 203, 176},
                     a: {216, 204, 176},
                     b: {194, 179, 149},
                     h: {230, 219, 194},
                     n: {120, 102, 78},
                     t: {236, 227, 206},
                     o: {74, 61, 46},
                     u: {250, 245, 232},
                     e: {158, 142, 113}
                   },
                   drawing: """
                   ......oooo......
                   ....ooutttoo....
                   ..oottttvtttoo..
                   outtvttttttnttto
                   oaauttttvnntucco
                   ohaaautttnucccco
                   oaaaabauucceccco
                   oahnaaaaccccccco
                   oaaannaacccceceo
                   oaabaanacnccccco
                   ohanaanhnnecceco
                   oaaaaaabcnccccco
                   .ooabaaaeccccoo.
                   ...ooaahcccoo...
                   .....ooaeoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     A: {222, 211, 184},
                     B: {212, 200, 172},
                     C: {232, 223, 200},
                     D: {190, 175, 146},
                     G: {146, 128, 102}
                   },
                   side: [
                     {8,
                      """
                      AAAAABAA
                      CAAAABBA
                      AAABAAAA
                      AABAAAAC
                      AAAAAAAA
                      BAAAAACA
                      ABAAAAAA
                      AAACAABA
                      """},
                     {6,
                      """
                      ACAAAAAA
                      AAAABAAA
                      ABAAAADA
                      AAACAAAA
                      AAAAAABA
                      ADAABAAA
                      AAAAAACA
                      BAACAAAA
                      """},
                     # A long crack.
                     {1,
                      """
                      AAGCABAA
                      AAGCABBA
                      AAAGCAAA
                      AADGAAAC
                      AAAAGCAA
                      BAAAGCAA
                      ABAAAGCA
                      AAACAAGA
                      """},
                     # The spongy inside shows.
                     {1,
                      """
                      AAAAABAA
                      CAABAAAA
                      AABDBAAC
                      ABDGDDBA
                      AABDGDBA
                      BAABDBAA
                      ABAAAABA
                      AAACAAAA
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock Horn do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     c: {66, 52, 46},
                     v: {90, 72, 62},
                     i: {86, 69, 60},
                     a: {92, 74, 65},
                     b: {72, 57, 50},
                     h: {124, 103, 89},
                     t: {116, 95, 82},
                     o: {30, 23, 21},
                     u: {150, 128, 110},
                     e: {50, 39, 35}
                   },
                   drawing: """
                   ......oooo......
                   ....oouttuoo....
                   ..ooutvvvvtuoo..
                   outvvttttttvvtuo
                   ohautvtuutvtuico
                   ohbahutvvtueieco
                   ohbahbauuiceieco
                   ohbahbahceiceico
                   ohbahbahceiceico
                   oabahbaaceiceceo
                   ohbaabaheciceico
                   ohbahbahceiceico
                   .ooahbahceiceoo.
                   ...oobahceioo...
                   .....oohcoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     E: {92, 74, 66},
                     F: {72, 57, 52},
                     G: {112, 92, 80},
                     H: {146, 126, 108}
                   },
                   side: [
                     {5,
                      """
                      EFEEGEFE
                      EFEGGEFE
                      EFEEGEFF
                      FFEEGEEF
                      EFEEEEEF
                      EFGEEFEF
                      EEGEEFEE
                      EFGEEFEE
                      """},
                     {4,
                      """
                      EEFEEGEE
                      EEFEEGEF
                      GEFFEGEF
                      GEEFEEEF
                      GEEFEEFE
                      EEFFEGFE
                      EEFEEGFE
                      EFFEEGEE
                      """},
                     # Splintered.
                     {1,
                      """
                      EFEHGEFE
                      EFEHHEFE
                      EFEEHEFF
                      FFEEHGEF
                      EFHEEHEF
                      EFHEEFEF
                      EEHGEFEE
                      EFGHEFEE
                      """}
                   ]
                 }
               },
               override: true
  end
end
