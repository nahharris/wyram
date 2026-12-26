defmodule Wyram.Blocks.Boughlands do
  @moduledoc """
  The living deck and its beds, two valley woods and the plants below the boughs.
  """
  use Wyram.Plugin.Catalog, kind: :block
  import Wyram.Blocks.WoodlandTrees.Parts
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Collision, Geometry, Material, Surface}
  alias Wyram.Shape.GroundCover

  # Strands pass over and under one another. Leave a dark seam at the join.
  part(WovenBough, "wyram:log", [],
    palette: %{
      o: {51, 30, 26},
      h: {190, 132, 77},
      g: {168, 108, 62},
      r: {144, 86, 52},
      d: {119, 69, 46},
      k: {97, 56, 41}
    },
    upright: true,
    icon: """
    ......oooo......
    ....oohgkgoo....
    ..ooghgrkhhgoo..
    ohhgkrrghgrkggho
    oggrkhhggrrkrhgo
    orrghggrrkrggrdo
    okrrggrggrdddkro
    oghhrrrdkrddrkdo
    orrgggkddkrrdddo
    okkrrrghrddkrddo
    ohhgkkrrdddkkrro
    oggrhhgkrrrdkkdo
    .oorrgggkddrroo.
    ...ookrrddkoo...
    .....oogdoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       grrdkkdr
       rhhggrrr
       drrgghhg
       kkddrrrd
       drgrdkkd
       rhhgrrrr
       rrgrghhg
       dkddrrrd
       """},
      {5,
       """
       grrdkkdr
       rgghhgrr
       drrggrgg
       dkddrrrd
       hhgrdkdd
       rrgrrghh
       ddrghhgr
       dkddrrrd
       """}
    ],
    top: [
      {8,
       """
       hgrkhhgg
       ggrkgrrr
       ggrkdddk
       rrdkhgrk
       hhgghgrk
       rrrgggrk
       dddkgrrk
       hgrkrrdk
       """},
      {4,
       """
       hgrkgghg
       ggrkrrgr
       grrkdddk
       rrdkhgrk
       ghggggrk
       rgrrhgrk
       dddkgrrk
       hgrkrrdk
       """}
    ]
  )

  # Fine pale roots folded into deep plum-brown leaf mould.
  part(ForkHumus, "wyram:soil", [],
    palette: %{
      o: {35, 20, 24},
      d: {63, 39, 40},
      b: {80, 49, 42},
      m: {94, 62, 48},
      t: {138, 81, 53},
      r: {130, 94, 60},
      s: {109, 72, 53}
    },
    upright: true,
    icon: """
    ......oooo......
    ....oombtmoo....
    ..ootrmmbmttoo..
    ommmbtrrmmmbbtmo
    ottrrbmmrttbmmbo
    ombmmtbbmmtrbbdo
    obbbmtmmmbbbdsdo
    ommrrbbmbddssdbo
    obmmbrrbddsbdddo
    oddbmmrbdsddbbdo
    obbmmbbrssbbbddo
    ommmbbrbddsddddo
    .oobbmbbdddsdoo.
    ...oobdbdbdoo...
    .....oobdoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       bmbbdbbm
       bbmmmbbd
       rrmbbdbb
       bbrmmbmm
       dmbrrmmd
       bbbrbrrr
       bmdmbdbb
       dbbbmmbd
       """},
      {4,
       """
       dbmbbmbm
       bbbrrbdb
       mbrrmbbb
       brbbrmmm
       rmbdbrbb
       bbbmbmrr
       dbbmbbbd
       mmbbdbbb
       """}
    ],
    top: [
      {7,
       """
       mtmbbbmm
       bmmbmtbm
       bdbmtrmb
       bmmbrbmm
       mtmmbbdb
       brbbmmbm
       mmbbtmtb
       bdbmmmbb
       """},
      {4,
       """
       bmbdbbbm
       bmmbmttb
       rbbmbmrb
       brrmmrbb
       bmbrrbmd
       bdbbrmbb
       mmmdbrrr
       bbmmbbbb
       """}
    ]
  )

  # The ladder fig has cream patches between tan ropes and a darker honey heart.
  trunk(LadderFigLog, LadderFigBark,
    palette: %{
      o: {60, 38, 27},
      c: {216, 188, 138},
      h: {195, 163, 116},
      t: {174, 139, 97},
      r: {151, 115, 81},
      d: {130, 96, 72},
      C: {175, 151, 115},
      H: {155, 125, 88},
      T: {131, 101, 71},
      R: {106, 77, 55},
      D: {81, 54, 40},
      l: {246, 220, 165},
      m: {229, 182, 111},
      n: {184, 127, 70}
    },
    log: """
    ......oooo......
    ....oothhtoo....
    ..oothllllhtoo..
    ohtllmmllmmlltho
    othlmmnnnmmlhtHo
    ochtllmmmmllTTRo
    occhthhlltTHCRDo
    ohttdrthTTHCTDTo
    ottrdhhtTTHRTDHo
    ohrdhtccTHRTDTHo
    ohhtttchTTRDHTTo
    octhhrthTRDHCTRo
    .oohhrttRDHTToo.
    ...ootrdTTHoo...
    .....oohToo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oocchroo....
    ..oohthhtchhoo..
    othhtrhtthccrrho
    orrthhccrhttthHo
    ohtcccththrhTTRo
    ohttththrtrHCTDo
    octhrthhTHCTTDRo
    ochhdtthTHHRTDTo
    ohtdrhhtTTRDHCCo
    ottrhtccTRDTHCHo
    ohtrthchRDHTTHRo
    .oohhrthDHCTToo.
    ...oohtrTTCoo...
    .....oorHoo.....
    .......oo.......
    """,
    side: [
      {7,
       """
       thtrdhtt
       tccrdhtr
       hchtdrth
       hhttdrth
       ttrdhtcc
       ttrdthch
       thtrdhht
       thtrdhtt
       """},
      {5,
       """
       thtrdhtt
       hhtdrttt
       htrdhhct
       trrhccct
       trdhhhtt
       ttrdhtth
       tchrdhht
       thtrdhtt
       """},
      {2,
       """
       thtrdhtt
       thtrdhth
       tthhhrth
       tchrrdtt
       hchddrtt
       hhtrrdht
       thtrdhcc
       thtrdhtt
       """}
    ],
    top: """
    thhrthht
    tllmlllh
    hlmmnmlr
    rlmnmmlt
    tlmnmmlh
    hlmmnmlt
    rlllmlmh
    thtrthct
    """
  )

  root(LadderFigRoot,
    palette: %{
      o: {60, 38, 27},
      c: {216, 188, 138},
      h: {195, 163, 116},
      t: {174, 139, 97},
      r: {151, 115, 81},
      d: {130, 96, 72},
      l: {246, 220, 165},
      m: {229, 182, 111}
    },
    icon: """
    .....oooooo.....
    ....olmmmllo....
    ....ohhlhtro....
    ....octrttro....
    ...oohtrhctoo...
    ...ohhrrtchto...
    ...ohtooohhto...
    ..ohtro..otroo..
    ..occhttthhtro..
    ..ohtrrrrdhtro..
    .ohtrdo..otchto.
    .ohhro...ohhtro.
    ohctro...ohttroo
    ohttdo...orrthto
    otdro.....oddrro
    .ooo.......oooo.
    """,
    side: [
      {6,
       """
       thtrdhtt
       hhtdrhct
       tcrdhhht
       cchrdtth
       htrdhhth
       trdhcttr
       htrdhtth
       thtrdhtt
       """},
      {5,
       """
       thtrdhtt
       tccrdthh
       hchtrdht
       hhttrdht
       tttrdhcc
       trrdhcht
       htrdhtth
       thtrdhtt
       """}
    ]
  )

  branch(LadderFigBranch,
    palette: %{
      o: {60, 38, 27},
      c: {216, 188, 138},
      h: {195, 163, 116},
      t: {174, 139, 97},
      r: {151, 115, 81},
      d: {130, 96, 72},
      m: {229, 182, 111}
    },
    icon: """
    ..oo............
    .ohto.......oo..
    .octo......ohro.
    .ohto.....ohto..
    .ohto....octo...
    ..ohtoooohto....
    ..ochhtthro..oo.
    ...otttrchoohro.
    ....oodtohhhto..
    .....ohtorrro...
    ....ohtroooo....
    ...octro........
    ..ohtro.........
    .ohmro..........
    ..ooo...........
    ................
    """,
    side: [
      {7,
       """
       trhhttrh
       tthccchh
       thhhthtt
       trrdhhrt
       hrtttrdt
       htccrrtt
       hthhthhh
       trtthhtr
       """},
      {3,
       """
       thtrdthh
       trhthhrt
       hhctrrth
       tccrdhtc
       hhtdrthh
       ttrdhhtt
       htrttcct
       htttrhht
       """}
    ]
  )

  # Broad, folded fans with a yellow-green rib. A few carry berry-colored figs.
  leaves(LadderFigLeaves,
    palette: %{
      o: {20, 46, 36},
      k: {41, 94, 55},
      s: {56, 115, 60},
      g: {78, 135, 66},
      l: {103, 155, 68},
      h: {140, 179, 78},
      p: {155, 71, 85},
      b: {98, 48, 68}
    },
    icon: """
    ......oooo......
    ....oolgkloo....
    ..ooghlggkllgoo.
    .olllghlgglhggo.
    oggllgghkghlgkso
    ollghggksglggsso
    ogllhgggskgkgkso
    osgghgksklggskko
    okggsksglhlgssko
    olgksppghggssgko
    ogllgpbkhggskgso
    osgghggksgskppko
    .oosgghggkkpboo.
    ...ooksgkskoo...
    .....oogkoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       sgksgllg
       llgklhlg
       lhggghgg
       ghggshgs
       gghgksks
       kgsksgll
       llgkglhl
       ghggkggg
       """},
      {4,
       """
       ksllgksg
       gllhlggk
       kglhgggs
       sggghgss
       gskgsgks
       lggksllg
       ghlgglhg
       ghgssggg
       """},
      {2,
       """
       sgksgllg
       llgklhlg
       lhggghgg
       ghggshgs
       gghgksks
       kgskppgl
       llgkpbhg
       ghggkggg
       """}
    ]
  )

  defblock LadderFigFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {66, 133, 68},
      icon: %Icon{
        palette: %{
          k: {30, 72, 49},
          s: {42, 100, 60},
          g: {66, 133, 68},
          l: {106, 167, 76},
          h: {173, 200, 88},
          t: {181, 144, 97},
          p: {155, 71, 85},
          b: {98, 48, 68},
          w: {235, 142, 124}
        },
        drawing: """
        ........tt......
        .....tttt.tt....
        ....t..s....t...
        ...t..sgg..glgg.
        ..gllg.glgglhglg
        .glhlgslhlgghggs
        gllhgggghggsggs.
        .gsghg.sggs.sg..
        ..sggs..ss...t..
        ...sg...t...pwp.
        ....t..pwp..ppp.
        ....t..ppp..pbb.
        .glgg..pbb...b..
        .ghgs...b.......
        .ggs............
        .sg.............
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          t: {181, 144, 97},
          s: {56, 115, 60},
          g: {78, 135, 66},
          l: {103, 155, 68},
          h: {140, 179, 78},
          p: {155, 71, 85},
          b: {98, 48, 68}
        },
        side: [
          {8,
           """
           xxxtttxx
           xxtxgxgx
           xglglglg
           lghghghg
           xghsgxgs
           xxgsxxsx
           xxxtxxxx
           xxxtxxxx
           """},
          {4,
           """
           xxtttxxx
           xgtxxttx
           lhlgxglg
           gghgxhgg
           xgsxtxgs
           xxsxppxx
           xxxxpbxx
           xxxxxxxx
           """}
        ]
      }
    }
  end

  # The pear's staggered gray checks part around tiny rose scars.
  trunk(DropPearLog, DropPearBark,
    palette: %{
      o: {42, 34, 41},
      l: {166, 158, 151},
      g: {146, 139, 138},
      s: {123, 117, 121},
      k: {97, 91, 101},
      p: {169, 118, 104},
      L: {141, 134, 136},
      G: {106, 101, 111},
      S: {81, 74, 86},
      K: {55, 49, 59},
      h: {249, 197, 163},
      m: {229, 151, 129},
      r: {187, 99, 96}
    },
    log: """
    ......oooo......
    ....oolggloo....
    ..oogghhhhggoo..
    oglghhmmmmhhglgo
    olghmmhrrhmmlgLo
    ogsghhmmmmhgLGGo
    osklgshhhgGKSSKo
    olgkggskLGKGGLGo
    oggklgskGGKSSGGo
    osskskskSKLLKSSo
    okglkllgKSGGKLGo
    olggksggKSpSKGGo
    .oosksslLKKSSoo.
    ...oogsgGSLoo...
    .....oolGoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oogskloo....
    ..oollgkgglkoo..
    olgkggkllksggklo
    oggkllkggglkssLo
    okglggksskglGGKo
    olgkssklgkSKLLGo
    oggkllggKSGKGSSo
    osskggkgLSKSKLLo
    olgksskkGGLKSGGo
    oggkplggSGGKSKKo
    ossksgglKSSKLKLo
    .oolksggLGKGSoo.
    ...ooggkGGKoo...
    .....oosSoo.....
    .......oo.......
    """,
    side: [
      {7,
       """
       glksglks
       ggksggks
       sskkkssk
       kllgklgg
       kgggksgg
       kssskssk
       glksglks
       ggksggks
       """},
      {5,
       """
       glksglks
       ggksggks
       sgkkssks
       kklgkkks
       lgsgklgg
       ssksssgg
       glksglkk
       ggksggks
       """},
      {2,
       """
       glksglks
       ggksggks
       sskksskk
       klgpklgg
       kggpkggs
       kssksksk
       glksglks
       ggksggks
       """}
    ],
    top: """
    sgklggks
    ghmhhhmg
    khmrmmhl
    lhrhmrhk
    ghrmmrhs
    khmmrmhg
    gmhhhhmk
    sgklgsgl
    """
  )

  root(DropPearRoot,
    palette: %{
      o: {42, 34, 41},
      l: {166, 158, 151},
      g: {146, 139, 138},
      s: {123, 117, 121},
      k: {97, 91, 101},
      p: {169, 118, 104},
      h: {249, 197, 163},
      m: {229, 151, 129}
    },
    icon: """
    ................
    ................
    ......oooo......
    .....ohmmho.....
    .....olggso.....
    .....ogklso.....
    ....olgsksgo....
    ...oggklggkso...
    ..olskggsglgoo..
    .oglgksoosglgso.
    .ogkso...ooksko.
    olgso......oggo.
    ogko......olso..
    .oso.....osko...
    ..o.......oo....
    ................
    """,
    side: [
      {6,
       """
       glksglks
       ggksggks
       sskksskk
       llgklgks
       ggskggsk
       sskkskkl
       glksglks
       ggksggks
       """},
      {3,
       """
       glksglks
       ggkssgks
       skkskkgs
       kllgpkks
       gggsklgk
       sskskggs
       glksklks
       ggksggks
       """}
    ]
  )

  branch(DropPearBranch,
    palette: %{
      o: {42, 34, 41},
      l: {166, 158, 151},
      g: {146, 139, 138},
      s: {123, 117, 121},
      k: {97, 91, 101},
      p: {169, 118, 104},
      h: {249, 197, 163},
      m: {229, 151, 129}
    },
    icon: """
    ................
    ..oo........oo..
    .ohmo......ohmo.
    .olgo......olgo.
    .ogko..oo..ogko.
    ..olgoopo.olgo..
    ...oggoosolgo...
    ...osklglgkso...
    ....osggsgso....
    .....oklgko.....
    ......ogso......
    ......olko......
    ......ogso......
    ......ohmo......
    .......oo.......
    ................
    """,
    side: [
      {7,
       """
       lgklgksg
       ggkggksk
       ssksskkl
       kllgklgg
       kgggkssk
       kssskkgl
       lgklgksg
       gsksgksk
       """},
      {2,
       """
       gskllksg
       sskggkgg
       kkpsskss
       llpklgkl
       gggkggkg
       sskkssks
       glksglks
       ggksggks
       """}
    ]
  )

  leaves(DropPearLeaves,
    palette: %{
      o: {37, 48, 32},
      k: {80, 102, 53},
      s: {99, 125, 56},
      g: {121, 146, 62},
      l: {147, 168, 71},
      h: {173, 189, 86},
      a: {239, 163, 61},
      b: {177, 89, 36},
      r: {118, 54, 30}
    },
    icon: """
    ......oooo......
    ....oolhlgoo....
    ..oohlglglkloo..
    olhlglgkhllglgko
    oglglgsklgslggso
    okggksglskglgsko
    oglhgglsksggksgo
    olggskggskslgsko
    oggkslkglskgksso
    olhlgsabskggasko
    oggkkabbsksgabbo
    okglgbrbggsakbro
    .ooggkrssgabboo.
    ...ooksgkbroo...
    .....oogkoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       lggksglg
       ggsklhgs
       skglggsk
       kglgskgl
       slgkslhg
       ggskglgg
       skglgksk
       klhgsksl
       """},
      {4,
       """
       kgllgksg
       glggsklh
       ggskglgg
       skglggsk
       lhggsklg
       ggskglgs
       skglgksl
       glgskglg
       """},
      {2,
       """
       lggksglg
       ggsklhgs
       skglggsk
       kglgskgl
       sbgkslag
       gabkgabb
       abbrgbrb
       kbrgsksl
       """}
    ]
  )

  # The bronze pairs are visible from below.
  defblock DropPearFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {111, 137, 63},
      icon: %Icon{
        palette: %{
          k: {54, 72, 47},
          s: {78, 101, 52},
          g: {111, 137, 63},
          l: {158, 173, 69},
          t: {108, 70, 51},
          y: {255, 213, 105},
          a: {239, 163, 61},
          b: {177, 89, 36},
          r: {118, 54, 30}
        },
        drawing: """
        ........t.......
        .lll...tt.......
        ..ggg.tt..lll...
        ...sggt.gglg....
        ....kttgggs.....
        ....t.ttk.......
        ...t...tt..llg..
        ...ab...tgggs...
        ..yaab...ttk....
        .ryaabr..ab.....
        .raabbr.yaab....
        .rbbbr.ryaabr...
        ..rrr..raabbr...
        .......rbbbr....
        ........rrr.....
        ................
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {99, 125, 56},
          g: {121, 146, 62},
          l: {147, 168, 71},
          t: {108, 70, 51},
          y: {255, 213, 105},
          a: {239, 163, 61},
          b: {177, 89, 36},
          r: {118, 54, 30}
        },
        side: [
          {7,
           """
           xxxxtxxx
           xllgttll
           xxggtggs
           xxxtxtxx
           xxabxgll
           xyabxxgs
           xxbrxxsx
           xxxxxxxx
           """},
          {5,
           """
           xxxtxxxx
           llgttllx
           xgttggsx
           xxtxttxx
           xxaxxbxx
           xyabyabx
           xbrxabbx
           xxxxbrxx
           """}
        ]
      }
    }
  end

  defblock BasketMoss do
    capability %Geometry{shape: %GroundCover{}}
    capability %Collision{shape: :none}
    capability %Surface{hooks: false}

    capability %Material{
      color: {79, 145, 84},
      icon: %Icon{
        palette: %{
          k: {35, 68, 51},
          s: {49, 100, 65},
          g: {79, 145, 84},
          l: {148, 189, 92},
          h: {209, 211, 116}
        },
        drawing: """
        ................
        ................
        ................
        ......hlg.......
        .....glgg..hlg..
        ...hlgs.sglggs..
        .glggk...ggsghl.
        .gsgghlg..sglggs
        ..ksglggglgggsk.
        .hlgksgggggsk...
        .glggsgslgk.....
        ..gskkslgsgg....
        ......ksgsk.....
        ................
        ................
        ................
        """
      },
      texture: %Texture{
        palette: %{
          x: {255, 0, 255},
          s: {49, 100, 65},
          g: {79, 145, 84},
          l: {148, 189, 92},
          h: {209, 211, 116}
        },
        side: [
          {7,
           """
           xxxhlxxx
           xxlgsgxx
           xlgxxglx
           xgsxxxhg
           xxlgxlgs
           xhlgggsx
           xgsslgxx
           xxxxsxxx
           """},
          {4,
           """
           xxxxxxxx
           xlgxxhlx
           xgglgsgx
           xxgsxxlg
           xlgxxlgx
           xxxhlgsx
           xxxgsxxx
           xxxxxxxx
           """}
        ]
      }
    }
  end

  defblock SunOrchid do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {245, 187, 62},
      icon: %Icon{
        palette: %{
          k: {44, 85, 51},
          g: {72, 130, 66},
          l: {146, 182, 81},
          h: {255, 244, 170},
          y: {255, 209, 69},
          a: {231, 136, 39},
          r: {160, 58, 44}
        },
        drawing: """
        .......hh.......
        ......hyyh......
        ..hh..hyyh..hh..
        .hyyyhyayyhyyyh.
        ..hyyaarraayyh..
        ...hayahhayah...
        .....yhrrhy.....
        ....hyaaaayh....
        .....hyyyyh.....
        ..l...hgg....ll.
        ..ll...g...llg..
        ...lg..g..llg...
        ....lggg.llgk...
        .llgkgkgggk.....
        ...gggggkkggl...
        ......kkk.......
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          k: {44, 85, 51},
          g: {72, 130, 66},
          l: {146, 182, 81},
          h: {255, 244, 170},
          y: {255, 209, 69},
          a: {231, 136, 39},
          r: {160, 58, 44}
        },
        side: [
          {7,
           """
           xxxhyxxx
           xhyayyhx
           xxyrryxx
           xxhaahxx
           xxxggxxl
           xlxgxxlg
           xxggglgx
           xxxgkkxx
           """},
          {4,
           """
           xxxxxxxx
           xxhyxxhx
           xhyayxyy
           xxrrxxax
           xxhyxgxl
           xlxggxlg
           xxlgxlgx
           xxxgkkxx
           """}
        ]
      }
    }
  end

  # One flat cutout. Light on the shoulders of the two windfalls, leaf between.
  defblock Fallfruit do
    capability %Geometry{shape: %GroundCover{}}
    capability %Collision{shape: :none}
    capability %Surface{hooks: false}

    capability %Material{
      color: {199, 115, 44},
      icon: %Icon{
        palette: %{
          o: {76, 40, 28},
          t: {108, 70, 51},
          g: {111, 137, 63},
          l: {158, 173, 69},
          y: {255, 213, 105},
          a: {239, 163, 61},
          b: {177, 89, 36},
          r: {118, 54, 30}
        },
        drawing: """
        ................
        ................
        ................
        .......lllg.....
        ...ooo..ggg..t..
        ..oyyaoo.g.tt...
        .oyyaaabott.....
        .oaaaabbro.ooo..
        .obbabbrtooyyao.
        ..orrro.tayaaabo
        ...ooo.oaaaabbro
        .......obbbbbrro
        ........orrrroo.
        .........oooo...
        ................
        ................
        """
      },
      texture: %Texture{
        palette: %{
          x: {255, 0, 255},
          t: {108, 70, 51},
          g: {111, 137, 63},
          l: {158, 173, 69},
          y: {255, 213, 105},
          a: {239, 163, 61},
          b: {177, 89, 36},
          r: {118, 54, 30}
        },
        side: [
          {6,
           """
           xxxxxxxx
           xxxxllgx
           xyaaxgtx
           xabbbtxx
           xxbrrxxx
           xxxxtyyx
           xxxxxabx
           xxxxxxxx
           """},
          {4,
           """
           xxxxxxxx
           xxxxxxxx
           xlgxyaax
           xxgtabbx
           xxxxtbrx
           xxyaaxxx
           xxabrxxx
           xxxxxxxx
           """}
        ]
      }
    }
  end
end
