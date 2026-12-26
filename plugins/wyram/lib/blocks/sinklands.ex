defmodule Wyram.Blocks.Sinklands do
  @moduledoc """
  Soluble beds, spring deposits, ferns and the well fig of the Sinklands.
  """
  use Wyram.Plugin.Catalog, kind: :block
  import Wyram.Blocks.WoodlandTrees.Parts

  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Collision, Geometry, Material, Surface, Tags}
  alias Wyram.Shape.GroundCover

  # The two pale cords meet the roots at the same places on every drawing.
  trunk(WellFigLog, WellFigBark,
    palette: %{
      o: {55, 39, 33},
      l: {218, 194, 157},
      p: {199, 171, 132},
      r: {175, 140, 105},
      d: {146, 111, 84},
      L: {189, 159, 125},
      P: {158, 125, 95},
      R: {132, 95, 71},
      D: {84, 56, 45},
      h: {255, 239, 201},
      m: {230, 199, 149},
      n: {154, 99, 64}
    },
    log: """
    ......oooo......
    ....oopllpoo....
    ..ooplhhhhlpoo..
    olphhmnmmnmhhplo
    ophmnhhnnhhnmhPo
    orplhmnhhnmhLPDo
    odrplphmmhPLPRDo
    olpdrplpLLPRDLPo
    olprdlprLPRDLPDo
    oprdlpprPRDLPRDo
    ordlpprdRDLPRDLo
    odlpprdlDLPRDLPo
    .oolprdlLPRDLoo.
    ...oordlPRDoo...
    .....oolPoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oolprdoo....
    ..oolprdlplroo..
    olprdlpplrdlpplo
    oplprdlprdlprlPo
    orplpprddlpplRDo
    odrplplprdlLPRDo
    olpdrplpLLPRDLPo
    olprdlprLPRDLPDo
    oprdlpprPRDLPRDo
    ordlpprdRDLPRDLo
    odlpprdlDLPRDLPo
    .oolprdlLPRDLoo.
    ...oordlPRDoo...
    .....oolPoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       lprdlppr
       lprdlppr
       prdlpprd
       prdlprdl
       rdlpprdl
       dlpprdlp
       dlprdlpp
       lprdlppr
       """},
      {5,
       """
       lprdlppr
       lprdlppr
       plrdlppr
       plprdplr
       plpprdrl
       lprdlppr
       lprdlppr
       lprdlppr
       """},
      # A former aerial root has fused to the bole.
      {2,
       """
       lprdlppr
       lprdlppr
       prdlprdl
       prdprrdl
       prdldrdl
       lprddrlp
       lprdlppr
       lprdlppr
       """}
    ],
    top: """
    rplrdlpr
    phhmnmhl
    lmnnhnmp
    rnhhnhhr
    phhnhhnr
    lmnhnnmp
    phmnmhhl
    rlprdlpr
    """
  )

  root(WellFigRoot,
    palette: %{
      o: {55, 39, 33},
      l: {218, 194, 157},
      p: {199, 171, 132},
      r: {175, 140, 105},
      d: {146, 111, 84},
      h: {255, 239, 201},
      m: {230, 199, 149}
    },
    icon: """
    ................
    .....oooooo.....
    ....ohhmmhho....
    ....olphhpro....
    ....olprdlro....
    ...olprdlpro....
    ...olrdolpro....
    ..olpro.olpro...
    ..olpro.olpro...
    ..olpro.oprdo...
    .olpro..olpooro.
    .olpro..olpo.ro.
    .oprdo..opro.ro.
    olprro.olprdooo.
    oooooo.oooooo...
    ................
    """,
    side: [
      {7,
       """
       lprdlppr
       lprdlppr
       lprdlprr
       lprdlppr
       prdlpprd
       prdlpprd
       lprdlppr
       lprdlppr
       """},
      {4,
       """
       lprdlppr
       prdlpprd
       prdlprdl
       rdlpprdl
       rdlpprdl
       dlpprdlp
       dlprdlpp
       lprdlppr
       """}
    ]
  )

  branch(WellFigBranch,
    palette: %{
      o: {55, 39, 33},
      l: {218, 194, 157},
      p: {199, 171, 132},
      r: {175, 140, 105},
      d: {146, 111, 84},
      h: {255, 239, 201},
      m: {230, 199, 149}
    },
    icon: """
    ................
    ......ooo.......
    .....olproooooo.
    ..o..oplllllppro
    .oloooplrrdoodo.
    .oplllpdoo.p.o..
    ..orrprro..r.p..
    ....olpro..r.r..
    ....oppro....d..
    ...olpro........
    ...oppro........
    ..olpro.........
    ..opro..........
    .ohmmo..........
    ..ooo...........
    ................
    """,
    side: [
      {7,
       """
       plprrdlp
       lprrdlpp
       prrdlprr
       rrdlprdl
       rdlpprlp
       dlppprpr
       lpprdlpr
       pprdlprr
       """},
      {2,
       """
       plprrdlp
       lprrdlpp
       prrddprr
       rrdhmdpl
       rdlhhrrp
       dlprrdpr
       lpprdlpr
       pprdlprr
       """}
    ]
  )

  leaves(WellFigLeaves,
    palette: %{
      o: {16, 34, 35},
      k: {33, 77, 55},
      s: {46, 97, 62},
      g: {64, 118, 68},
      l: {91, 139, 73},
      h: {125, 164, 82},
      f: {147, 63, 86},
      a: {226, 139, 100}
    },
    icon: """
    ......oooo......
    ....ooglhgoo....
    ..oolggllgkloo..
    olhggssglgklhlgo
    oglgsksklskglgso
    osgsklggksgggsko
    okkglhggskgskkso
    oglgsgsskgsskgao
    olgskkskgskskafo
    ogskgllskksgskko
    oskaaggsksgsskso
    okffosgkgsskkgso
    .ookkssgkskssoo.
    ...oogsskksoo...
    .....ooksoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       kgglskkg
       glhgsskl
       glgssksg
       sgskkglg
       kkskglhg
       glgkglgs
       lgsssgsk
       gskgkkss
       """},
      {5,
       """
       slgkksgs
       glgskglg
       lhgsglhs
       ggskglgs
       sskksgsk
       kglgkskg
       kglsskgl
       sskskglg
       """},
      {2,
       """
       kgglskkg
       glhgsskl
       glgssksg
       sgskkglg
       kkakglhg
       kafaklgs
       kfkfsgsk
       gskgkkss
       """}
    ]
  )

  defblock WellFigFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {83, 110, 75},
      icon: %Icon{
        palette: %{
          k: {22, 55, 48},
          s: {30, 81, 62},
          g: {55, 111, 70},
          l: {102, 146, 77},
          p: {210, 181, 139},
          d: {110, 75, 55},
          f: {147, 63, 86},
          a: {226, 139, 100}
        },
        drawing: """
        ...p...d....p...
        .glpd..p..glpd..
        gglpgl.pgglgpd..
        gssplggpssggpgg.
        sk.dggspksk.pssg
        ...psk.d.a..p.kk
        ...p...p.affp...
        ...d...p..f.d...
        ..pd...d....p...
        ..p.d..p....p...
        ..p....p....d...
        ..d....d...p....
        ..p........d....
        ..p.............
        ..d.............
        ................
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          k: {33, 77, 55},
          s: {46, 97, 62},
          g: {64, 118, 68},
          l: {91, 139, 73},
          p: {210, 181, 139},
          d: {110, 75, 55},
          f: {147, 63, 86},
          a: {226, 139, 100}
        },
        side: [
          {6,
           """
           glpxpxpl
           lggxpglg
           sgpgpgps
           kxpsdkpx
           xxdxpxdx
           xxpxpxpx
           xxpxdxpx
           xxdxxxdx
           """},
          {5,
           """
           xxpxxxpx
           xlpglxpl
           lgdgglpg
           gspksgds
           kxpxxkpx
           xxpxxxdx
           xxdxxxxx
           xxpxxxxx
           """},
          {3,
           """
           xlpglxpg
           lgdgglps
           gspksgps
           kxpxakdx
           xxdaffpx
           xxpxfxdx
           xxpxxxxx
           xxdxxxxx
           """}
        ]
      }
    }
  end

  # Bright, fine chalk with a few cool chips and rare flint nodules.
  defblock Chalk do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {80, 83, 98},
                     w: {255, 253, 244},
                     h: {246, 244, 236},
                     p: {231, 231, 229},
                     c: {209, 214, 220},
                     s: {183, 190, 204},
                     d: {152, 159, 180},
                     f: {96, 103, 126}
                   },
                   drawing: """
                   ......oooo......
                   ....oowwwwoo....
                   ..oowwhhhwwwoo..
                   owwhhwwwwwhhhhwo
                   ophhwwwhhhhhhwco
                   oppphhhhhhhwccso
                   oppppphhhhcccsso
                   ohppphppcccsccso
                   opphpppcscsccsso
                   opcpppppcsddssco
                   oppppphpsdffdsso
                   ohppccppcsddssso
                   .ooppcpccsscdoo.
                   ...ooppcsdsoo...
                   .....oocsoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     w: {244, 243, 234},
                     p: {236, 235, 228},
                     c: {225, 226, 223},
                     s: {212, 216, 218},
                     d: {190, 197, 204},
                     f: {165, 172, 183}
                   },
                   side: [
                     {9,
                      """
                      pppwwppp
                      pppppppc
                      wpppcppp
                      pppccppp
                      pcpcppww
                      ppppppwp
                      wwwppppp
                      pppppcpp
                      """},
                     {5,
                      """
                      pppppppp
                      ppwwpcpp
                      pppppppw
                      ccpppppp
                      pcccsppp
                      wpppcscp
                      ppppwppc
                      ppwppppp
                      """},
                     {1,
                      """
                      ppwwpppp
                      pppppcpp
                      ppcppppp
                      pppcddcp
                      ppsdffcp
                      pppsscpp
                      pppppppw
                      wppwwppp
                      """}
                   ]
                 }
               },
               override: true
  end

  # Pale flat chips and occasional honey-colored pebbles in blue-gray grit.
  defblock LimestoneGravel do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {58, 60, 66},
                     w: {250, 244, 219},
                     p: {220, 213, 189},
                     g: {179, 178, 169},
                     s: {139, 145, 146},
                     k: {95, 102, 108},
                     h: {209, 163, 106},
                     d: {150, 109, 75}
                   },
                   drawing: """
                   ......oooo......
                   ....oowppwoo....
                   ..oowwgssgwhoo..
                   owpsgsshhkgpwwpo
                   ogkhpwwgskwwpgso
                   opssgppsgpssgkgo
                   ogwwgkwwgkpgskko
                   okppskggkggskgso
                   oghkkpksksskgpgo
                   opggppghksdgssko
                   oskkggkdskskggso
                   ogppkpskggskskko
                   .oosghsgsskpgoo.
                   ...oogkkgskoo...
                   .....ooskoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     w: {213, 206, 183},
                     p: {198, 191, 171},
                     g: {181, 176, 160},
                     s: {165, 163, 155},
                     k: {147, 149, 146},
                     h: {193, 161, 117}
                   },
                   side: [
                     {7,
                      """
                      kwwgsgpp
                      sppkkwws
                      gsksppgk
                      pwpgkksp
                      ggskwgsg
                      ksgppksw
                      pwkskgpp
                      ggkwwgks
                      """},
                     {5,
                      """
                      pskppkwp
                      gwpgssgs
                      kpgskpwg
                      sgksppgs
                      wpwkkgkp
                      ppgsgwwg
                      gkswpggk
                      swpgkskg
                      """},
                     {3,
                      """
                      ghkgwwpg
                      skwpppsk
                      wgsgkkhh
                      ppkhgsks
                      gkskswpg
                      kwwsgpgk
                      shpskksw
                      pgkswpgp
                      """}
                   ]
                 }
               },
               override: true
  end

  # Scallops seen from above, folds of calcite down the face of the step.
  defblock Flowstone do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {91, 66, 56},
                     w: {255, 248, 215},
                     h: {247, 226, 182},
                     a: {230, 193, 143},
                     t: {206, 151, 104},
                     p: {190, 164, 133},
                     d: {147, 103, 79}
                   },
                   drawing: """
                   ......oooo......
                   ....oowwwwoo....
                   ..oowwaaaawwoo..
                   owwhaawwwwaahwwo
                   ohaawwhhhhwwaaho
                   oahhhhaaaahhhhpo
                   owhhaahwwhaahpto
                   ohwwwwaahhhppdto
                   oahhawhhppptddpo
                   othtahhaptdtdppo
                   oatdthtaptdtdpto
                   ohtdthtaptptdpto
                   .ootthaapptdtoo.
                   ...oohtaptpoo...
                   .....ooapoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     w: {252, 246, 217},
                     h: {242, 224, 187},
                     a: {228, 195, 153},
                     t: {202, 156, 116},
                     d: {165, 115, 88}
                   },
                   top: [
                     {6,
                      """
                      haahhaah
                      whhwwhhw
                      awwaawwa
                      taattaat
                      hhhhhhhh
                      wwhhhhww
                      aawwwwaa
                      hhaaaahh
                      """},
                     {4,
                      """
                      aahhhhaa
                      hhwwwwhh
                      hwaaaawh
                      wataataw
                      aahhhhaa
                      hhwwwwhh
                      wwaaaaww
                      aathhtaa
                      """}
                   ],
                   side: [
                     {6,
                      """
                      hatthhat
                      haathhat
                      whaahwah
                      hwhhhwha
                      ahwwwhha
                      athhhatd
                      hatthhat
                      hatthhat
                      """},
                     {5,
                      """
                      hatthhat
                      hatthhat
                      hatdahat
                      hatdahat
                      whaaahat
                      hwwhhaah
                      aahwwwwh
                      hatthhat
                      """}
                   ]
                 }
               },
               override: true
  end

  # Tiny blue-green fans along a spring. Gaps reveal the supporting rock.
  defblock SpringMoss do
    capability %Geometry{shape: %GroundCover{}}
    capability %Collision{shape: :none}
    capability %Surface{hooks: false}

    capability %Material{
      color: {67, 145, 118},
      icon: %Icon{
        palette: %{
          o: {21, 54, 52},
          s: {35, 93, 83},
          g: {54, 136, 111},
          l: {110, 182, 134},
          h: {182, 217, 145},
          w: {212, 246, 237}
        },
        drawing: """
        ................
        ................
        ................
        ........lhh.....
        ....h..hllgo....
        ...hlg.lggs.hlh.
        ..llggogssohlggo
        .hggsowhlloggsso
        hlsgohllggsoghho
        lggoolgggsohlgso
        .sso.gsssoogsoo.
        ...hlooollgo....
        ..hllgogsoo.....
        ..oggooo........
        ...oo...........
        ................
        """
      },
      texture: %Texture{
        palette: %{
          x: {255, 0, 255},
          s: {51, 109, 83},
          g: {75, 140, 103},
          l: {116, 170, 117},
          h: {160, 196, 138},
          w: {199, 225, 197}
        },
        side: [
          {6,
           """
           xxlxxxhx
           xhlgxhll
           llggxggs
           ggssxsxx
           xssxhlgx
           xlhllggs
           xggsgssx
           xxssxxxx
           """},
          {5,
           """
           xxxhlgxx
           xxlggsxx
           lxgssxlh
           gsxxxglg
           sxxhxgsx
           xxhllsxx
           xlggsxhl
           xxssxxgs
           """},
          {2,
           """
           xhgxxxlh
           hlgsxllg
           lgsxxggs
           gsxwhssx
           xxlggsxx
           hlgssxlh
           lgsxxllg
           ssxxxgsx
           """}
        ]
      }
    }
  end

  # A bright, rolled heart inside a cup of broad, undivided fronds.
  defblock BirdsNestFern do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {102, 154, 61},
      icon: %Icon{
        palette: %{
          k: {28, 67, 46},
          s: {51, 103, 50},
          g: {94, 148, 53},
          l: {153, 190, 64},
          h: {202, 219, 100},
          c: {225, 164, 79},
          d: {111, 69, 40}
        },
        drawing: """
        ................
        ......hl........
        ..lh..glg..hl...
        ..glg.glg.glg...
        ...glgslg.glk.hl
        lh.gllslkglk.lgk
        glg.slgsglg.glk.
        .slg.glhhl.glg..
        .gllg.shcsglg.hl
        lgsllg.cdsls.lgk
        .glgslgddsgglgk.
        ..sglgskksglgs..
        ...ksglgsggsk...
        .....kssgsk.....
        .......kk.......
        ................
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          k: {28, 67, 46},
          s: {51, 103, 50},
          g: {94, 148, 53},
          l: {153, 190, 64},
          h: {202, 219, 100},
          c: {225, 164, 79},
          d: {111, 69, 40}
        },
        side: [
          {7,
           """
           xxxhxxxx
           xlxlgxlx
           xglsglgx
           hslhhlxh
           lgscdglg
           xglskgsx
           xxsggsxx
           xxxkkxxx
           """},
          {5,
           """
           xxxxxxxx
           xxhxxhlx
           hxglxlgx
           lgslglxh
           xglhcxlg
           llgsdgls
           xssggskx
           xxxkkxxx
           """},
          {3,
           """
           xxlhxxxx
           xxlglxhl
           lxglsglg
           glslhlkx
           xlgcgslh
           lxsdglgs
           xglgsksx
           xxkskxxx
           """}
        ]
      }
    }
  end

  # The same umbrella of divided fronds grows on the high paths of Boughlands.
  defblock TreeFern do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {73, 129, 71},
      icon: %Icon{
        palette: %{
          k: {22, 57, 44},
          s: {39, 94, 57},
          g: {73, 138, 73},
          l: {137, 186, 85},
          h: {203, 220, 113},
          t: {154, 108, 62},
          d: {85, 55, 43}
        },
        drawing: """
        ....h.l..l.h....
        ..hlglgllglglh..
        .lg.gsgllgsg.gl.
        gs.s.ksggsk.s.sg
        .hllgl.td.lgllh.
        lglgggltdlggglgl
        g.sg.sgtggs.gs.g
        .sk.ksgtdgsk.ks.
        ....s.gdtg.s....
        ......stds......
        .......dt.......
        .......td.......
        .......dt.......
        ......dtdt......
        ......kddk......
        ................
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          k: {22, 57, 44},
          s: {39, 94, 57},
          g: {73, 138, 73},
          l: {137, 186, 85},
          h: {203, 220, 113},
          t: {154, 108, 62},
          d: {85, 55, 43}
        },
        side: [
          {7,
           """
           xhlxxlhx
           lgsggsgl
           sxgtdgxs
           lgltdlgl
           sxgdtgxs
           xxstdsxx
           xxxdtxxx
           xxktdkxx
           """},
          {5,
           """
           xxhlxlhx
           xlgsggsg
           gsxgtgxs
           xhlgdlhx
           lgsgtglg
           sxstdsxs
           xxxdtxxx
           xxxktdxx
           """},
          {2,
           """
           hglxxhlx
           gsglxlgl
           sxlgtgsx
           xlgtgllg
           lgstsgxs
           sxkdtxxx
           xxxtdxxx
           xxkdtkxx
           """}
        ]
      }
    }
  end
end
