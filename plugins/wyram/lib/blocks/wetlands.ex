defmodule Wyram.Blocks.Wetlands do
  @moduledoc """
  Knee cypress and the plants of the wet hollows. The fen mat is a whole block
  of interwoven roots with a living top. Its cut edge shows the strands below.
  """
  use Wyram.Plugin.Catalog, kind: :block
  import Wyram.Blocks.WoodlandTrees.Parts
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Material, Surface, Tags}

  # Long cinnamon ribbons. The peach sapwood surrounds a small red heart.
  trunk(KneeCypressLog, KneeCypressBark,
    palette: %{
      o: {44, 24, 27},
      l: {196, 112, 77},
      r: {152, 77, 53},
      p: {115, 56, 46},
      k: {76, 41, 38},
      L: {150, 80, 61},
      R: {112, 56, 46},
      P: {85, 42, 39},
      K: {57, 31, 32},
      h: {248, 202, 150},
      m: {226, 152, 105},
      n: {185, 91, 65}
    },
    log: """
    ......oooo......
    ....ooprrkoo....
    ..oorlhhhhproo..
    okrhhmmmmmmhhrko
    orhmhhhnnhhhmhRo
    olrphhmmmmhhPLRo
    orpkrlphhrRPKRPo
    orpklrprRPLPKRPo
    okplrrpkRPRKPRLo
    oklrrpkrRPRKPPLo
    orlrppkrRLPRKPRo
    orlrpkprRLPKPRRo
    .oorpkrrRPPKPoo.
    ...ooklrRPRoo...
    .....oorRoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....ooplrpoo....
    ..oorpkrlrproo..
    oprlrrkprrlprkpo
    okplrrplrpkrlrRo
    orpkprrlrprkRPLo
    olrkrprkpLRRKPRo
    orrklprpRLPRKPRo
    orrplkrpRLPRKPRo
    orplrkrpRPRKPRLo
    orplrprkRPPKPRLo
    okrprplkRPRPKRRo
    .oorpklrRPRKPoo.
    ...ooklrRPRoo...
    .....oorRoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       rpkrlprk
       rpkrlppk
       rpklrppk
       plkrprkr
       plprprkr
       klrrpkpr
       rpkrrprk
       rpkrlprk
       """},
      {6,
       """
       rpkrlprk
       rrkrlpkk
       lrprrklr
       lrprpklr
       rrkpklrp
       rpkprlrp
       rpkrlppk
       rpkrlprk
       """},
      {2,
       """
       rpkrlprk
       rpkrrprk
       rprlrlpk
       rklpkplk
       rklpkprk
       rpkrlpkk
       rpkrppkr
       rpkrlprk
       """}
    ],
    top: """
    prklrrkp
    rhhhhhhr
    khmmmmhl
    rhmnnmhk
    lhmnmhhr
    phmmhmmr
    rhhhhhhp
    kprrklrk
    """
  )

  # Flat combs of needles. New tips are light against the blue-green undersides.
  leaves(KneeCypressLeaves,
    palette: %{
      o: {25, 50, 43},
      s: {37, 76, 66},
      g: {53, 103, 83},
      l: {85, 139, 100},
      h: {148, 180, 104},
      c: {172, 119, 65},
      k: {100, 69, 47}
    },
    icon: """
    ......oooo......
    ....oohlhloo....
    ..oohglhlglhoo..
    olhlglglhlglglho
    oghlgllglgllglso
    olglglhglhglgsgo
    osglglglgsgsglso
    olsglglgsllgsgso
    oglsghlgsglgssgo
    olgsglglssgsglso
    oglgsglgsgslgsso
    osgslgsgssgsccgo
    .ooslglgsgsskoo.
    ...oogsgssgoo...
    .....oosgoo.....
    .......oo.......
    """,
    side: [
      {7,
       """
       sglsglgs
       glgllgsg
       lgllgsgl
       gllgsglg
       glgsglsg
       lgsglgls
       sglglgsg
       glgsgsgl
       """},
      {6,
       """
       glggslsg
       sglhlgsl
       gsglgllg
       lgshlgsg
       glgsglgl
       sglgsglg
       lsglgsgl
       glsslgsg
       """},
      {2,
       """
       lgsghlgs
       glglgsgl
       sglgsccg
       glgsgckl
       lgsglggs
       gslglgsg
       sglgsglg
       glgsgsgl
       """}
    ]
  )

  # A blunt knee above a spreading foot. The flutes meet the log at either end.
  root(KneeCypressRoot,
    palette: %{
      o: {44, 24, 27},
      l: {196, 112, 77},
      r: {152, 77, 53},
      p: {115, 56, 46},
      k: {76, 41, 38},
      h: {248, 202, 150},
      m: {226, 152, 105}
    },
    icon: """
    ................
    .....oooo.......
    ....ohmmlo......
    ....ollrpo......
    ....olrkpo......
    ....orlrpo......
    ...oplrkro......
    ...orrrkpo..oo..
    ...olrpkpo.ohlo.
    ..olrprkrpoorpo.
    ..orpkrplrprkro.
    .olpkoorkrlrppo.
    .orko..opprkpko.
    olrko...ookkkoo.
    .ooo......ooo...
    ................
    """,
    side: [
      {7,
       """
       rpkrlprk
       rpklrprk
       rplrpkpr
       klrrpkrr
       plrpkprl
       rrkprklr
       rpkrrppk
       rpkrlprk
       """},
      {5,
       """
       rpkrlprk
       rpkrrplk
       rklrrplk
       rklrpkpr
       plrkkprr
       prkrprlp
       rrkrllpk
       rpkrlprk
       """}
    ]
  )

  branch(KneeCypressBranch,
    palette: %{
      o: {44, 24, 27},
      l: {196, 112, 77},
      r: {152, 77, 53},
      p: {115, 56, 46},
      k: {76, 41, 38},
      h: {248, 202, 150},
      m: {226, 152, 105}
    },
    icon: """
    .............oo.
    ............ohmo
    .........oo.olpo
    ........ohmolpo.
    ........orropro.
    ..oo....olrrpo..
    .ohmo..olrppooo.
    ..olpo.orpprlhmo
    ...orrorrkpoooo.
    ....olrrpo......
    .....olrpo......
    .....olrpo......
    .....orpko......
    ....ohmmpo......
    .....oooo.......
    ................
    """,
    side: [
      {7,
       """
       lrpkrrpk
       rpkprplr
       rprrlprk
       pkrlrkrp
       klrrpkpr
       rlprprkp
       rpkrlprk
       rpkrrklr
       """},
      {3,
       """
       lrpkrrpk
       rpkrlprp
       rlrmpklr
       plmhmpkr
       rprmrprk
       rrkplrpk
       rpkrlrkp
       rpkrrklr
       """}
    ]
  )

  defblock KneeCypressFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {65, 120, 89},
      icon: %Icon{
        palette: %{
          s: {37, 76, 66},
          g: {53, 103, 83},
          l: {85, 139, 100},
          h: {148, 180, 104},
          t: {115, 56, 46},
          c: {172, 119, 65},
          k: {100, 69, 47}
        },
        drawing: """
        ....h.......h...
        ..h.l.h...h.l.h.
        ..glglg...glglg.
        .h.glg.h.h.glg..
        .gl.g.lg.gl.g.l.
        ..glglg...glglg.
        .g.sgsg..g.sgsg.
        .lg.g.gl.lg.g.gl
        ..sgggs...sgggs.
        .l.sgsg..l.sgs..
        .gl.g.gg.gl.g.g.
        ..sgtgs...sgtgs.
        ...gtg.....gtg..
        ....tttttttt....
        .tttt..cc.......
        .......kk.......
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {37, 76, 66},
          g: {53, 103, 83},
          l: {85, 139, 100},
          h: {148, 180, 104},
          t: {115, 56, 46},
          c: {172, 119, 65},
          k: {100, 69, 47}
        },
        side: [
          {7,
           """
           xxxhxxxx
           xhxgxhxx
           xxlgxxxx
           xgxglgxx
           xxsgxxgx
           xlxglgxx
           xxsgxxxx
           xxxttttt
           """},
          {6,
           """
           xxhxxxhx
           hlglxlgl
           xxgxhxgx
           xlgllglg
           xxgxxsgx
           xsggxxsx
           xxtxtttx
           tttttxxx
           """},
          {2,
           """
           xhxxxxxx
           lglxhlxh
           xgxxxlgl
           lglxgxgx
           xgxglgsx
           xttttttx
           ttxxccxx
           xxxxkkxx
           """}
        ]
      }
    }
  end

  # A whole cushion of living roots. A little spring on top, firm sides.
  defblock FenMat do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}
    capability %Surface{bounciness: %{top: 0.10}}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {35, 38, 29},
                     h: {203, 207, 110},
                     l: {157, 182, 86},
                     g: {110, 150, 74},
                     s: {77, 111, 62},
                     k: {49, 78, 53},
                     j: {177, 137, 79},
                     b: {126, 94, 60},
                     p: {81, 54, 42},
                     d: {48, 33, 32}
                   },
                   drawing: """
                   ......oooo......
                   ....oolghloo....
                   ..ooghllglghoo..
                   olghlgghllgghllo
                   oglhllgllghllgso
                   ogsggllghllgssko
                   osglsgglggsskppo
                   ojssggsgskkbppdo
                   objbssjsppbpbppo
                   opbjbbbjbbpdppbo
                   obppjbpjpdppbpdo
                   opbbbppbpbbpddpo
                   .oopbbppppbddoo.
                   ...ooppbppdoo...
                   .....oopdoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     h: {188, 198, 100},
                     l: {150, 174, 82},
                     g: {112, 147, 69},
                     s: {78, 111, 62},
                     k: {54, 77, 48},
                     j: {166, 128, 75},
                     b: {126, 94, 60},
                     p: {81, 54, 42},
                     d: {48, 33, 32},
                     q: {64, 42, 37},
                     r: {102, 69, 49},
                     f: {137, 96, 58},
                     G: {102, 99, 58}
                   },
                   top: [
                     {7,
                      """
                      glgslglg
                      ghlgglgs
                      gglssglh
                      slggllgg
                      llghlsgl
                      sglglggs
                      ggslghlg
                      lhggglgs
                      """},
                     {5,
                      """
                      sslgglgj
                      llghlgsg
                      lggglsgl
                      ghllglgg
                      sgsggllh
                      glglhglg
                      hlglgsll
                      gsgllggg
                      """},
                     {2,
                      """
                      lglgghlg
                      gglhglgs
                      lhglsggg
                      glgsbkgl
                      ssgkpbsg
                      glgskgll
                      gllgslgh
                      hggllggg
                      """}
                   ],
                   # Root loops trail into the same peat as the bed below.
                   side: [
                     {7,
                      """
                      glgllghg
                      sglggsgl
                      kkssgskg
                      bjkssbjs
                      pbjbjbbj
                      rrppqqpp
                      qqrrpprr
                      ddqqqqdd
                      """},
                     {5,
                      """
                      lglgllgg
                      ggsglsgs
                      sksgssks
                      jbkksjbk
                      bpjjbbpj
                      rrpppqqp
                      qqpfrrpr
                      ddqqddqq
                      """},
                     {2,
                      """
                      ggllghll
                      gsgggsgs
                      sbsksgsk
                      kjsbbksb
                      bjbpbbjb
                      rrppqqpp
                      qqrrppqr
                      ddqqdqdd
                      """}
                   ],
                   bottom: [
                     {6,
                      """
                      ppqrpppr
                      rrffqqpr
                      qpGprfpr
                      prpqqppr
                      prrppqrq
                      qpfrrprp
                      qpqqprGp
                      prppqqpp
                      """},
                     {5,
                      """
                      pprrppqr
                      qrpppfpr
                      prGGqqfp
                      prpprqpp
                      rrqpprrp
                      fqprpfqq
                      qppqrppG
                      ppprpqGG
                      """}
                   ]
                 }
               },
               override: true
  end

  # Green spears and cream joints, easy to tell from the brown heads of Reed.
  defblock Cane do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {122, 155, 67},
      icon: %Icon{
        palette: %{
          s: {46, 85, 45},
          g: {76, 124, 59},
          l: {146, 180, 71},
          h: {204, 215, 104},
          j: {236, 203, 130},
          b: {161, 114, 65}
        },
        drawing: """
        .......hl......h
        ...h..hlg.....hl
        ...lh.hlg....hlg
        ....lhlg....hlg.
        .h..gljg...hlg..
        .lh..gjb..hlg...
        .glh.lgs.jjb..lh
        ..glhlgs.lgs.lg.
        l..gllgs.lgslg..
        .lh.sjjb.lggg...
        .glhslls.jjb..hl
        ..glslgs.lgs.hl.
        ...gglgs.lgslg..
        ..jbsggs.lgsg...
        ..gs.sgs.jbs....
        ..ss.sss.gss....
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {46, 85, 45},
          g: {76, 124, 59},
          l: {146, 180, 71},
          h: {204, 215, 104},
          j: {236, 203, 130},
          b: {161, 114, 65}
        },
        side: [
          {6,
           """
           xxxhxxxh
           hxlxxxlx
           xljxxlgx
           xxgxljxh
           hxglxglx
           xljhxgxg
           xxglljlx
           xxgsxgsx
           """},
          {5,
           """
           xhxxxhxx
           xlhxxlxh
           xjlxhlgx
           xgxlgjxx
           hglxxgxg
           xjbxxglx
           xlshxjbx
           xgsxsgsx
           """},
          {3,
           """
           xxxxhlxx
           xhxxlgxx
           xlhxjbxl
           xxlhgslx
           xxxllgxx
           hlxxjbxx
           xxgglsgx
           xxxsgsxx
           """}
        ]
      }
    }
  end

  defblock MarshMarigold do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {206, 158, 37},
      icon: %Icon{
        palette: %{
          s: {35, 84, 56},
          g: {64, 131, 74},
          l: {126, 174, 68},
          h: {255, 241, 119},
          y: {255, 196, 36},
          a: {218, 124, 23},
          b: {143, 73, 34}
        },
        drawing: """
        ..........hh....
        ........hyhyyh..
        ...hh...hyaayh..
        .hhyyh..yaaayy..
        .hyayy...yyay...
        .yaaby....ag....
        ..yay..g..g.....
        ...gs..lg.g..hl.
        .ll.g..lgg..llgl
        lglggg.sgg..lggg
        lgggsgg.sg..gggs
        .gssggg.sg.gsss.
        ....ssgggggg....
        .llggssggsgggll.
        ..gggsssgssggg..
        .....sssss......
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {35, 84, 56},
          g: {64, 131, 74},
          l: {126, 174, 68},
          h: {255, 241, 119},
          y: {255, 196, 36},
          a: {218, 124, 23}
        },
        side: [
          {6,
           """
           xxxxxxxx
           xxxxhyxx
           xhyxyayx
           yyaxxyxx
           xxgxsgxl
           llggsglg
           xgggggsx
           xxssgsxx
           """},
          {5,
           """
           xxxxxxxx
           xxxxxxxx
           xxxhhxxx
           xxhyayxx
           xxxayxll
           xllggxlg
           xgggggsx
           xxxsgsxx
           """},
          {3,
           """
           xxxxxxxx
           xhyxxxxx
           xyaxxxxh
           xxgxhyyy
           xxgxyaag
           xllggggx
           lggsggll
           xxsssggx
           """}
        ]
      }
    }
  end

  defblock Cottongrass do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {209, 211, 187},
      icon: %Icon{
        palette: %{
          s: {65, 88, 54},
          g: {112, 139, 69},
          l: {176, 181, 89},
          b: {165, 122, 66},
          w: {255, 253, 230},
          p: {222, 229, 218},
          v: {166, 176, 187}
        },
        drawing: """
        .......wwp......
        ......wwwwp.....
        ......wwppp.....
        ..ww..pwpvv.....
        .wwwp..pvp..ww..
        .wwpp...b..wwwp.
        .ppvv...l..wwpp.
        ..pv....l..ppvv.
        ...b....g...pb..
        ...l.l..g...l...
        .l..g.l.g..g..l.
        ..g.g.g.g..g.g..
        l..g.g.gg.g.g..l
        .ggg.sgsgsgg.gg.
        ...ggsgsssgsg...
        .....ssssss.....
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {65, 88, 54},
          g: {112, 139, 69},
          l: {176, 181, 89},
          b: {165, 122, 66},
          w: {255, 253, 230},
          p: {222, 229, 218},
          v: {166, 176, 187}
        },
        side: [
          {6,
           """
           xxxwwxxx
           xwxpvxxx
           wpvxbxww
           xblxlxpv
           xxgxgxbx
           lxgxggxl
           xggsgggx
           xxsssgxx
           """},
          {5,
           """
           xxxxxxxx
           xwwxxxxx
           xppxxwwx
           xxbxxpvx
           xxlxxbxl
           lxggxgxl
           xggsgsgx
           xxssgsxx
           """},
          {3,
           """
           xxxxwwxx
           xxxwwpxx
           xxxpvvxx
           xxxxbxxx
           xlxxlxxl
           xxgxgxgx
           lxxggsgx
           xxgsssxx
           """}
        ]
      }
    }
  end
end
