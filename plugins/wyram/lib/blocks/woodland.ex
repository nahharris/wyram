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
                   upright: true,
                   palette: %{
                     r: {130, 94, 62},
                     p: {105, 74, 49},
                     q: {78, 53, 37},
                     d: {48, 35, 29}
                   },
                   # The long furrows flare towards the ground.
                   side: [
                     {3,
                      """
                      rppqdrpd
                      rpqddrpq
                      ppqdrppq
                      pqdrppqd
                      qdrrppqd
                      drpppqdr
                      rppqqdrp
                      rppqdrpd
                      """},
                     {2,
                      """
                      rppqdrpd
                      rpqddrpd
                      rpqdrpqd
                      ppdrppdq
                      qdrprpqd
                      drppdqpp
                      rpqqdrpd
                      rppqdrpd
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
                     o: {62, 64, 70},
                     t: {186, 187, 189},
                     u: {196, 196, 196},
                     v: {176, 178, 181},
                     p: {190, 184, 179},
                     h: {164, 165, 168},
                     a: {156, 157, 161},
                     b: {147, 149, 154},
                     q: {161, 155, 151},
                     s: {138, 140, 146},
                     i: {135, 137, 142},
                     c: {127, 129, 135},
                     e: {119, 121, 128},
                     r: {132, 127, 125},
                     n: {111, 113, 120}
                   },
                   drawing: """
                   ......oooo......
                   ....ootvtuoo....
                   ..oottuttvttoo..
                   otvttpttuttvttuo
                   oattvtttvttpttco
                   oabahttuttvtcico
                   ohaabahttcicceco
                   oaqahaabicecicco
                   obaaabahcciccrco
                   oahabaaaceciccio
                   oaabahsaccnceico
                   ohaasabaicccnnco
                   .oobaahacicecoo.
                   ...ooabhcicoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     b: {160, 161, 164},
                     l: {169, 170, 172},
                     w: {178, 178, 177},
                     g: {151, 153, 158},
                     d: {143, 145, 151},
                     p: {168, 161, 156},
                     s: {137, 139, 146}
                   },
                   # Fine crystals of nearly one tone, so that no pixel repeats as a dot.
                   side: [
                     {6,
                      """
                      bglbgbbl
                      lbbdblgb
                      gblbgbpb
                      bgbwbgbd
                      pbgbblbg
                      bldbgbgl
                      gbbpblbb
                      blgbdbgb
                      """},
                     {5,
                      """
                      gblbbgbp
                      bbgblbdb
                      ldbgbbgl
                      bglbpbbg
                      gbbdbglb
                      bpbgwbgb
                      lbgblbbd
                      bgbbgblb
                      """},
                     # A few warmer grains of feldspar.
                     {3,
                      """
                      blgbbdbg
                      gbbplbgb
                      bgpbbgbl
                      lbbgbwbg
                      bdlbgbpb
                      gbbgbpbl
                      blgblbgb
                      bbdbgbbg
                      """},
                     # Seams of darker mineral that close again within the block.
                     {1,
                      """
                      bglbgbbl
                      lbbgblgb
                      gdgbgbpb
                      blsdlbgb
                      pblgsdbg
                      bgbblsgl
                      gbbpblgb
                      blgbgbgb
                      """},
                     {1,
                      """
                      gblbbgbp
                      bbgblbgb
                      lbbgbdgl
                      bgbldslg
                      gbgdsgbb
                      bpdglbgb
                      lbgblbbg
                      bgbbgblb
                      """}
                   ]
                 }
               },
               override: true
  end
end
