defmodule Wyram.Blocks.Woodland do
  @moduledoc "The living Woodland: mantle oak, dark forest loam and pale granite."
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Geometry, Material, Tags}
  alias Wyram.Shape.Connecting

  defblock MantleOakLog do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:log"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {32, 23, 20},
                     b: {94, 65, 43},
                     h: {226, 174, 96},
                     n: {182, 122, 58},
                     r: {136, 98, 64},
                     p: {108, 76, 50},
                     q: {80, 54, 38},
                     d: {48, 35, 29},
                     c: {87, 61, 42},
                     i: {66, 45, 33},
                     e: {42, 31, 26}
                   },
                   drawing: """
                   ......oooo......
                   ....oobhhboo....
                   ..oobhhnnhhboo..
                   obhhnnhhhhnnhhbo
                   orbhhnnhhnnhhbeo
                   orpqbhhnnhhbcieo
                   orpqdrbhhbeccieo
                   orpqdrpqcieccieo
                   orpqdrpqcieccieo
                   oppqdrpdcieicieo
                   orpqddpdcceiciio
                   orpdqrpqcieccieo
                   .oodqrpqcieccoo.
                   ...oorpqcieoo...
                   .....oopioo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     r: {130, 94, 62},
                     p: {105, 74, 49},
                     q: {78, 53, 37},
                     d: {48, 35, 29},
                     s: {34, 25, 22},
                     h: {218, 166, 90},
                     m: {188, 130, 64},
                     n: {150, 96, 46}
                   },
                   # The furrows of all drawings meet at the edges.
                   side: [
                     {6,
                      """
                      rppqdrpd
                      rppqdrpq
                      rpqddrpq
                      rpqdrppd
                      ppqdrppd
                      rpqddrpq
                      rppqdrpd
                      rppqdrpd
                      """},
                     # Two ridges trade places.
                     {4,
                      """
                      rppqdrpd
                      rpqddppd
                      ppqdrppq
                      pqddrpqd
                      qddrrpqd
                      dqrrppqd
                      qrppqdpd
                      rppqdrpd
                      """},
                     # A knot.
                     {1,
                      """
                      rppqdrpd
                      rpqdqrpd
                      rqdppqpd
                      pdpsspqd
                      pdpsspqd
                      rqdppqpd
                      rpqdqrpd
                      rppqdrpd
                      """}
                   ],
                   top: """
                   dqpqqpqd
                   qhhhhhhq
                   phmmmmhp
                   qhmhhmhq
                   qhmhnmhq
                   phmmmmhp
                   qhhhhhhq
                   dqpqqpqd
                   """
                 }
               },
               override: true
  end

  defblock MantleOakLeaves do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:leaves"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {26, 38, 20},
                     u: {164, 188, 88},
                     t: {128, 158, 66},
                     v: {92, 124, 50},
                     h: {118, 148, 62},
                     a: {92, 124, 50},
                     b: {68, 98, 42},
                     c: {72, 102, 43},
                     i: {56, 84, 38},
                     e: {44, 68, 33},
                     n: {36, 54, 28},
                     k: {108, 72, 40},
                     y: {204, 150, 74}
                   },
                   drawing: """
                   ......oooo......
                   ....oottuuoo....
                   ..oontuutvntoo..
                   ovtnvttvvntuutno
                   oatutnnvntuttvco
                   ohhauutvntttvcio
                   ohhhavtvnvtnciio
                   oahhanbhnccnicco
                   onaanhhaciinccio
                   okkbnhhaiincccio
                   oyykkahbnnccciio
                   onnyybnnccniinno
                   .oohannhccinioo.
                   ...oohhaciioo...
                   .....oobeoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     l: {124, 152, 66},
                     g: {92, 124, 50},
                     s: {66, 96, 42},
                     k: {42, 64, 32},
                     c: {104, 70, 40},
                     y: {190, 138, 70}
                   },
                   # Broad round lobes with dark gaps between them.
                   side: [
                     {8,
                      """
                      gllgskgl
                      lllggkll
                      glggskgg
                      sggskllg
                      kskkllgs
                      gllkglgs
                      lllgkgsk
                      glggskkg
                      """},
                     {7,
                      """
                      skgglgsk
                      kglllggs
                      sgllggsk
                      kggggskg
                      gkssskgl
                      lgkkkgll
                      llgskggl
                      gggskkgs
                      """},
                     # A pair of acorns.
                     {1,
                      """
                      gllgskgl
                      lllggkll
                      glggskgg
                      sggskccg
                      ksccsyyg
                      glyykygs
                      lllgkgsk
                      glggskkg
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock MantleOakRoot do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:root"]}

    capability %Geometry{
      shape: %Connecting{holds: ["wyram:log", "wyram:root", "wyram:soil", "wyram:bone"]}
    }

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {32, 23, 20},
                     h: {226, 174, 96},
                     n: {182, 122, 58},
                     r: {136, 98, 64},
                     p: {108, 76, 50},
                     q: {80, 54, 38},
                     d: {48, 35, 29}
                   },
                   drawing: """
                   ................
                   ....ooooo.......
                   ...ohhnhho......
                   ...orhhhqo......
                   ...orpqpdo......
                   ...orpqpdoo.....
                   ..orrpqppqdo....
                   ..orpqdrppqdoo..
                   .orrpdodrrpqqdo.
                   .orpqdoodrrppqdo
                   orrpdo..oddrpqdo
                   orpqdo...oodrpdo
                   orpdo......orpdo
                   oqqdo......oqddo
                   .ooo........ooo.
                   ................
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     r: {122, 89, 60},
                     p: {97, 69, 48},
                     q: {72, 50, 36},
                     d: {47, 35, 29}
                   },
                   side: [
                     {3,
                      """
                      pprrppqq
                      qqppprrp
                      dqqqpppr
                      ppdddqqp
                      rrpppdqq
                      qpprrppd
                      dqqpprrp
                      ppddqqpp
                      """},
                     {2,
                      """
                      qpppqddq
                      pprrppqd
                      rrppprpp
                      ppqdqppr
                      qddqpqqp
                      dqpprpdd
                      pprrppqq
                      prppqqpp
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock MantleOakBranch do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:branch"]}
    capability %Geometry{shape: %Connecting{holds: ["wyram:log", "wyram:branch", "wyram:leaves"]}}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {36, 26, 21},
                     h: {226, 174, 96},
                     n: {182, 122, 58},
                     r: {152, 114, 74},
                     p: {121, 88, 57},
                     q: {88, 65, 47},
                     d: {60, 44, 34}
                   },
                   # The low elbow of an open-grown oak.
                   drawing: """
                   ................
                   ..........ooo...
                   .........orpdo..
                   .........orpdo..
                   ....oo...orpdo..
                   ...orpo..orpdo..
                   ...orpdo.orpdo..
                   ....orpdoorpdo..
                   ooo..orpdrppdo..
                   ohhoooorrppqdo..
                   ohnrrrrrppqddo..
                   onhppppppqddo...
                   ohhqqqqqqddo....
                   oooddddddoo.....
                   ...oooooo.......
                   ................
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     r: {143, 107, 69},
                     p: {117, 84, 54},
                     q: {86, 64, 46},
                     d: {60, 44, 34},
                     h: {204, 152, 82}
                   },
                   side: [
                     {7,
                      """
                      prrppqpp
                      pprrpppq
                      qpppprrp
                      qqpprrpp
                      ppqqpppr
                      rrppqqpp
                      prrpppqd
                      qpprrppp
                      """},
                     # The scar of a lost twig.
                     {1,
                      """
                      prrppqpp
                      pprrpppq
                      qppqqrrp
                      qqqhhdpp
                      ppqhhdpr
                      rrpddqpp
                      prrpppqd
                      qpprrppp
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock ForestLoam do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {24, 17, 15},
                     u: {120, 92, 70},
                     t: {92, 68, 52},
                     v: {66, 48, 38},
                     l: {156, 102, 50},
                     m: {104, 67, 36},
                     h: {88, 66, 51},
                     a: {68, 49, 39},
                     b: {48, 35, 29},
                     c: {52, 38, 31},
                     j: {66, 49, 39},
                     e: {36, 26, 23}
                   },
                   drawing: """
                   ......oooo......
                   ....oottvtoo....
                   ..oottuttlttoo..
                   ottvttttllttvtto
                   oattutvttttuttco
                   oabatttuttvtccjo
                   oahaabattcjcceco
                   oaabaaahccceccco
                   ollaahaacjccccjo
                   oalabaaaccccmcco
                   oaaaaahbcecmmcco
                   obahaaaacccccceo
                   .ooabaahcjcccoo.
                   ...ooaabcceoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     l: {70, 51, 40},
                     d: {55, 40, 33},
                     e: {40, 29, 25},
                     m: {92, 69, 53},
                     r: {128, 82, 42},
                     w: {150, 128, 100}
                   },
                   side: [
                     {6,
                      """
                      lldllmll
                      dlllldel
                      llmlllld
                      ledllmll
                      llllddll
                      mlldllle
                      llelllml
                      dlllmlld
                      """},
                     {5,
                      """
                      lmlldlll
                      llllemld
                      dllmllll
                      lldlllde
                      elllmlll
                      llmdlllm
                      ldllleld
                      lllmllll
                      """},
                     # Leaves that are still turning to soil.
                     {2,
                      """
                      lldllmll
                      drrlldel
                      llrlllld
                      ledllmll
                      llllddrl
                      mlldlrrl
                      llellllm
                      dlllmlld
                      """},
                     # Fine pale roots.
                     {1,
                      """
                      lwdllmll
                      dlwlldel
                      llwwllld
                      ledlwmll
                      llllwwll
                      mlldllwe
                      llelllwl
                      dlllmlwd
                      """}
                   ]
                 }
               },
               override: true
  end

  # Roots grip it as they grip every other ground, so it carries the tag of soil too.
  defblock Granite do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {58, 52, 54},
                     t: {212, 203, 196},
                     u: {240, 235, 228},
                     v: {176, 169, 166},
                     p: {228, 192, 176},
                     k: {108, 103, 106},
                     h: {214, 207, 200},
                     a: {180, 170, 164},
                     b: {150, 142, 140},
                     q: {198, 162, 148},
                     c: {146, 137, 134},
                     i: {174, 166, 161},
                     e: {116, 109, 109},
                     r: {164, 131, 121},
                     n: {78, 74, 79}
                   },
                   drawing: """
                   ......oooo......
                   ....oottutoo....
                   ..oottkttpttoo..
                   otutttvttttkttuo
                   oattppttkttuttco
                   oaabtttuttttrcco
                   oahaanattcccnceo
                   oaaaqqaacicccrco
                   onbaaqahcccnccco
                   oaaahaaacrrccico
                   oaqaanbaccrccceo
                   ohaaaaaacnccicco
                   .ooabaqacccecoo.
                   ...oohaacicoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     b: {186, 176, 170},
                     p: {208, 172, 157},
                     w: {226, 220, 212},
                     g: {154, 147, 146},
                     k: {88, 84, 89},
                     c: {122, 114, 113}
                   },
                   side: [
                     {6,
                      """
                      bbwbbgbb
                      pbbbkbbw
                      bbgbbbpp
                      bkkbwbbb
                      bbbbbbgb
                      wbpbbkbb
                      bbppbbbg
                      gbbbwbbb
                      """},
                     {6,
                      """
                      bgbbbwwb
                      bbbkbbbb
                      ppbbbgbk
                      bpbwbbbb
                      bbbbbkbp
                      gbkbbbpb
                      bbbbgbbb
                      wbbpbbkb
                      """},
                     # One large pink crystal.
                     {3,
                      """
                      bbwbbgbb
                      bppbkbbw
                      bpppbbbb
                      bbppwbgb
                      gbbbbbbb
                      bkbbbwpb
                      bbgbbbkb
                      wbbbgbbb
                      """},
                     # Cracked.
                     {1,
                      """
                      bbcbbgbb
                      pbccbbbw
                      bbgcbbpp
                      bkbbccbb
                      wbbbbcgb
                      bbpbkbcc
                      bbppbbbc
                      gbbbwbbc
                      """}
                   ]
                 }
               },
               override: true
  end
end
