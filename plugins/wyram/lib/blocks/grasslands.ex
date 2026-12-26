defmodule Wyram.Blocks.Grasslands do
  @moduledoc "Root-bound prairie soil, the flowers of the folds and the flat crowns above them."
  use Wyram.Plugin.Catalog, kind: :block
  import Wyram.Blocks.WoodlandTrees.Parts
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Collision, Geometry, Material, Surface, Tags}
  alias Wyram.Shape.GroundCover

  # The last cut shows a pale root curling back through the clods.
  defblock PrairieLoam do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {33, 21, 22},
                     h: {155, 103, 66},
                     b: {119, 74, 52},
                     m: {94, 56, 40},
                     s: {74, 44, 35},
                     d: {55, 34, 30},
                     r: {201, 148, 88},
                     t: {142, 90, 54}
                   },
                   drawing: """
                   ......oooo......
                   ....oohhbboo....
                   ..oobbbhmmbhoo..
                   obhbbmmbbhbbmbbo
                   ombbhbbrbbmbhmso
                   obmmbbrhhmbmsddo
                   obrbhmmbbsstsmso
                   ombrbbhmddtsmsdo
                   obmrhmsbstmssmso
                   obmbrrbmstdsmmdo
                   ommbsrmbdtmssddo
                   obmmbrbmssstmsoo
                   .oobrmmbmssmdoo.
                   ...oombmddsoo...
                   .....oomsoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     b: {114, 79, 57},
                     m: {100, 67, 51},
                     s: {89, 58, 47},
                     d: {78, 48, 42},
                     t: {128, 87, 56},
                     r: {143, 104, 71}
                   },
                   side: [
                     {7,
                      """
                      mmbbsmbm
                      bsmmmbbm
                      msmmbmss
                      mbbsdsmm
                      mmmsmbbb
                      ssbmmmsm
                      bmmmbssm
                      mbsmmmbm
                      """},
                     {5,
                      """
                      sbbmbmms
                      bmmmsmbb
                      mmsbmsmm
                      msmmmbsm
                      bmbbsmds
                      mssmmmbb
                      mmdbmsmm
                      bmsmmbbm
                      """},
                     {3,
                      """
                      mmbrmmss
                      bmrtmsmm
                      msrmmmbb
                      bmttrmbm
                      smmbtrms
                      mmbsrtmb
                      bssrtbmm
                      bmmtmmss
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock PrairieLoamGrass do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {33, 21, 22},
                     h: {155, 103, 66},
                     b: {119, 74, 52},
                     m: {94, 56, 40},
                     s: {74, 44, 35},
                     d: {55, 34, 30},
                     r: {201, 148, 88},
                     t: {142, 90, 54},
                     A: {207, 191, 85},
                     B: {238, 214, 123},
                     G: {158, 164, 61},
                     K: {99, 111, 46}
                   },
                   drawing: """
                   ......oooo......
                   ....ooABAGoo....
                   ..ooABAGAABBoo..
                   oAABGAAAABGAAAGo
                   oGBAAAABGBAAAGKo
                   oGGGABAGAAAGKKKo
                   oGhGGGGAAGKKsGKo
                   omGrGGGGKKtKmKdo
                   obGrhGsbKtmssmso
                   obmbrrbmstdsmmdo
                   ommbsrmbdtmssddo
                   obmmbrbmssstmsoo
                   .oobrmmbmssmdoo.
                   ...oombmddsoo...
                   .....oomsoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     b: {114, 79, 57},
                     m: {100, 67, 51},
                     s: {89, 58, 47},
                     d: {78, 48, 42},
                     t: {128, 87, 56},
                     r: {143, 104, 71},
                     L: {188, 183, 83},
                     G: {170, 168, 74},
                     K: {150, 154, 67},
                     S: {125, 133, 62},
                     A: {188, 176, 78},
                     B: {210, 195, 101}
                   },
                   top: [
                     {7,
                      """
                      AGAKGAAL
                      LGAAGAAG
                      GABAGKGA
                      GLAAGAGG
                      KGGAGAAL
                      AAGKGABG
                      AGGAGLAA
                      GALAAGKG
                      """},
                     {5,
                      """
                      GLAGAAKG
                      AAGAKGAA
                      AGKGAALA
                      GAABGAGA
                      LAAGKAGA
                      GKGAGLAG
                      GAABGAAL
                      AGAGAAGG
                      """},
                     {3,
                      """
                      AGAKGAAL
                      LGAAGAAG
                      GABBGKGA
                      GLLBGAAG
                      KGGGLABL
                      AAGKGLBG
                      AGGAGLGA
                      GALAAGKG
                      """}
                   ],
                   side: [
                     {7,
                      """
                      GLLGGLGL
                      KGGGLKGG
                      SSKGbmKK
                      mbSSdsSm
                      mmmsmbbb
                      ssbmmmsm
                      bmmmbssm
                      mbsmmmbm
                      """},
                     {5,
                      """
                      LGGLLGLG
                      KGKGGGKG
                      KmsKGSmm
                      SsmmSbsm
                      bmbbsmds
                      mssmmmbb
                      mmdbmsmm
                      bmsmmbbm
                      """},
                     {3,
                      """
                      GLGLGLLG
                      GGKKGGKG
                      SKrmmSKK
                      bSttrmbS
                      smmbtrms
                      mmbsrtmb
                      bssrtbmm
                      bmmtmmss
                      """}
                   ],
                   bottom: [
                     {7,
                      """
                      mmbbsmbm
                      bsmmmbbm
                      msmmbmss
                      mbbsdsmm
                      mmmsmbbb
                      ssbmmmsm
                      bmmmbssm
                      mbsmmmbm
                      """},
                     {5,
                      """
                      sbbmbmms
                      bmmmsmbb
                      mmsbmsmm
                      msmmmbsm
                      bmbbsmds
                      mssmmmbb
                      mmdbmsmm
                      bmsmmbbm
                      """},
                     {3,
                      """
                      mmbrmmss
                      bmrtmsmm
                      msrmmmbb
                      bmttrmbm
                      smmbtrms
                      mmbsrtmb
                      bssrtbmm
                      bmmtmmss
                      """}
                   ]
                 }
               },
               override: true
  end

  # Long plumes bend together, leaving a gap between the stalks.
  defblock DryGrass do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {197, 170, 80},
      icon: %Icon{
        palette: %{
          h: {255, 237, 161},
          p: {226, 188, 95},
          r: {169, 118, 48},
          g: {151, 148, 53},
          k: {98, 93, 43}
        },
        drawing: """
        ...........hh...
        ......hh..hpp...
        .....hhp.hppr...
        ..hh.hp..hpr....
        .hhp.pr..pr..hh.
        .hpp.r...r..hhp.
        .pr..g...g..hpr.
        ..r..g..g..pr...
        h.g..g..g..g..pp
        .p.g.pg.g.g..pg.
        .rp.gpg.g.g.pg..
        ..rg.gpgk.gpg..g
        ...rg.gpkggg.gg.
        ....rggpgkgggk..
        .....krgkkgkk...
        ......kkkkk.....
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          h: {253, 233, 162},
          p: {226, 188, 95},
          r: {179, 129, 52},
          g: {157, 152, 57},
          k: {109, 104, 42}
        },
        side: [
          {7,
           """
           xxxxxhhx
           xxhhxhpx
           xxhpxpxx
           xxpxxrxh
           pxrxxghp
           xpgxggpx
           xxggkgxg
           xxxkkkgx
           """},
          {5,
           """
           xxxhhxxx
           xxxppxxx
           xxxrxxhh
           xhxgxhpx
           xpxgxpxx
           pxrgxgxg
           xpgkgggx
           xxgkkkxx
           """},
          {3,
           """
           xxxxxxxx
           xxxxxxxx
           xxxhhxxx
           xxxpxxhp
           xpxgxxrx
           xxpgxggx
           gxxkgkxp
           xggkkkgx
           """}
        ]
      }
    }
  end

  defblock RedPoppy do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {208, 54, 35},
      icon: %Icon{
        palette: %{
          h: {255, 127, 70},
          r: {238, 58, 32},
          b: {171, 33, 33},
          d: {100, 26, 34},
          o: {50, 29, 40},
          l: {154, 171, 68},
          g: {91, 126, 47},
          k: {58, 83, 35}
        },
        drawing: """
        .........hh.rr..
        ........hrrhrrb.
        .......hrrroorrb
        .......brrroorrb
        ..hh.rr.brbrrbb.
        .hrrhrrb.bddbd..
        hrrroorb...g....
        brrroorb...g....
        .brrbrb...g..llg
        ..bddb....g.lgg.
        ....g..l.g.gg...
        .ll.g..glglg..lg
        ..ggkg..ggg.lgg.
        ....gkg.gkggg...
        .....gkkgkg.....
        ......kkk.......
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          h: {255, 118, 55},
          r: {235, 52, 33},
          b: {165, 31, 37},
          o: {51, 27, 38},
          l: {148, 165, 63},
          g: {87, 117, 43},
          k: {58, 83, 35}
        },
        side: [
          {7,
           """
           xxhrrxxx
           xxrorxxx
           xxbrbxhr
           xxxgxxrb
           xxxgxxgx
           xlgxggxl
           xxggkggx
           xxxkkxxx
           """},
          {5,
           """
           xxxxxxxx
           xxxxhhrr
           xxxxrorb
           xhrxxbbx
           xbbxxgxx
           xxgxlgxl
           lxggkggx
           xggkkxxx
           """},
          {3,
           """
           xxxxxxxx
           xxxxxxxx
           xhrrxxxx
           xrorxxlg
           xxbbxlgx
           lxxgxgxx
           xggkgglx
           xxxkkkxx
           """}
        ]
      }
    }
  end

  defblock BlueFlax do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {83, 146, 219},
      icon: %Icon{
        palette: %{
          p: {176, 220, 250},
          l: {108, 176, 247},
          b: {64, 111, 212},
          d: {48, 68, 154},
          y: {255, 223, 113},
          t: {125, 173, 94},
          g: {64, 121, 71},
          s: {42, 83, 62}
        },
        drawing: """
        .....pp.........
        ...ppll.pl......
        ...llllllb..pl..
        ....blylb..pllb.
        ...plbbbdb..bb..
        ...lbddbb..g....
        ......g...g.....
        ..pl..g..g..t...
        .plll..g.g.tg...
        lplybb.g.gtg....
        .lbdb..ggg...tg.
        ...g.t..gg.ttg..
        .t..g.t.gg.g....
        ..tg.ggtggg.....
        ...ggsgsgs......
        .....ssss.......
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          p: {153, 210, 250},
          l: {84, 155, 244},
          b: {58, 93, 201},
          y: {255, 229, 132},
          t: {119, 173, 91},
          g: {62, 121, 70},
          s: {45, 89, 61}
        },
        side: [
          {7,
           """
           xxxpxxxx
           xxlylxxx
           xxxbxxpl
           xpxtxxbb
           llbxgxgx
           xgtxggxt
           xxggsggx
           xxxssxxx
           """},
          {5,
           """
           xxxxxpxx
           xxxxlylx
           xplxxbxx
           xbbxxgxx
           xxtxtgxp
           txxggxlb
           xtxgsggx
           xxgssxxx
           """},
          {3,
           """
           xxxxxxxx
           xxxxxxxx
           xxplxxpx
           xxbbxlbx
           xxxgxtxx
           xtxgggxt
           xxggsggx
           xxxssxxx
           """}
        ]
      }
    }
  end

  # A single fallen leaf with a bright, drawn-out tip. The gaps show the ground.
  defblock RainkeeperLeaf do
    capability %Geometry{shape: %GroundCover{}}
    capability %Collision{shape: :none}
    capability %Surface{hooks: false}

    capability %Material{
      color: {70, 158, 136},
      icon: %Icon{
        palette: %{
          o: {24, 54, 56},
          s: {32, 93, 83},
          g: {46, 128, 105},
          t: {68, 169, 137},
          v: {166, 212, 107},
          p: {154, 239, 220},
          h: {236, 255, 237}
        },
        drawing: """
        ..............hh
        .............hp.
        ...........oppo.
        ........ootvto..
        ......ootgvtgo..
        .....otgtvtgso..
        ....otttvggtso..
        ...otgtvgtgsso..
        ..otttvgsggso...
        ..ogtvgsgsso....
        ..otvggssoo.....
        ..ovsssoo.......
        .ovoooo.........
        .vo.............
        vo..............
        ................
        """
      },
      texture: %Texture{
        palette: %{
          x: {255, 0, 255},
          s: {32, 93, 83},
          g: {46, 128, 105},
          t: {68, 169, 137},
          v: {166, 212, 107},
          p: {154, 239, 220},
          h: {236, 255, 237}
        },
        side: [
          {8,
           """
           xxxxxxxh
           xxxxxppx
           xxxttvgx
           xxtgvgsx
           xgtvgssx
           xgvsgsxx
           xvssxxxx
           vxxxxxxx
           """},
          {5,
           """
           xxxxxxhx
           xxxxppxx
           xxxtvgxx
           xxtvggxx
           xgtvssxx
           xgvsxxxx
           xxvxxxxx
           xxxxxxxx
           """}
        ]
      }
    }
  end

  # Long silver-brown bark plates part to show the orange wood beneath.
  trunk(UmbrellaTreeLog, UmbrellaTreeBark,
    palette: %{
      o: {40, 25, 27},
      l: {147, 117, 92},
      b: {127, 96, 78},
      s: {106, 78, 67},
      k: {85, 62, 57},
      t: {162, 104, 65},
      L: {133, 101, 84},
      B: {101, 72, 64},
      S: {73, 50, 47},
      K: {55, 34, 34},
      h: {255, 195, 105},
      m: {231, 139, 62},
      r: {187, 81, 39}
    },
    log: """
    ......oooo......
    ....oolhhloo....
    ..oolhmmmmhloo..
    olhhmmrrrrmmhhbo
    oblhmrmhhmrmhlso
    olsblhmmmmhlLSKo
    obskblbhhlBLBSKo
    obsklbbkLBSKLBSo
    olsklbsbBSKLLBSo
    obbsklblBSKLBKSo
    obbsklbsBKBLBSKo
    olbktbbsBKLBSSKo
    .oosklbbBSKLBoo.
    ...oobbsLBSoo...
    .....ookLoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oolbsloo....
    ..ooobbsklblboo.
    olbbsklblbsklbbo
    obsbsklbbsksblso
    olskbblbsklbLSKo
    olsklblbskBLBSKo
    obbsklblBSKLBSSo
    obbsklblBSKLBKSo
    olbktbbsBKBLBSKo
    obskblbsKBLBSSKo
    obsklbbsKLBLBSKo
    .oosklbbBSKLBoo.
    ...oobksLBSoo...
    .....oobBoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       lbskblbs
       lbskblbk
       bbsklbbk
       bbbsklbl
       slbsklbl
       slbktbbs
       blskblbs
       lbskblbs
       """},
      {5,
       """
       lbskblbs
       blskblbs
       blbsklbs
       slbbsklb
       ksttkslb
       bbskslbl
       blskblbs
       lbskblbs
       """},
      {2,
       """
       lbskblbs
       lbksblbs
       bkttlskl
       sktttkbl
       skttskbl
       bskkslbl
       blskblbs
       lbskblbs
       """}
    ],
    top: """
    sblssbls
    bhhmmmmk
    lhmrrrmk
    smrmhmml
    smrhhrmb
    bmmrrmhs
    kmmmmhhb
    slbsksls
    """
  )

  root(UmbrellaTreeRoot,
    palette: %{
      o: {40, 25, 27},
      l: {147, 117, 92},
      b: {127, 96, 78},
      s: {106, 78, 67},
      k: {85, 62, 57},
      t: {162, 104, 65},
      m: {231, 139, 62}
    },
    icon: """
    ................
    ......oooo......
    .....olmmbso....
    .....olbbkso....
    .....olbskso....
    ....olbsklbso...
    ....olbkslbso...
    ...olbksoblsso..
    ..olbksookblso..
    .olbso...okblso.
    olbso.....okbsso
    obso.......okbso
    osso........osso
    ooo..........ooo
    ................
    ................
    """,
    side: [
      {8,
       """
       lbskblbs
       bbsklbls
       sbskllbb
       lskblbsk
       skblbskb
       skblkslb
       bsktblbs
       lbskblbs
       """},
      {5,
       """
       lbskblbs
       blbsklbs
       kslbsklb
       bkslbskl
       btkblbsk
       bskslbbs
       blskbbss
       lbskblbs
       """}
    ]
  )

  branch(UmbrellaTreeBranch,
    palette: %{
      o: {40, 25, 27},
      l: {147, 117, 92},
      b: {127, 96, 78},
      s: {106, 78, 67},
      k: {85, 62, 57},
      t: {162, 104, 65},
      m: {231, 139, 62}
    },
    icon: """
    ................
    ................
    .....oo......oo.
    .oo.olso....olso
    olbo.olso..olso.
    .olboolbooolso..
    ..ollllllbbso...
    ...oossbblso....
    ......olbso.....
    ......olbso.....
    ......olbso.....
    ......olbso.....
    ......ommto.....
    .......ooo......
    ................
    ................
    """,
    side: [
      {8,
       """
       lbskblbs
       bsklbbsl
       llbbbskl
       bbssktbb
       skklblbs
       blbbbsks
       bbskblbb
       skblbsss
       """},
      {4,
       """
       blbsklbs
       lbskblbs
       sktblbsk
       ttklbbsl
       llbbsksb
       bbbskbls
       bbskblbs
       sklblbsk
       """}
    ]
  )

  # Paired leaflets fan outward from low, broad sprays.
  leaves(UmbrellaTreeLeaves,
    palette: %{
      o: {37, 51, 36},
      k: {72, 97, 49},
      s: {91, 115, 51},
      g: {115, 134, 55},
      l: {142, 154, 63},
      h: {192, 186, 81},
      p: {182, 124, 52}
    },
    icon: """
    ......oooo......
    ....oolglhoo....
    ..oolhlglglhloo.
    .ohlgllglglglho.
    ogllglgllhlgllgo
    ollglllgllggssgo
    oggglggglgssgkko
    osggglglggksggso
    ogllgllgsksgssko
    ossgggssgsgkkgso
    ollglllgkggssgko
    oggggspssgkggkko
    .ooggspgkkssgoo.
    ...oogpsggkoo...
    .....ooskoo.....
    .......oo.......
    """,
    side: [
      {7,
       """
       slglgksg
       gggsggsg
       kglglggk
       sksskgsl
       glgkglgg
       gsgggkss
       lglgglgs
       kskssgkg
       """},
      {5,
       """
       glsgkslg
       sggsgggs
       kslglglg
       gskggssk
       lglggksg
       sgsggsgl
       glgslggg
       ksksgskg
       """},
      {2,
       """
       slglgksg
       gggsggsg
       kglglggk
       sksskgsp
       glgkglgp
       gsgggkps
       lglgglgs
       kskssgkg
       """}
    ]
  )

  defblock UmbrellaTreeFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {107, 133, 53},
      icon: %Icon{
        palette: %{
          k: {52, 77, 44},
          s: {66, 101, 51},
          g: {100, 130, 51},
          l: {147, 160, 62},
          h: {192, 186, 81},
          p: {182, 124, 52}
        },
        drawing: """
        .......k........
        ...ll..k..hl....
        ..hlgg.k.gglh...
        .....sgkgs......
        .hlg...k...glh..
        ..ggsskksksgg...
        ......skks......
        ..hlgs.k.sglh...
        ...ggsskssgg....
        .......k.p......
        ...llg.k.plg....
        ....ggskspg.....
        ......gkgp......
        ......sg.p......
        .......s........
        ................
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          k: {72, 97, 49},
          s: {91, 115, 51},
          g: {115, 134, 55},
          l: {142, 154, 63},
          p: {182, 124, 52}
        },
        side: [
          {8,
           """
           xxxkxxxx
           xlgkglxx
           xxxkxxxl
           lgskgggx
           xxxkxxxx
           xlgsggxx
           xxxsxxxx
           xxxxgxxx
           """},
          {5,
           """
           xxxxkxxx
           xxlskglx
           xxxkxxxx
           lgskgslx
           xxxkpxxx
           xlgspglx
           xxxspxxx
           xxgxxxxx
           """},
          {2,
           """
           xxxxxkxx
           xxxlgksl
           xxxskxxx
           xlgkgslx
           xxskxxxx
           xlgsgxxx
           xxsxxxxx
           xxxxxxxx
           """}
        ]
      }
    }
  end
end
