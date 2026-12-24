defmodule Wyram.Blocks.Ground do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.Texture
  alias Wyram.Capability.Material

  defblock Grass do
    template Wyram.Blocks.Solid

    capability %Material{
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
