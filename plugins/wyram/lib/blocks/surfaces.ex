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

  # A hide stretched over a frame of wood. Only the hide throws back.
  defblock Trampoline do
    template Wyram.Blocks.Solid
    capability %Surface{bounciness: %{top: 0.75}}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     l: {206, 162, 108},
                     f: {164, 118, 72},
                     g: {130, 90, 55},
                     n: {112, 76, 47},
                     m: {218, 190, 144},
                     h: {236, 214, 172},
                     r: {184, 80, 58},
                     a: {232, 214, 174},
                     k: {66, 47, 36},
                     b: {192, 172, 134},
                     x: {50, 36, 30},
                     p: {116, 80, 50},
                     q: {96, 65, 42},
                     i: {76, 51, 35},
                     j: {92, 63, 41},
                     o: {40, 27, 20}
                   },
                   drawing: """
                   ......oooo......
                   ....ooffffoo....
                   ..ooffrrrrffoo..
                   offmmrhhhhrmmffo
                   offlmmrrrrmmlggo
                   offfflmmmmlggggo
                   okafffflllggnbxo
                   oakkkfffgggxxxbo
                   okkakkafgbxxbxbo
                   offakakkxxbxxggo
                   opqffkkabxbggijo
                   oqpppffaxggjjjio
                   .ooqqpqfgijijoo.
                   ...oopppjjioo...
                   .....ooqioo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     l: {178, 132, 84},
                     f: {150, 106, 66},
                     g: {128, 89, 56},
                     m: {208, 180, 134},
                     h: {224, 200, 156},
                     r: {172, 74, 54},
                     c: {222, 204, 164},
                     k: {62, 45, 35},
                     p: {108, 75, 47},
                     q: {88, 60, 39}
                   },
                   top: """
                   glfffflg
                   lkcmmckl
                   fcmrrmcf
                   fmrhhrmf
                   fmrhhrmf
                   fcmrrmcf
                   lkcmmckl
                   glfffflg
                   """,
                   # Cords tie the hide down.
                   side: """
                   lflllfll
                   gfgffgfg
                   kckkkckk
                   ckckckck
                   kkkckkkc
                   gfffgffg
                   pqpppqpp
                   qpqqpqqp
                   """,
                   bottom: """
                   gfffffgf
                   pqppqppq
                   pppqpppp
                   qqqqqqqq
                   ppqppppq
                   pqppqppp
                   qqqqqqqq
                   ppppqppq
                   """
                 }
               },
               override: true
  end

  # The cap of a mushroom, as soft on its sides as on its top.
  defblock Puffcap do
    template Wyram.Blocks.Solid
    capability %Surface{bounciness: 0.6}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     t: {214, 112, 92},
                     u: {230, 136, 110},
                     s: {250, 238, 210},
                     v: {224, 202, 170},
                     a: {186, 88, 77},
                     b: {168, 74, 68},
                     y: {222, 204, 174},
                     z: {198, 172, 144},
                     d: {146, 64, 62},
                     c: {128, 53, 55},
                     w: {186, 164, 140},
                     x: {160, 134, 116},
                     o: {62, 26, 32}
                   },
                   drawing: """
                   ......oooo......
                   ....oottttoo....
                   ..ootttsssvtoo..
                   otuttsssvtttstto
                   oaauttttttssuddo
                   oabaautvttucdwdo
                   oayyybauuddddxdo
                   oayyzaaadddddddo
                   oaazyybacddwwddo
                   oabazzaaddwwwxco
                   oaaaaaaadwwwxddo
                   oayaabaaddxxdddo
                   .oozaaybddddcoo.
                   ...ooayycddoo...
                   .....oozdoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {180, 82, 73},
                     b: {200, 98, 83},
                     c: {216, 120, 98},
                     s: {242, 228, 198},
                     t: {218, 194, 162},
                     w: {232, 214, 184},
                     g: {204, 178, 148},
                     n: {166, 136, 112}
                   },
                   side: [
                     {7,
                      """
                      bbbabbbb
                      babbbbab
                      bbbbbcbb
                      bbabcbbb
                      bbbbbbba
                      cbbbabbb
                      bbbabbbb
                      babbbbbc
                      """},
                     {4,
                      """
                      bbbbabbb
                      bacssbbb
                      bcssssbb
                      bbsssstb
                      bbssstta
                      abbtttbb
                      bbbabbba
                      bcbbbbbb
                      """},
                     {4,
                      """
                      bbbbbbab
                      bssbbbbb
                      bstabcbb
                      abbbbbbb
                      bbbbbssb
                      babbssst
                      bbbbbstb
                      bbabbbbb
                      """}
                   ],
                   # The gills below.
                   bottom: [
                     {1,
                      """
                      wgnwgnwg
                      wgnwgnwg
                      wgnwgnwg
                      wgwwgnwg
                      wgnwgnwg
                      wgnwgwwg
                      wgnwgnwg
                      wgnwgnwg
                      """}
                   ]
                 }
               },
               override: true
  end
end
