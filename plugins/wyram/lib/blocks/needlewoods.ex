defmodule Wyram.Blocks.Needlewoods do
  @moduledoc """
  Three conifers and the floor of the cold woods. White birch crosses over from
  Woodland and the same fibrous peat fills the hollows here and in Wetlands.
  """
  use Wyram.Plugin.Catalog, kind: :block
  import Wyram.Blocks.WoodlandTrees.Parts

  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Collision, Geometry, Material, Surface, Tags}
  alias Wyram.Shape.{GroundCover, Layer}

  # Small overlapping scales. The pale cut has close, even growth rings.
  trunk(BlackSpruceLog, BlackSpruceBark,
    palette: %{
      o: {27, 24, 29},
      r: {105, 94, 84},
      p: {86, 77, 72},
      q: {68, 63, 63},
      d: {51, 47, 51},
      R: {87, 77, 76},
      P: {62, 56, 60},
      Q: {44, 40, 46},
      D: {32, 29, 36},
      h: {247, 224, 179},
      m: {221, 187, 140},
      n: {187, 147, 101}
    },
    log: """
    ......oooo......
    ....oorrproo....
    ..oorphhhhproo..
    orpphhmmmmhhppro
    opphmmhnnhmmhpRo
    oqprhhmmmmhrRPPo
    oppqprphhpRPRPQo
    orpqdrpqRPQDPRPo
    oppdrppqPQQDRPPo
    oqdpppqdDRPPQQDo
    orppqdrpRPPQDRPo
    oppqdrpqPQDRPPQo
    .ooqrppqQDRPPoo.
    ...ooppqPRPoo...
    .....ooqQoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oorrproo....
    ..oorppqrprroo..
    orrpqdrppdrpppro
    oppqdrppqdrppqRo
    oqdrppqdrppqRPPo
    orpqqdrppqDRPPQo
    opqdrppqRPQDRPPo
    oqdrpppqPPQDRPPo
    orpppqqdQQDRPPQo
    oppqqdrpDRPPQQDo
    oqdrpppqRPQQDRPo
    .oorppqdPPQDRoo.
    ...oopdrQDRoo...
    .....ooqQoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       rpqdrppq
       ppqdrppq
       pqdrppqd
       qdrpppdr
       drppqqrp
       ppqqdrpp
       pqdrpppq
       rpqdrppq
       """},
      {5,
       """
       rpqdrppq
       ppqqdrpq
       ppqdrppq
       qdrpppqd
       drpppqdr
       rppqdrrp
       ppqdrppq
       rpqdrppq
       """},
      {2,
       """
       rpqdrppq
       ppqdrppq
       pqdrddqd
       qdrdqqdp
       rppdppdq
       ppqqddrp
       pqdrpppq
       rpqdrppq
       """}
    ],
    top: """
    qprpqrpq
    phhhhhhp
    rhmmmmhq
    phmhhmhp
    qhmhnmhr
    rhmmmmhp
    phhhhhhp
    qprpqrpq
    """
  )

  leaves(BlackSpruceLeaves,
    palette: %{
      o: {17, 41, 47},
      d: {31, 68, 69},
      s: {39, 84, 78},
      g: {49, 100, 89},
      l: {68, 119, 98},
      h: {93, 140, 112}
    },
    icon: """
    ......oooo......
    ....oohlhloo....
    ..oohlgghllgoo..
    ohlglglgslghllgo
    olglglgslglglgso
    oglglgslgsglgsdo
    olglgslgsgsgsdso
    ogsgslgsgdsdsgdo
    osdsdgsdsgsgdsdo
    oglglgsgsdsdsdso
    olglgsgsdsgsgsdo
    ogsgsgdsdsgsdsdo
    .oodsgsdsgdsdoo.
    ...oosdsdsdoo...
    .....oodsoo.....
    .......oo.......
    """,
    side: [
      {7,
       """
       glgsdsgl
       lglgsdgl
       glglgsdg
       sglglgsd
       dsgsgsgs
       gdsdsgsg
       lgdsdsds
       glgsdsgl
       """},
      {5,
       """
       gdsdsglg
       lgdsdsgl
       glgsdsgl
       lglgsdsg
       glglgsds
       sglglgsd
       dsgsgsgs
       gdsdsgsg
       """},
      {2,
       """
       lgsdsglg
       glgsdsgl
       lhlgsdsl
       glglgsdg
       sglglgsd
       dsgsgsgs
       gdsdsgsg
       lgdsdsds
       """}
    ]
  )

  branch(BlackSpruceBranch,
    palette: %{
      o: {27, 24, 29},
      r: {105, 94, 84},
      p: {86, 77, 72},
      q: {68, 63, 63},
      d: {51, 47, 51},
      h: {247, 224, 179},
      m: {221, 187, 140}
    },
    icon: """
    ................
    ................
    ..........ooo...
    .......ooorrpo..
    ....ooorrppqpo..
    ..oorrppqqooqpo.
    .opppqqorrpoopo.
    .opqoo..opqo.oo.
    .opqo...opqo....
    ..opo....oqpo...
    ..oopo....oo....
    ...oppqo........
    ...orqqo........
    ...ohmmo........
    ....ooo.........
    ................
    """,
    side: [
      {7,
       """
       ppqdrppq
       pqdppqqd
       qdrpqpdr
       rppqddrp
       ppqdrppq
       pqdrppqd
       qdrppqdr
       drppqdrp
       """},
      {3,
       """
       rpqdrppq
       ppqdppqd
       pqdrddrp
       qdrphmdp
       rpppmmdq
       ppqqddrp
       pqdrpppq
       rpqdrppq
       """}
    ]
  )

  root(BlackSpruceRoot,
    palette: %{
      o: {27, 24, 29},
      r: {105, 94, 84},
      p: {86, 77, 72},
      q: {68, 63, 63},
      d: {51, 47, 51},
      h: {247, 224, 179},
      m: {221, 187, 140}
    },
    icon: """
    ................
    ......oooo......
    .....ohhhmo.....
    .....orppqo.....
    .....opqdqo.....
    ....orppqdo.....
    ....opqdrpo.....
    ...orppqdpqo....
    ..orppqoopqpo...
    ..opqdo..orpo...
    .opqpo...opqo...
    .orpo.....opqo..
    .opqdo....orppo.
    orppqqo....opqo.
    .oooooo.....oo..
    ................
    """,
    side: [
      {5,
       """
       rpqdrppq
       ppqdrppq
       qqdrppqd
       drpppqdr
       rppqqdrp
       ppqdrppq
       pqdrpppq
       rpqdrppq
       """},
      {3,
       """
       rpqdrppq
       ppqdrppq
       pqdrppqd
       qdrppqdr
       rppqqdrp
       ppqdrppq
       pqdrpppq
       rpqdrppq
       """}
    ]
  )

  defblock BlackSpruceFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {46, 99, 91},
      icon: %Icon{
        palette: %{
          d: {22, 55, 60},
          s: {31, 76, 75},
          g: {46, 99, 91},
          l: {72, 128, 109},
          h: {119, 163, 136},
          t: {73, 56, 48}
        },
        drawing: """
        .......tt.......
        .....l.tg..h....
        ....lgltggll....
        ...lglggslglg...
        ..lgsgstgsgsgl..
        ..gsds.tgsds.gs.
        ..sd...tg.sd..d.
        .....lltgll.....
        ....lglgsglg....
        ...lgsgtgsdgl...
        ...gsd.tgs.dg...
        ...sd.ltgll.d...
        .....lglgsgl....
        .....gsgsdsg....
        .....sd.d.ds....
        .....d.....d....
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          d: {31, 68, 69},
          s: {39, 84, 78},
          g: {49, 100, 89},
          l: {68, 119, 98},
          t: {73, 56, 48},
          x: {255, 0, 255}
        },
        side: [
          {6,
           """
           xxxtxxxx
           xxltglxx
           xlggsglx
           gsdtsdgs
           dxxglxxd
           xxlgsgxx
           xgsdsglx
           xdxxdxsx
           """},
          {4,
           """
           xxxxtxxx
           xxllglxx
           xlgsdglx
           gsdtgsdg
           dxxglxxd
           xxlgslxx
           xgsxdgxx
           xsxxxsxx
           """}
        ]
      }
    }
  end

  # Russet ribbons and a dark eye where a short spur broke away.
  trunk(AmberLarchLog, AmberLarchBark,
    palette: %{
      o: {55, 26, 28},
      r: {176, 105, 63},
      p: {149, 82, 51},
      q: {122, 64, 46},
      d: {94, 50, 40},
      R: {162, 79, 44},
      P: {120, 51, 37},
      Q: {81, 37, 34},
      D: {59, 29, 31},
      h: {255, 214, 130},
      m: {226, 140, 65},
      n: {163, 68, 40}
    },
    log: """
    ......oooo......
    ....oorrrroo....
    ..oorhhmmhhroo..
    orrhmmhnnhmmhrro
    orhmhnnmmnnhmhRo
    oprhmmhnnhmmhRPo
    orpprhhmmhhRRPQo
    orqprpprRPPQRPPo
    opqprpqrRPQQRPQo
    opqprdqqRPQDRPQo
    orpqrdopRPPQRPQo
    orpqrrppRPQQRPPo
    .oopprpqRPQRPoo.
    ...oorppRPQoo...
    .....ooqQoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oorrrroo....
    ..oorrppqqrroo..
    orrrpqqrrpqqrrro
    orpqqrrpqqrrpqRo
    opqrrpqqrrppRPPo
    orrpqqrrppRRPQQo
    orpqrpprRPPQRPPo
    orpprpqrRPQQRPQo
    oprdqppqRPQQRPPo
    oqdodpprRPQQRPPo
    oprdqprpRPPQRPPo
    .oorpqrpRPQRPoo.
    ...ooprpRPQoo...
    .....ooqQoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       rpqrrpqp
       rpqrrpqp
       rpqrppqp
       rpqprpqq
       ppqprpqr
       qpprrpqr
       rpqrrpqp
       rpqrrpqp
       """},
      {5,
       """
       rpqrrpqp
       rpprrpqp
       rpppqprp
       prrqprpq
       qrrpqrpp
       qrppqrpp
       rppqrpqp
       rpqrrpqp
       """},
      {3,
       """
       rpqrrpqp
       rpqrppqp
       pprddpqp
       prdqqdrp
       prdqqdrp
       pprddpqp
       rpqrrpqp
       rpqrrpqp
       """}
    ],
    top: """
    qprrrrpq
    rmhhhhmp
    phmnnmhr
    rhnhmnhp
    phnmhnhr
    rhmnnmhp
    pmhhhhmr
    qprpprpq
    """
  )

  leaves(AmberLarchLeaves,
    palette: %{
      o: {80, 44, 24},
      d: {158, 88, 34},
      s: {181, 108, 35},
      g: {206, 136, 42},
      l: {228, 163, 56},
      h: {248, 194, 83},
      t: {105, 58, 38}
    },
    icon: """
    ......oooo......
    ....oohllhoo....
    ..oolghhhglhloo.
    .ohhlgllghhllgo.
    ogllgsghhllgsglo
    olhgggllgglgsgso
    oglglhglgssgsdgo
    oggsllggsglgsgso
    olggggsgglgsgdso
    oghgslglgsgssgdo
    olhlggggssgdsgso
    oglgsglhgsgsgsdo
    .oogglglgsdsgoo.
    ...oogsgssdoo...
    .....oogsoo.....
    .......oo.......
    """,
    side: [
      {7,
       """
       sglsgggs
       lhglsglg
       gllgsghl
       sgggsglg
       glssgsgs
       hglgllsg
       lggshgls
       sgsglggs
       """},
      {5,
       """
       gssglsgg
       lglgllsg
       ghgsghgl
       glgsglgs
       sgsgssgl
       lgsglglg
       glsghgsg
       gsgglsgs
       """},
      {2,
       """
       hglgsllg
       lhgsghgl
       glglglls
       sggsggsg
       gsddssgl
       lgtgslhg
       ggssggll
       sgllsggg
       """}
    ]
  )

  branch(AmberLarchBranch,
    palette: %{
      o: {55, 26, 28},
      r: {176, 105, 63},
      p: {149, 82, 51},
      q: {122, 64, 46},
      d: {94, 50, 40},
      h: {255, 214, 130},
      m: {226, 140, 65},
      n: {163, 68, 40}
    },
    icon: """
    ................
    .........oo.....
    .........oro....
    .....oo..opo..oo
    .....oro.orpooro
    .oo..opo.orprpo.
    .orpoorpoppqo...
    ..oprrpqprpo....
    ...oopprpqo..oo.
    .....orpqpooorpo
    ..oo.orpprrppo..
    ..oprrpqrpooo...
    ...ooorpqo......
    .....ohmno......
    ......ooo.......
    ................
    """,
    side: [
      {6,
       """
       rpprqppr
       qrppqprp
       qrppqprp
       rpqprpqr
       rpqprpqr
       rpqrppqr
       ppqrppqr
       pqrpprqp
       """},
      {2,
       """
       rpprqppr
       qrppqprp
       qrpddprp
       rpdhmdqr
       rpdnmdqr
       rpqddpqr
       ppqrppqr
       pqrpprqp
       """}
    ]
  )

  root(AmberLarchRoot,
    palette: %{
      o: {55, 26, 28},
      r: {176, 105, 63},
      p: {149, 82, 51},
      q: {122, 64, 46},
      d: {94, 50, 40},
      h: {255, 214, 130},
      m: {226, 140, 65},
      n: {163, 68, 40}
    },
    icon: """
    ................
    .......oooo.....
    ......ohmmno....
    ......orppqo....
    ......orpqpo....
    .....orppqpo....
    ....orpqprpo....
    ...orpqprppo....
    ..orpqoorpqpo...
    .orppo.orpqrpo..
    .opqo..orpqopo..
    .oro...opqo.oro.
    opo...orpo..opo.
    oppo..oppo..oppo
    .oo....oo....oo.
    ................
    """,
    side: [
      {6,
       """
       rpqrrpqp
       rpqrppqp
       ppqprpqq
       qpprrpqr
       rpqrrpqp
       rpqrppqp
       rpqprpqq
       rpqrrpqp
       """},
      {3,
       """
       rpqrrpqp
       rpprrpqp
       prrpqprp
       prpdqprp
       rpdqrpqr
       rpqrppqr
       rpprrpqp
       rpqrrpqp
       """}
    ]
  )

  defblock AmberLarchFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {223, 148, 37},
      icon: %Icon{
        palette: %{
          s: {176, 91, 26},
          g: {216, 132, 35},
          l: {243, 176, 51},
          h: {255, 216, 96},
          t: {105, 58, 38}
        },
        drawing: """
        .......tt.......
        ...h.h.t....h...
        ..lhhlgt..hlhl..
        ...glgst.lhlglh.
        ....stttt.ggs...
        .......t.tts....
        .h.hh..t....h...
        .lhlhl.t..hlhl..
        ..glgstt.lhlglh.
        ...ss..t.tggs...
        .......tts.s....
        ....h..t...h....
        ...hlhlth.hl....
        ....lglglgg.....
        .....sggs.......
        .......s........
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          s: {181, 108, 35},
          g: {206, 136, 42},
          l: {228, 163, 56},
          h: {248, 194, 83},
          t: {105, 58, 38},
          x: {255, 0, 255}
        },
        side: [
          {7,
           """
           xxxtxxhx
           hlxtxlgl
           lggttgsx
           xsttxxxx
           xxxthlhx
           xhlxtggx
           xlgtsxxx
           xxgsxxxx
           """},
          {4,
           """
           xhlxtxxx
           xlgtthlh
           xxstxlgg
           xxxthxsx
           hlhtlglx
           lggttgsx
           xsxxsxxx
           xxxxgxxx
           """}
        ]
      }
    }
  end

  # Wide orange plates, with a dark heart inside the butter-yellow sapwood.
  trunk(FlagPineLog, FlagPineBark,
    palette: %{
      o: {57, 35, 32},
      r: {197, 130, 79},
      p: {172, 102, 63},
      q: {145, 80, 54},
      d: {113, 61, 46},
      R: {178, 95, 52},
      P: {142, 73, 43},
      Q: {100, 51, 36},
      D: {72, 39, 32},
      h: {255, 231, 147},
      m: {231, 183, 97},
      n: {150, 89, 52}
    },
    log: """
    ......oooo......
    ....oorrproo....
    ..oorhhhhhhrpo..
    orrhhmmnnmmhhpro
    orhhmnnnnnnmhhRo
    oprhhmmnnmmhhRPo
    opqprhhhhhhRPQQo
    oqddqppqDRRPPPPo
    orrrqddqDRPPPPQo
    orppdrrpPQQQQDDo
    oppqdpppDRRRRPQo
    oqddqrppDRPPPPQo
    .oorrppqDPPQQoo.
    ...ooqpqQDDoo...
    .....ooqQoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oorrproo....
    ..oorpqqdrrpoo..
    orrpqdrrpqqdrrpo
    oppqdrppqdrppqRo
    oqddqppqdrppRPPo
    orrrqddqppPQQDDo
    orppdrrpDRRRRPPo
    oppqdpppDRPPPPQo
    oqddqppqDPPQQDDo
    orrrqddqQDDRRPPo
    orppdrrpDRPPPPQo
    .oopdpppDRPPQoo.
    ...ooqppDQQoo...
    .....ooqDoo.....
    .......oo.......
    """,
    side: [
      {7,
       """
       rppdqppp
       ppqdrppq
       qddqpppq
       drrpqqdd
       drppddrr
       qppqdrpp
       qddqdrpp
       rppdqppp
       """},
      {5,
       """
       rppdqppp
       ppqdqppp
       ppqdrppq
       qqddppqd
       drrpdddr
       drppqrrp
       qppqdppp
       rppdqppp
       """},
      {2,
       """
       rppdqppp
       ppqddppq
       pqdrrddq
       ddrpppdd
       rprppqdr
       ppqqddrp
       pqddrrpq
       rppdqppp
       """}
    ],
    top: """
    rpqppqpr
    phhhhhhp
    qhmmmmhq
    phmnnmhp
    phmnnmhp
    qhmmmmhq
    phhhhhhp
    rpqppqpr
    """
  )

  leaves(FlagPineLeaves,
    palette: %{
      o: {34, 52, 40},
      d: {64, 89, 57},
      s: {78, 106, 64},
      g: {99, 126, 69},
      l: {122, 147, 78},
      h: {146, 169, 94}
    },
    icon: """
    ......oooo......
    ....oohllhoo....
    ..oohlglgglhloo.
    .ohglglghllgllo.
    olglglgllggsggso
    oglgllggsggsgdso
    olglggsgglgsdsgo
    ogggsgglgsgdsgso
    ogsdsllgsdssgsdo
    oslglggsdsgggsdo
    olglggsgsggsdsgo
    ogggsggsdsdsgsdo
    .oossggsdsgsdoo.
    ...oogsgdsdoo...
    .....oosdoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       ggsgglgl
       gsgglglg
       ssllgggs
       dggggsgs
       sggssdsd
       glglsdsg
       lglgsggl
       gggsgglg
       """},
      {4,
       """
       slggsggl
       lggsdsll
       gssdsllg
       ssdlgggs
       sglglgsd
       glglgsds
       lggggdsg
       gggsssgl
       """},
      {2,
       """
       gsgglglg
       sgghlggs
       sllggsgg
       ggggsdsg
       sssddggs
       ddsglglg
       sglglggs
       glglggss
       """}
    ]
  )

  branch(FlagPineBranch,
    palette: %{
      o: {57, 35, 32},
      r: {197, 130, 79},
      p: {172, 102, 63},
      q: {145, 80, 54},
      d: {113, 61, 46},
      h: {255, 231, 147},
      m: {231, 183, 97}
    },
    icon: """
    ................
    ..............oo
    ........oo...oro
    .......oro..opo.
    .......orpoorpqo
    .......oprrppoo.
    ....oooppqqoo...
    ...orrrppoo..oo.
    ..orppqoooooorpo
    ..opqprrrrrppoo.
    ..orpqqppoooo...
    ..orpqooo.......
    ..opqo..........
    ..ohmo..........
    ...oo...........
    ................
    """,
    side: [
      {8,
       """
       rppdqppp
       ppqdrppq
       qddqpppq
       drrpqqdd
       drppddrr
       qppqdppp
       qddqdrpp
       rppdqppp
       """},
      {3,
       """
       qppdrppq
       ppqdrpqd
       pqdppqdr
       qqdddrrp
       drrpqppq
       drppqddd
       ppqdrrrp
       pqdrpprp
       """}
    ]
  )

  root(FlagPineRoot,
    palette: %{
      o: {57, 35, 32},
      r: {197, 130, 79},
      p: {172, 102, 63},
      q: {145, 80, 54},
      d: {113, 61, 46},
      h: {255, 231, 147},
      m: {231, 183, 97},
      n: {150, 89, 52}
    },
    icon: """
    ................
    .....oooo.......
    ....ohhmno......
    ....orpqpo......
    ....oppqdo......
    ....orppqo......
    ...orpqprpo.....
    ..orpqooprpo....
    ..oppo.oqrrppo..
    .orpo...ooprrpo.
    .opqo.....ooppqo
    orppo......orppo
    oppqqpo.....opqo
    .oooooo......oo.
    ................
    ................
    """,
    side: [
      {6,
       """
       rppdqppp
       ppqdrppq
       qddqppdd
       drrpqqdr
       drppddrp
       qppqdrpp
       qddqdrpp
       rppdqppp
       """},
      {3,
       """
       rppdqppp
       ppqdqppp
       ppqdrppq
       qqddppqd
       drrpdddr
       drppqrrp
       ppqdpppq
       rppdqppp
       """}
    ]
  )

  defblock FlagPineFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {93, 123, 70},
      icon: %Icon{
        palette: %{
          s: {67, 95, 61},
          g: {93, 123, 70},
          l: {128, 155, 85},
          h: {173, 188, 109},
          t: {116, 72, 47}
        },
        drawing: """
        ......t.........
        ......t.....h..l
        ......tt..hl..lg
        ...l..gt.lg.hlgs
        ..hlglgttgglgsg.
        ...lgsgstsgss...
        ....ss..ttt.....
        ..h...l.t.....l.
        .hlg.lg.t..h.lg.
        ..lgsgstt.lglgs.
        ...ss..tggsggs..
        .......tsss.....
        ....hlgt.....h..
        .....lgt..hlg...
        ......stgsg.....
        .......ss.......
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          s: {78, 106, 64},
          g: {99, 126, 69},
          l: {122, 147, 78},
          h: {146, 169, 94},
          t: {116, 72, 47},
          x: {255, 0, 255}
        },
        side: [
          {7,
           """
           xxxtxxxl
           xxlthxlg
           xggtglgs
           xxstgsxx
           xhxtxxxl
           xlgttglg
           xxstgssx
           xxxsxxxx
           """},
          {5,
           """
           xxxtxxhl
           xlxtglgx
           xlgtsgsx
           xxstxxxx
           xxxtxhlg
           xlgttggx
           xxgstssx
           xxxsxxxx
           """}
        ]
      }
    }
  end

  # A flat scatter of paired needles. Gaps show the actual block underneath.
  defblock NeedleLitter do
    capability %Geometry{shape: %GroundCover{}}
    capability %Collision{shape: :none}
    capability %Surface{hooks: false}

    capability %Material{
      color: {155, 99, 47},
      icon: %Icon{
        palette: %{
          o: {65, 40, 31},
          d: {97, 58, 37},
          r: {143, 79, 39},
          m: {189, 115, 50},
          h: {225, 157, 76},
          g: {126, 121, 62}
        },
        drawing: """
        ................
        ................
        .........hg.....
        ...m...ohg..h...
        ...dm.ohg..mr...
        .h..drh...mr..h.
        ..mmodrd.odhmmr.
        ..rmmodmrhmrdo..
        .ghgrrmhmddorrr.
        ...drmhmmmrdo...
        ..ohmdordmmmro..
        ..md..rodr..d...
        .h...do..rd.....
        ....r.....d.....
        ................
        ................
        """
      },
      texture: %Texture{
        palette: %{
          d: {104, 66, 43},
          r: {137, 84, 47},
          m: {166, 110, 55},
          h: {191, 141, 76},
          g: {126, 121, 64},
          x: {255, 0, 255}
        },
        side: [
          {6,
           """
           xxhxxxmx
           xxmxxrxx
           xxxrdxxx
           xhxdxxgx
           xxmrdgxx
           xxxxdrmx
           xrhxxxxd
           xxxxxxxx
           """},
          {5,
           """
           xxxxxhxx
           xgxxmxxx
           xxgrxxhx
           xxdxxmxx
           rxxdrxxx
           xmhrddxx
           xxxmxxrx
           xxxxgxxx
           """},
          {3,
           """
           xmxxxxxx
           xxrxxxhx
           xxxdmmrx
           xxmrdxxx
           xhxxxgxx
           xxxmxgxx
           xxrxxxdx
           xdxxxxxx
           """}
        ]
      }
    }
  end

  defblock SnowCrust do
    template Wyram.Blocks.Solid
    capability %Geometry{shape: %Layer{height: 1}}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {75, 101, 135},
                     d: {124, 154, 185},
                     s: {168, 199, 223},
                     b: {193, 217, 235},
                     p: {217, 235, 245},
                     w: {240, 248, 250},
                     h: {255, 253, 240}
                   },
                   drawing: """
                   ................
                   ................
                   ................
                   .......oo.......
                   .....oohhoo.....
                   ...oohhwwppoo...
                   .oohwwppwwwwpoo.
                   ohhwwwppbppwwppo
                   ospppwwwwwwppbdo
                   .oodbppwwwppdoo.
                   ...oodssbsdoo...
                   .....ooddoo.....
                   .......oo.......
                   ................
                   ................
                   ................
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     s: {168, 199, 223},
                     b: {193, 217, 235},
                     p: {217, 235, 245},
                     w: {240, 248, 250},
                     h: {255, 253, 240}
                   },
                   side: """
                   pbssbpbb
                   pbssbpbb
                   pbssbpbb
                   pbssbpbb
                   pbssbpbb
                   pbssbpbb
                   pbssbpbb
                   pbssbpbb
                   """,
                   top: [
                     {8,
                      """
                      wwpppwww
                      whwwwwpw
                      wwwwwppb
                      ppwwwppp
                      bppwwwww
                      ppppwwhw
                      wwppwwww
                      wwwwwppw
                      """},
                     {5,
                      """
                      ppwwwwpp
                      wppwwwhw
                      wwppwwww
                      wwwpppww
                      wwhwpbpw
                      wwwwppww
                      ppwwwwww
                      pppwwwwp
                      """},
                     {2,
                      """
                      wwwwppww
                      whwppwww
                      wwwpwwww
                      wwpbppww
                      wppwpppw
                      wpwwwppb
                      wwwwwwpp
                      pppwwwww
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock Fireweed do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {214, 73, 124},
      icon: %Icon{
        palette: %{
          o: {52, 62, 39},
          g: {87, 124, 49},
          l: {146, 176, 79},
          s: {138, 59, 62},
          d: {154, 39, 83},
          p: {211, 56, 109},
          r: {244, 98, 143},
          h: {255, 176, 195},
          t: {255, 218, 133}
        },
        drawing: """
        ......h.........
        .....hpr........
        .....rdph.......
        ....hpstp..r....
        .....rsdh.hpr...
        ....rtprp.rdp...
        .....ds..htsr...
        ..l...s...dp....
        ..lg..s..l.s..l.
        ...gogs.lg.s.lg.
        .l...gsgo..sgo..
        ..lg..so.lgs..l.
        ...gg.s...oslg..
        .....gsgl.gsg...
        ......oggggo....
        .......oooo.....
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          o: {52, 62, 39},
          g: {87, 124, 49},
          l: {146, 176, 79},
          s: {138, 59, 62},
          d: {154, 39, 83},
          p: {211, 56, 109},
          r: {244, 98, 143},
          h: {255, 176, 195},
          t: {255, 218, 133},
          x: {255, 0, 255}
        },
        side: [
          {6,
           """
           xxrxxxxx
           xhpdxxxx
           xxtrxxrx
           xpdxxhpx
           lxsxxrdx
           xgsxlsxl
           xlsgoogo
           xxogogox
           """},
          {5,
           """
           xxxxxrxx
           xxhxhrpx
           xrpdxdrx
           xxrxxsxl
           lxslxsgo
           xgsogsxx
           xlsxxggx
           xxogogxx
           """},
          {3,
           """
           xxxxxxxx
           xxxhxxxx
           xxrtrxxx
           xxxdpxxx
           llxsxxlx
           xgosxlgx
           xxgsgoox
           xxxooxxx
           """}
        ]
      }
    }
  end

  # The fallen cone has a verdigris rim on each open scale.
  defblock BellCone do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {202, 140, 60},
      icon: %Icon{
        palette: %{
          o: {60, 34, 37},
          s: {87, 48, 39},
          d: {127, 68, 43},
          r: {177, 96, 41},
          m: {221, 145, 52},
          g: {249, 191, 71},
          h: {255, 237, 156},
          b: {74, 165, 146},
          c: {149, 229, 183},
          t: {73, 95, 66}
        },
        drawing: """
        ................
        ................
        ................
        ..........tt....
        .........tdttt..
        ........odhdo...
        ......oohgmdro..
        .....ohmgdsbbo..
        ....ohgdbcrrmo..
        ...ohmcbshgddo..
        ..ohgsdmgdsbo...
        ..ogcbhgdbco....
        ..odsmmrdoo.....
        ...oddoo........
        ................
        ................
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          s: {87, 48, 39},
          d: {127, 68, 43},
          r: {177, 96, 41},
          m: {221, 145, 52},
          g: {249, 191, 71},
          h: {255, 237, 156},
          b: {74, 165, 146},
          t: {73, 95, 66},
          x: {255, 0, 255}
        },
        side: [
          {5,
           """
           xxxxxxxx
           xxxxxxxx
           xxxxxxxx
           xxxxxttx
           xxxhmdxx
           xxhbgdxx
           xhgbdxxx
           xdsdxxxx
           """},
          {3,
           """
           xxxxxxxx
           xxxxxxxx
           xxxxxxxx
           xxtxxxxx
           xxthmxxx
           xxgdbmxx
           xxdbghdx
           xxxsrdxx
           """}
        ]
      }
    }
  end

  # Ash on the raised grain. A few cracks still show the color of the wood.
  defblock CharredWood do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:log"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {25, 21, 27},
                     d: {36, 31, 37},
                     q: {48, 44, 51},
                     p: {65, 63, 71},
                     r: {87, 84, 89},
                     h: {123, 118, 110},
                     c: {127, 76, 53},
                     t: {171, 104, 65}
                   },
                   drawing: """
                   ......oooo......
                   ....oorhpqoo....
                   ..oorpqdrqrpoo..
                   orpqdrppqqdphpro
                   ohqdprqqddrppqpo
                   opdrpqdrrppqddqo
                   oqdprpqqdpqdqqpo
                   opqdqqddqpqdppqo
                   orppdppqdpdqppqo
                   opqrdptqddqpqqdo
                   oqdpppcqdrpqdqqo
                   orpqddqqdppqdppo
                   .ooqprpqddqqdoo.
                   ...oopqpqqdoo...
                   .....ooqqoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     d: {36, 31, 37},
                     q: {48, 44, 51},
                     p: {65, 63, 71},
                     r: {87, 84, 89},
                     c: {127, 76, 53},
                     t: {171, 104, 65}
                   },
                   side: [
                     {7,
                      """
                      pqdppdqr
                      pqdprddp
                      qddpqdqp
                      drpdqqdp
                      dppqddqd
                      pqqdrppq
                      qddprpqd
                      pqdppdqr
                      """},
                     {4,
                      """
                      pqdppdqr
                      qqdrpdqp
                      drpqqddp
                      dppddrqd
                      pqqdrppq
                      qddppqqd
                      prdpqdqr
                      pqdppdqr
                      """},
                     {2,
                      """
                      pqdppdqr
                      prdqqddp
                      qqdpqdqr
                      ddpcpdqp
                      rptcdqqd
                      ppqddrpp
                      qddprpqd
                      pqdppdqr
                      """}
                   ],
                   top: """
                   qpdddppq
                   pdrrrqdq
                   dqpdprdp
                   drdqdpdd
                   drpddqrd
                   pdqprpdp
                   qpdqddrq
                   qqpdpdpq
                   """
                 }
               },
               override: true
  end

  # Cut through the tangled top to see long pressed bands of fibre.
  defblock Peat do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {33, 25, 30},
                     d: {48, 33, 32},
                     q: {64, 42, 37},
                     p: {81, 54, 42},
                     r: {102, 69, 49},
                     f: {137, 96, 58},
                     h: {167, 128, 75},
                     g: {102, 99, 58}
                   },
                   drawing: """
                   ......oooo......
                   ....oorgfroo....
                   ..oohrpprrgpoo..
                   ofrrppgrfrppprro
                   oprfgprppqhfrpqo
                   orfppqrgfrrppqdo
                   opqprhfpgrpqddqo
                   oqqppppqddqqpqqo
                   ofrrppqqpppqqddo
                   opqrrffrdqqdddqo
                   oddqqppqdppqqrpo
                   opprrqpqrrpqqddo
                   .ooqqppqddqqdoo.
                   ...ooppqqddoo...
                   .....ooqqoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     d: {55, 39, 36},
                     q: {66, 47, 41},
                     p: {78, 56, 45},
                     r: {91, 68, 52},
                     f: {110, 83, 62},
                     g: {102, 99, 58}
                   },
                   side: [
                     {7,
                      """
                      pqppqqpq
                      qrrpprrr
                      qpprffrp
                      dqqpppqd
                      pddqqddp
                      rrppqqpp
                      qqrrpprr
                      ddqqqqdd
                      """},
                     {5,
                      """
                      pqqpqrpq
                      rrppqqpr
                      pqrrppqp
                      ddqprrrq
                      ppddqqqd
                      rrpppqqp
                      qqpfrrpr
                      ddqqddqq
                      """},
                     {2,
                      """
                      pqppqrqp
                      ffrppqrr
                      qprfqppq
                      ddqprfqd
                      qpddqqpd
                      rrppqqpp
                      qqrrppqr
                      ddqqdqdd
                      """}
                   ],
                   top: [
                     {6,
                      """
                      ppqrpppr
                      rrffqqpr
                      qpgprfpr
                      prpqqppr
                      prrppqrq
                      qpfrrprp
                      qpqqprgp
                      prppqqpp
                      """},
                     {5,
                      """
                      pprrppqr
                      qrpppfpr
                      prggqqfp
                      prpprqpp
                      rrqpprrp
                      fqprpfqq
                      qppqrppg
                      ppprpqgg
                      """}
                   ]
                 }
               },
               override: true
  end
end
