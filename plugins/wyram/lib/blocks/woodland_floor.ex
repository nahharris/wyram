defmodule Wyram.Blocks.WoodlandFloor do
  @moduledoc """
  What lies and grows below the Woodland canopy: its soils and rocks, thin covers, plants,
  and the loose leaf sprays at the edge of each crown.

  The Puffcap of the same woods is in `Wyram.Blocks.Surfaces`.
  """
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Collision, Geometry, Material, Surface, Tags}
  alias Wyram.Shape.{Layer, Spray}

  # Bodies and hooks pass through a spray. In all their textures `x` is the key of the empty pixels.
  defblock LooseSpray, template: true do
    capability %Geometry{shape: %Spray{}}
    capability %Collision{shape: :none}
    capability %Surface{hooks: false}
  end

  # Plants

  defblock Bluebell do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {72, 104, 158},
      icon: %Icon{
        palette: %{
          t: {38, 78, 40},
          g: {66, 116, 50},
          h: {116, 164, 72},
          d: {28, 36, 104},
          B: {46, 66, 182},
          P: {76, 110, 230},
          L: {138, 170, 250}
        },
        drawing: """
        .......hhhg.....
        .....hhg..gg....
        ..hhhg.....gg...
        .hg.gg.....dLd..
        .gd..gg...dLPBd.
        .dLd..g...dLPBd.
        dLPBd.gg..LPPBBd
        dLPBd.hggg.d.d..
        LPPBBd.g.gdLd...
        .d.d...g.dLPBd..
        .h....tg.LPPBBdh
        .hg...tg..d.d.hg
        ..hgg.tgg...hhg.
        ...hggtgghhhgt..
        ....tggtggggt...
        .....tttttt.....
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          t: {38, 78, 40},
          g: {66, 116, 50},
          h: {116, 164, 72},
          B: {46, 66, 182},
          P: {76, 110, 230},
          L: {138, 170, 250}
        },
        side: [
          {6,
           """
           xxgggxxx
           xxghxgxx
           xLLgxPPx
           xPBggBBx
           xxxgLPxx
           hgxgBBxh
           xthggxgx
           xxgttgxx
           """},
          {5,
           """
           xxxxxxxx
           xxxggxxx
           xxgxgLLx
           xLPxgBPx
           xBBxggxh
           hxxhgxgx
           xxhgggxx
           xxxgtxxx
           """},
          # Three bells on one bent stem.
          {4,
           """
           xxhggxxx
           xgxxxgxx
           LPxxLPxx
           PBxgPBxx
           xxgLPxhx
           xhgPBhxx
           xxgghgxx
           xxtgtxxx
           """}
        ]
      }
    }
  end

  defblock Bracken do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {96, 134, 52},
      icon: %Icon{
        palette: %{
          o: {34, 48, 22},
          s: {62, 92, 34},
          g: {92, 132, 46},
          l: {138, 176, 66},
          h: {176, 206, 92},
          m: {112, 92, 42},
          c: {184, 108, 48},
          k: {112, 62, 32}
        },
        drawing: """
        .lh..........hl.
        ..lgh.l..l.hgl..
        lh.lgl.l..lgl.hl
        .lgglgl..lglggl.
        ...sgglllggs....
        lhl.sggllggs.lhl
        .lgglsglgs.lggl.
        ..sggggmgsgggs..
        lh..sssmgss..cck
        .lggl.gmg.l.ckkc
        ..sgglgmlgs.ck.c
        ...ssggmgs..ckcc
        .lhl.sgmgl..kc..
        ..sgggmmggskc...
        ....ssommkkc....
        ......okko......
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {62, 92, 34},
          g: {92, 132, 46},
          l: {138, 176, 66},
          m: {112, 92, 42},
          c: {184, 108, 48},
          k: {112, 62, 32}
        },
        side: [
          {6,
           """
           lxlxxlxl
           xglxxlgx
           lxgllgxl
           xlgxxglx
           lxlgglxc
           xlgsmgcx
           xxlmgsxx
           xxxmmxxx
           """},
          # One broad frond, and a tip that is still curled.
          {5,
           """
           xxxlxxxx
           xxlglxxx
           lgxgxglx
           xxlglxxx
           lggmgglx
           xxsmsxcc
           lggmlxkc
           xxxmmkxx
           """},
          {4,
           """
           xxxxxxlx
           xlxxxlgl
           lglxlgxx
           xxgllglg
           lglgmsxx
           xxsgmglx
           xkcsmxxx
           xxkmmxxx
           """}
        ]
      }
    }
  end

  defblock Reed do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {144, 154, 84},
      icon: %Icon{
        palette: %{
          s: {88, 104, 50},
          g: {128, 146, 68},
          l: {172, 184, 98},
          j: {216, 208, 142},
          b: {128, 82, 48},
          p: {178, 128, 76},
          k: {84, 52, 34}
        },
        drawing: """
        ......p.........
        .....pbk........
        .....pbk....p...
        .p...pbk...pbk..
        pbk..pbk...pbk..
        pbk...lg...pbk..
        .lg...lg....lg..
        .lg.l.lg....lg..
        .jjl..jj..l.lg..
        .lgl..lgsl..jj..
        .lgs..lgs...lg..
        .lg...lg...llg..
        .jj.l.jj..l.lg..
        .lg.ssgg..s.jj..
        .gss.sgs..ssgs..
        .ss...ss....ss..
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {88, 104, 50},
          g: {128, 146, 68},
          l: {172, 184, 98},
          j: {216, 208, 142},
          b: {128, 82, 48},
          p: {178, 128, 76}
        },
        side: [
          {6,
           """
           xpxxxxxx
           xbxxxpxx
           xbxxxbxl
           xlxpxbxg
           xgxbxlxg
           xjxlxgxj
           xgxgxjxg
           xgxjxgxs
           """},
          # A long leaf leaves the joint.
          {5,
           """
           xxxpxxxx
           xpxbxxpx
           xbxbxxbx
           xlxlxllx
           xglgxxgx
           xjxjxxjx
           xgxgglgx
           xsxgxxsx
           """},
          {4,
           """
           xxxxxpxx
           xlxxxbxx
           xgxpxbxx
           xgxbxlxl
           xjxlxgxg
           xgxglgxj
           xgxjxjxg
           xsxgxgxs
           """}
        ]
      }
    }
  end

  # It follows the wet seams in red clay.
  defblock PottersStar do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {190, 194, 164},
      icon: %Icon{
        palette: %{
          o: {44, 62, 40},
          s: {64, 98, 54},
          g: {96, 138, 68},
          l: {146, 180, 98},
          w: {252, 250, 240},
          v: {214, 212, 206},
          u: {166, 166, 172},
          y: {240, 188, 66},
          z: {192, 130, 42}
        },
        drawing: """
        ....wu..........
        ....wv..........
        ...uwwu.....w...
        wwwwwwwwvu..wv..
        uvwwyywwu.wwwwwv
        ..uwyzwu..uwyzwu
        ..wwwvwv...wwvv.
        .wwvu.vwv.wv..vv
        .vu..o.uv...s...
        .....sg.....s...
        .ll...s....sg.l.
        .sggl.sg.l.sogg.
        ..ssgggsggls.gs.
        ....osggggsogs..
        .....osggssgo...
        ......ooooo.....
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {64, 98, 54},
          g: {96, 138, 68},
          l: {146, 180, 98},
          w: {252, 250, 240},
          v: {206, 206, 204},
          y: {240, 188, 66}
        },
        side: [
          {6,
           """
           xxwxxxxx
           wwywwxxx
           xwwvxxwx
           xwxvxwyw
           xxsxxxvx
           lxgxlxgx
           xlggxlsx
           xxlgssxx
           """},
          {5,
           """
           xxxxxwxx
           xxxwwyww
           xwxxwwvx
           wywxwxvx
           xvxxxsxx
           xsxlxgxl
           xglxggsx
           xxsggsxx
           """},
          # Only one is open.
          {3,
           """
           xxxxxxxx
           xxxwxxxx
           xwwywwxx
           xxwwvxwx
           xxwxvxvx
           xlxsxxgx
           xxggxlgx
           xxxsgsxx
           """}
        ]
      }
    }
  end

  # Thin shelves that hand the drops down to each other. They are too thin for a step.
  defblock RainComb do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {214, 178, 122},
      icon: %Icon{
        palette: %{
          o: {74, 48, 32},
          b: {166, 104, 50},
          t: {206, 148, 78},
          h: {232, 188, 118},
          c: {250, 238, 206},
          g: {190, 160, 120},
          d: {204, 228, 234},
          e: {134, 172, 188}
        },
        drawing: """
        .....oooooo.....
        ...oobbbbbboo...
        ..obbtttttttboo.
        .obtthhhhhhtttbo
        .cchhhcchhhcchcc
        ..gcccggcccggcg.
        ..oooobbbo..d...
        .obbbtttttbo.e..
        obttthhhhhttbo..
        cchhcchhhcchhcc.
        .gccggcccggccg..
        ..d.oobbboood...
        ..eobbtttttbbo..
        ...cchhhcchhhcc.
        ....gcccggcccg..
        ......d....e....
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          b: {166, 104, 50},
          t: {214, 158, 86},
          c: {250, 238, 206},
          g: {184, 152, 112},
          d: {184, 214, 224}
        },
        side: [
          {6,
           """
           xxbbbxxx
           xbtttbbx
           cctccctc
           xgxbbbdx
           xxbtttbx
           xcctcccc
           bbbbgxdx
           cctccxxx
           """},
          {5,
           """
           xxxbbbxx
           xbbtttbx
           cctccctc
           xdbbbgxx
           xbtttbxx
           cccctccx
           xxgbbbbx
           xdxcctcc
           """},
          # A shelf is missing, and the drop falls past the gap.
          {2,
           """
           xxbbbbxx
           xbttttbx
           cctccctc
           xgxxgxdx
           xxxxxxxx
           xxbbbxdx
           xbtttbbx
           cctccctc
           """}
        ]
      }
    }
  end

  defblock Hookberry do
    template Wyram.Blocks.LooseSpray
    capability %Surface{hooks: false, slowing: 0.5}, override: true

    capability %Material{
      color: {84, 82, 58},
      icon: %Icon{
        palette: %{
          o: {30, 30, 26},
          r: {168, 54, 44},
          q: {112, 34, 36},
          k: {222, 120, 88},
          s: {40, 78, 40},
          g: {70, 120, 50},
          l: {122, 166, 72},
          p: {58, 34, 82},
          v: {98, 62, 132},
          w: {184, 156, 214}
        },
        drawing: """
        ..rrrr..........
        .rq..rrk..rrrr..
        .r....qrr.r..qr.
        .qr.k..qrrr...q.
        ...ll...qrq..qr.
        ..lggl..rrgg....
        .lglggs.rq..vp..
        .gggsgs.rqgvwpo.
        ..gsgs.krq.pvpo.
        ....s.lgrq..oo..
        .ll..lggrqgvp...
        lgglggs.rqvwpo..
        gggsgs..rqpvpo..
        .sgs..s.rq.oo.s.
        ..s.lgs.rqgs.gs.
        ....sssrqqsssss.
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          r: {168, 54, 44},
          q: {112, 34, 36},
          s: {40, 78, 40},
          g: {70, 120, 50},
          l: {122, 166, 72},
          p: {58, 34, 82},
          v: {120, 82, 156}
        },
        side: [
          {6,
           """
           xrrrxxxx
           rxxrrxxx
           qlxxrglx
           lggxrxgx
           xgsrqxvp
           xxlgrgpp
           xlggrvpx
           xxsxqpxx
           """},
          {5,
           """
           xxxxrrrx
           xlxrrxxr
           lggrxlxq
           xgsqlggx
           xvxrxgsx
           ppgrglxx
           xpvrrggx
           xppqxsxx
           """},
          # No fruit yet.
          {3,
           """
           xxrrrxxx
           xrrxqrxl
           xqxlxqgg
           xxggrxsx
           lxsrqlxx
           gglrgglx
           xsgrgsxx
           xxxqxxxx
           """}
        ]
      }
    }
  end

  defblock WoodlandGrass do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {88, 134, 60},
      icon: %Icon{
        palette: %{
          o: {30, 50, 26},
          d: {50, 84, 38},
          g: {80, 126, 52},
          l: {118, 164, 72},
          h: {164, 198, 104},
          w: {206, 190, 128}
        },
        drawing: """
        .........w......
        ....h...wl...h..
        ....h....l...h..
        ....l.w..l..hl..
        .h..lwl..l..l...
        .hl.gl.l.g.hl..h
        ..l.gg.l.g.lg.hl
        ..lh.g.lhg.g..l.
        h.gl.gl.gg.g.lg.
        lh.g.gl.gdlg.g..
        .l.gldg.gdgd.g.h
        .glggdglgdgdlglg
        ..ggdgdgdgdggdg.
        ..dgdgdgddgdgdd.
        ...ddgdddgddddo.
        ....oooooooooo..
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          d: {50, 84, 38},
          g: {80, 126, 52},
          l: {118, 164, 72},
          h: {164, 198, 104},
          w: {206, 190, 128}
        },
        side: [
          {6,
           """
           xxxxhxxx
           xhxxlxxx
           xlxxgxhx
           xgxlgxlx
           lxgxgxgl
           xgggdxgx
           xdgdggdx
           xxdgdgdx
           """},
          {6,
           """
           xxxxxxhx
           xxhxxxlx
           xxlxhxgx
           hxgxlglx
           lgxgxgxh
           xggxggxg
           xdgggdgx
           xxdgddxx
           """},
          # Gone to seed.
          {3,
           """
           xxwxxxxx
           xwlxxwxx
           xxlxxlwx
           xhgxxlxx
           xlgxlgxl
           xxggxggx
           xdgdggdx
           xxddgdxx
           """}
        ]
      }
    }
  end

  # The loose edge of the crowns. Each hangs together in any place around its leaves.

  defblock MantleOakFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {96, 126, 54},
      icon: %Icon{
        palette: %{
          o: {34, 50, 26},
          s: {66, 96, 42},
          g: {92, 124, 50},
          l: {124, 152, 66},
          h: {168, 192, 92},
          c: {108, 72, 40},
          k: {70, 46, 30},
          y: {204, 150, 74},
          w: {236, 196, 120}
        },
        drawing: """
        .......cc.......
        ..hh...ck..hl...
        .hllo..ck.hllgo.
        .olglo.ckhlglgso
        hlglgs.ckolgsgo.
        olgsgso.kclsgs..
        .ogsgscckkoooo..
        ..ooookcck......
        ..hl...ck.kkk...
        .hllgo.ckckyyk..
        hlglglockoowyyo.
        olgsglskk..yyo..
        hlgsgsoock..o...
        ogssgo.hlgo.....
        .oooo.hlgsgo....
        ......ogsso.....
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {66, 96, 42},
          g: {92, 124, 50},
          l: {124, 152, 66},
          c: {104, 70, 40},
          y: {204, 150, 74}
        },
        # Broad round lobes.
        side: [
          {7,
           """
           xllxcxxx
           lggscxll
           xgsxclgg
           xxcccggs
           llxcxxsx
           lggcxllx
           xgsxlggs
           xxxxxgsx
           """},
          {6,
           """
           xxcxxllx
           llcxlggs
           lggcxgsx
           xgsccxxx
           xxxclxll
           xllxcggs
           lggsxgsx
           xgsxxxxx
           """},
          # A pair of acorns.
          {2,
           """
           xxxcxllx
           xllclggs
           lggcxgsx
           xgscccxx
           xxxcxccc
           xllxxyxy
           lggsxxxx
           xgsxxxxx
           """}
        ]
      }
    }
  end

  defblock WhiteBirchFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {146, 172, 78},
      icon: %Icon{
        palette: %{
          o: {74, 92, 38},
          s: {106, 144, 60},
          g: {144, 178, 74},
          l: {182, 206, 100},
          h: {226, 234, 136},
          t: {84, 66, 60},
          k: {210, 178, 98},
          m: {164, 126, 62}
        },
        drawing: """
        ........t.......
        ...h....t...h...
        ..hlg...t..hlg..
        ..olgst.t.tolgs.
        ....o..tttt..o..
        .h.....tt.......
        hlg...t.t..h....
        olgst.t.t.hlg...
        ..o..tt.ttolgs..
        ..h..t..t...o...
        .hlg.t.kt.h.....
        .olgtt.k.thlg...
        ...o.t.m.tolgs..
        ....h..k....o...
        ...hlg.m........
        ....os..........
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {106, 144, 60},
          g: {144, 178, 74},
          l: {182, 206, 100},
          t: {84, 66, 60},
          k: {210, 178, 98}
        },
        # Small leaves with a lot of sky between them.
        side: [
          {7,
           """
           xxlxtxxl
           xlgstxlg
           xxsxtxxs
           lxxtxlxx
           gsxtlgsx
           xxtxxsxx
           xltxxxlx
           xgsxxlgs
           """},
          {6,
           """
           lxxtxxxx
           gsxtxlxx
           xxxttgsx
           xlxtxxxl
           lgstxxlg
           xsxxtxxs
           xxxltxxx
           xxlgsxxx
           """},
          # Catkins.
          {3,
           """
           xxtxxlxx
           lxtxlgsx
           gstttsxx
           xxkxtxxl
           xlkxtxlg
           lgkxkxxs
           xsxxkxxx
           xxxxkxxx
           """}
        ]
      }
    }
  end

  defblock CopperHazelFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {122, 138, 64},
      icon: %Icon{
        palette: %{
          o: {28, 48, 27},
          s: {74, 114, 50},
          g: {102, 146, 62},
          l: {138, 176, 78},
          h: {176, 206, 108},
          c: {204, 116, 60},
          k: {138, 70, 38},
          y: {236, 196, 88},
          z: {190, 140, 54}
        },
        drawing: """
        ..........cc....
        ...hh.hh.ck.....
        ..hllghlgck.....
        ..lglgglgsccc...
        ..olggsgsck.yz..
        ...olgsgock.zy..
        ....ogsock..yz..
        .cccco.ck...zy..
        .yz..ccck.hh.hh.
        .zy...ckchllglgo
        .yz...ck.lglggso
        .zy...ck.olggso.
        .yz..ck...olgo..
        .....ck....oo...
        ....ck..........
        ....k...........
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {74, 114, 50},
          g: {102, 146, 62},
          l: {138, 176, 78},
          c: {196, 108, 56},
          y: {236, 196, 88},
          z: {190, 140, 54}
        },
        # Hearts on copper twigs.
        side: [
          {6,
           """
           xcxxlxlx
           xcxlgggs
           xccxggsx
           xxcxxsxx
           xxclxlxx
           xclgggsx
           xcxggsxx
           xxxxsxxx
           """},
          {5,
           """
           lxlxxcxx
           gggsxcxx
           xgsxccxx
           xxsccxlx
           xxxclggg
           xlxlcggs
           lgggsxsx
           xxgsxxxx
           """},
          # Hanging catkins.
          {4,
           """
           xcxxlxlx
           ccclgggs
           yxcxggsx
           zxcxxsxx
           yxcccccx
           zxcxyxyx
           xxcxzxzx
           xxxxyxxx
           """}
        ]
      }
    }
  end

  defblock FlagAlderFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {78, 104, 68},
      icon: %Icon{
        palette: %{
          o: {22, 40, 32},
          s: {56, 90, 56},
          g: {80, 120, 70},
          l: {112, 150, 88},
          h: {144, 178, 112},
          t: {66, 50, 44},
          k: {38, 28, 28},
          r: {164, 92, 54}
        },
        drawing: """
        ................
        ..hhl..hhl..hhl.
        .hllgohllgohllgo
        .lgggslgggslgggs
        .osgsoosgsoosgso
        tttttttttttttt..
        ..krk...tt..krk.
        ..kkk...tt..kkk.
        .hhl..hhlt.hhl..
        hllgohllgohllgo.
        lgggslgggslgggs.
        osgsoosgsoosgso.
        ..tttttttttttttt
        ...krk.t...krk..
        ...kkk.t...kkk..
        .......k........
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {56, 90, 56},
          g: {80, 120, 70},
          l: {112, 150, 88},
          t: {66, 50, 44},
          k: {38, 28, 28},
          r: {150, 84, 50}
        },
        # Blunt leaves in level tiers, with button cones below.
        side: [
          {7,
           """
           xllxxllx
           lggslggs
           xgsxxgsx
           ttttttxx
           xxllxtll
           xlggslgg
           xxgsxxgs
           xxtttttt
           """},
          {5,
           """
           xxllxxll
           xlggslgg
           xxgstxgs
           xxxttttt
           xllxtxxx
           lggsxllx
           xgsxlggs
           tttttgsx
           """},
          {4,
           """
           xllxxllx
           lggslggs
           tttttttx
           xrxxtxrx
           xkllxtkx
           xlggslgs
           xxtttttt
           xxxrxxxr
           """}
        ]
      }
    }
  end

  defblock RedWillowFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {144, 136, 82},
      icon: %Icon{
        palette: %{
          s: {86, 114, 60},
          g: {122, 150, 78},
          l: {162, 184, 108},
          h: {206, 216, 168},
          r: {182, 74, 54},
          d: {128, 42, 42},
          w: {226, 224, 206}
        },
        drawing: """
        ..r....r....r...
        ..rl...rl..lr...
        .lrgl.lrg.lgrh..
        .grsg.grsggsrl..
        hgr.shgr.s.lrgl.
        lsrl.lsrl.hgrsg.
        g.rgl..rg.gsr.s.
        s.rsg.wrsg..rl..
        .hr.s.wrl.s.rg..
        .gr..h.rg..hrs..
        .srl.g.dsl.gd...
        ..dg.s.d.g.s....
        .hds..hd.s......
        .g....g.........
        .s....s.........
        ................
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {86, 114, 60},
          g: {122, 150, 78},
          l: {162, 184, 108},
          r: {182, 74, 54},
          d: {128, 42, 42},
          w: {226, 224, 206}
        },
        # Whips that hang down, some of them to the next block.
        side: [
          {6,
           """
           xrxxrxxr
           xrlxrxlr
           lrgxrlgr
           grsgrgsr
           srxsrsxr
           xrlxrxlr
           lrgxdlgd
           gdsxxgsx
           """},
          {6,
           """
           xrxxrxrx
           lrxxrlrx
           grlgrgrl
           srgsrsrg
           xrsxrlds
           ldxlrgxx
           gxxgdsxx
           sxxsxxxx
           """},
          # Silver catkins.
          {3,
           """
           xxrxxrxx
           xlrxwrxx
           xgrlwrlx
           xsrgxrgx
           xwrsxrsx
           xwdxlrxx
           xxdxgdxx
           xxxxsxxx
           """}
        ]
      }
    }
  end

  defblock WingMapleFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {122, 146, 72},
      icon: %Icon{
        palette: %{
          s: {80, 118, 52},
          g: {110, 152, 64},
          l: {146, 184, 82},
          a: {232, 158, 72},
          t: {146, 140, 134},
          k: {92, 88, 86},
          c: {234, 112, 92},
          d: {178, 70, 66}
        },
        drawing: """
        .....a..........
        ....lgl.......tk
        .a..lgs..a...tk.
        .llllggggs..tk..
        ..lglggggs.tk...
        ...lggggs..tk...
        ..llggggss.tk...
        .agss.k.sgatk...
        .....kttttttk...
        .....k....tk.a..
        ....dd....tkllg.
        ..cccddccc.agggs
        .cccd..dccc.lggs
        cccd....dccc.s.s
        ccd......dcc....
        .d........d.....
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {80, 118, 52},
          g: {110, 152, 64},
          l: {146, 184, 82},
          a: {232, 158, 72},
          t: {134, 128, 122},
          c: {234, 112, 92},
          d: {178, 70, 66}
        },
        # Five points on each leaf.
        side: [
          {6,
           """
           xxaxxtxx
           lxgxltxx
           xgggxtxx
           ggsggtax
           xgtttlgl
           xsxstggg
           xxxxtgsg
           xxxxxsxs
           """},
          {5,
           """
           xtxxxaxx
           xtxlxgxl
           xtxxgggx
           xttggsgg
           xatxgtgx
           lgltttsx
           gggxxxxx
           sxsxxxxx
           """},
          # A pair of winged seeds.
          {4,
           """
           xxaxxtxx
           lxgxltxx
           xgggxtxx
           ggsggtxx
           xgxtttxx
           xsxxdxxx
           xxccdccx
           xccxxxcc
           """}
        ]
      }
    }
  end

  defblock SeamElmFringe do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {106, 124, 78},
      icon: %Icon{
        palette: %{
          o: {38, 56, 40},
          s: {72, 94, 57},
          g: {100, 124, 70},
          l: {134, 154, 90},
          h: {166, 190, 128},
          t: {116, 108, 102},
          k: {74, 68, 68},
          w: {216, 220, 152},
          u: {176, 178, 118}
        },
        drawing: """
        ............h...
        ....h......hlh..
        ...hlh....hlgl..
        ..hlgl.t.hlgsgo.
        ..lgsgot.lgsgo..
        .hlsgo.t.ogso...
        .lgsgs.ktt.o....
        ..ogs..kt....h..
        ...ott.kt...hlh.
        ..h..ttkt.thlgl.
        .hlh..kkttlgsgo.
        hlgl...ktlgsgs..
        lgsgottkt.ogo...
        .ogso.kk.ww.....
        ..o..kt.wuuw....
        .....k...ww.....
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          s: {72, 94, 57},
          g: {100, 124, 70},
          l: {134, 154, 90},
          t: {104, 96, 92},
          w: {216, 220, 152}
        },
        # Toothed leaves on twigs that sweep up.
        side: [
          {7,
           """
           xxxxxxlx
           xlxxxlgl
           lglxxggs
           xggtxtsx
           lsxxtxxx
           xxxtxlgx
           xltxlgsl
           lgsxxgsx
           """},
          {6,
           """
           xxlxxxxx
           xlglxxlx
           xggsxlgl
           xxsxtxgs
           lxxxtxsx
           glxtxlxx
           sgttlglx
           xsxtxgsx
           """},
          # Round, papery seeds.
          {3,
           """
           xxxxxwwx
           xlxxwwxx
           lglxtwxx
           xggtxxlx
           xsxtxlgl
           xwwtxggs
           wwxttxsx
           xxxtxxxx
           """}
        ]
      }
    }
  end

  # Thin covers

  defblock LeafLitter do
    template Wyram.Blocks.Solid
    capability %Geometry{shape: %Layer{height: 1}}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {48, 32, 24},
                     e: {68, 46, 34},
                     d: {108, 66, 36},
                     r: {146, 88, 44},
                     m: {182, 124, 58},
                     h: {216, 168, 92},
                     a: {126, 78, 40},
                     c: {90, 56, 34}
                   },
                   drawing: """
                   ................
                   ................
                   ................
                   ........h.......
                   ......ohmo......
                   ....oormmdoohh..
                   ..oomhdrdemmmdo.
                   ohmmmrdemhddrrho
                   oadrrdhmmrdehmdo
                   .oomdemrdrmmrco.
                   ..hmmodhmmdcoo..
                   .oorrdaeccoo....
                   ....o.ooo.......
                   ................
                   ................
                   ................
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     e: {58, 41, 33},
                     d: {104, 66, 38},
                     r: {138, 86, 44},
                     m: {172, 118, 58},
                     h: {204, 156, 86}
                   },
                   # Curled leaves with the dark soil between them.
                   top: [
                     {6,
                      """
                      hmrehhme
                      mmredmmr
                      rrdehmrd
                      eddmhded
                      hmedredh
                      mmrdehmm
                      rrdehmmr
                      dedermrd
                      """},
                     {5,
                      """
                      dehhmred
                      edmmrdeh
                      hmerrdhm
                      mmrdedmr
                      mrdehhrd
                      ddehmmre
                      ehmdmrde
                      hmrderdd
                      """},
                     # Fresh gold ones.
                     {2,
                      """
                      hhmehhhe
                      hmmedhmm
                      mmrdhmmd
                      eddhhmed
                      hhedmrdh
                      hmmdehhm
                      mmrdhhmr
                      dedemmrd
                      """}
                   ],
                   side: """
                   rmdrhmdr
                   rmdrhmdr
                   rmdrhmdr
                   rmdrhmdr
                   rmdrhmdr
                   rmdrhmdr
                   rmdrhmdr
                   rmdrhmdr
                   """,
                   bottom: """
                   dredrded
                   erddedrd
                   ddredded
                   dedrddre
                   rddeddrd
                   deddrded
                   ddredder
                   edrdeddr
                   """
                 }
               },
               override: true
  end

  defblock CushionMoss do
    template Wyram.Blocks.Solid
    capability %Geometry{shape: %Layer{height: 1}}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {36, 52, 22},
                     h: {184, 208, 92},
                     l: {146, 180, 64},
                     g: {112, 150, 50},
                     s: {82, 116, 40},
                     k: {58, 86, 32},
                     r: {190, 106, 54}
                   },
                   drawing: """
                   ................
                   ................
                   ......r.........
                   ......r...r.....
                   .....oooo.r.....
                   ...oohhlloooo...
                   ..ohhllggohhlo..
                   .ohllgohhohllgo.
                   ohllgohhllogggso
                   olggsohllggoossk
                   osgskollggsogsko
                   .ossoogggssosko.
                   ..oo.oosskkooo..
                   .......oooo.....
                   ................
                   ................
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     h: {158, 190, 72},
                     l: {130, 166, 56},
                     g: {104, 142, 46},
                     s: {78, 112, 38},
                     k: {56, 84, 32},
                     r: {176, 98, 50}
                   },
                   # Round cushions, lit on one side.
                   top: [
                     {7,
                      """
                      ghllgskg
                      lhllggsl
                      lllggskh
                      gggsskll
                      sskkglhl
                      klhlggll
                      ghllggsg
                      sggsskks
                      """},
                     {5,
                      """
                      skgllgsk
                      glhhllgs
                      glhlllgs
                      gllllggk
                      sgllggsk
                      kssggskl
                      hlkkskgh
                      llgsglll
                      """},
                     # Spore stalks.
                     {2,
                      """
                      ghllgskg
                      lrllggsl
                      lllgrskh
                      gggsskll
                      sskkgrhl
                      krhlggll
                      ghllggrg
                      sggsskks
                      """}
                   ],
                   side: """
                   sglgsglk
                   sglgsglk
                   sglgsglk
                   sglgsglk
                   sglgsglk
                   sglgsglk
                   sglgsglk
                   sglgsglk
                   """
                 }
               },
               override: true
  end

  # A mat of grass and roots. The soil stays behind.
  defblock CutTurf do
    template Wyram.Blocks.Solid
    capability %Geometry{shape: %Layer{height: 2}}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {28, 34, 22},
                     u: {140, 180, 84},
                     t: {106, 150, 66},
                     v: {80, 122, 54},
                     g: {86, 128, 56},
                     i: {62, 98, 44},
                     a: {104, 78, 56},
                     b: {74, 54, 42},
                     w: {196, 174, 134},
                     c: {78, 58, 44},
                     e: {54, 40, 33},
                     y: {158, 138, 104}
                   },
                   drawing: """
                   ................
                   ................
                   ......oooo......
                   ....oottutoo....
                   ..ootuttttvtoo..
                   ottvttttuttttuto
                   ogtttutttttvttio
                   oagguttvttutiico
                   owabgggttiiiceyo
                   oabwaaggiiceycco
                   .oobawabceycyoo.
                   ...oowabcyeoo...
                   .....ooacoo.....
                   .......oo.......
                   ................
                   ................
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     a: {78, 120, 54},
                     b: {90, 134, 60},
                     c: {64, 102, 48},
                     d: {116, 158, 74},
                     l: {78, 58, 45},
                     e: {52, 38, 32},
                     w: {184, 162, 124}
                   },
                   top: [
                     {8,
                      """
                      abacbdab
                      bdababca
                      cabbacbb
                      abcabdba
                      badabbac
                      bbacabab
                      acbabdba
                      dbabcaab
                      """},
                     {6,
                      """
                      babdacba
                      acbabbab
                      babcabda
                      dbabbaca
                      abcadbab
                      bababcab
                      cadbbaba
                      abbacabd
                      """}
                   ],
                   # The cut edge is two pixels high. Each pair of lines shows it whole.
                   side: """
                   abacbdab
                   lwelwlew
                   abacbdab
                   lwelwlew
                   abacbdab
                   lwelwlew
                   abacbdab
                   lwelwlew
                   """,
                   # Pale roots that held on to the soil.
                   bottom: [
                     {4,
                      """
                      lwllewll
                      llwwlwel
                      elwlwlll
                      wwlllwwl
                      lewllelw
                      llwwllww
                      lwlewwll
                      wlllelwl
                      """},
                     {3,
                      """
                      llewllwl
                      wwllwwle
                      llwwllwl
                      lewllelw
                      wllwwlll
                      lwelwlww
                      llwllwel
                      elwwlllw
                      """}
                   ]
                 }
               },
               override: true
  end

  # The edge of the brook, a little lower than the ground next to it.
  defblock WetMud do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}
    capability %Geometry{shape: %Layer{height: 7}}
    capability %Surface{slowing: 0.3}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {28, 25, 23},
                     u: {168, 174, 170},
                     t: {104, 95, 81},
                     v: {80, 72, 61},
                     n: {62, 55, 47},
                     h: {108, 98, 82},
                     a: {82, 73, 61},
                     b: {64, 57, 48},
                     c: {60, 53, 46},
                     i: {76, 68, 58},
                     e: {44, 39, 35}
                   },
                   drawing: """
                   ................
                   ......oooo......
                   ....oottvtoo....
                   ..oottuuttnvoo..
                   ottvnnttttvnttto
                   oattttvnntttuuco
                   ohaatuuttvnnccio
                   oahaaaattccciceo
                   oaahhaaacccceico
                   obaaahhacciiccco
                   oabbaaaaiiccceeo
                   oaaabbaacccceeco
                   .ooaaabbceecccoo
                   ...oobaacccoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     m: {78, 70, 59},
                     l: {92, 83, 70},
                     d: {62, 55, 47},
                     k: {46, 41, 37},
                     w: {130, 132, 126}
                   },
                   # Soft folds with water in them.
                   top: [
                     {6,
                      """
                      mllmmdmm
                      lmmddkdm
                      mddkwwkd
                      dkwwkddm
                      mddddmll
                      lmmmmllm
                      mllmddmm
                      mmddkwdm
                      """},
                     {5,
                      """
                      mdkwkdmm
                      mmdddmll
                      llmmmllm
                      mmllmmdd
                      ddmmddkw
                      wkddkwwk
                      kdmmddkd
                      dmllmmdm
                      """},
                     # Somebody stepped here.
                     {1,
                      """
                      mllmmdmm
                      lmlllmdm
                      mldddlmd
                      mldkklmm
                      mldwwlll
                      mldkklmm
                      mmldlmmm
                      mmmlmddm
                      """}
                   ],
                   side: [
                     {5,
                      """
                      mllmmmll
                      mmmllmmm
                      dmmmmdmm
                      mddmmmdd
                      mmmddmmm
                      lmmmmdkm
                      mmdmmmmd
                      kdmmkddm
                      """},
                     {4,
                      """
                      lmmllmmm
                      mmlmmmll
                      mdmmddmm
                      dmmdmmmd
                      mmdmmllm
                      mkdmmmmm
                      mmmmddmm
                      dmkdmmkd
                      """},
                     # Water runs out of it.
                     {1,
                      """
                      mllmwmll
                      mmmlwlmm
                      dmmmwdmm
                      mddmdwdd
                      mmmddwmm
                      lmmmmdwm
                      mmdmmmwd
                      kdmmkdwm
                      """}
                   ]
                 }
               },
               override: true
  end

  # Soils and rocks

  # Woodland grass over the same dark earth as Forest Loam.
  defblock WoodlandTurf do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {24, 26, 18},
                     u: {140, 180, 84},
                     t: {106, 150, 66},
                     v: {80, 122, 54},
                     w: {238, 232, 206},
                     g: {86, 128, 56},
                     i: {62, 98, 44},
                     h: {94, 70, 54},
                     a: {72, 52, 41},
                     b: {52, 38, 31},
                     c: {54, 40, 33},
                     j: {68, 50, 40},
                     e: {38, 28, 24}
                   },
                   drawing: """
                   ......oooo......
                   ....ootutvoo....
                   ..oottttuttuoo..
                   otuttvtttttvttuo
                   ogttutttwttuttio
                   oggguttvttutiiio
                   ogagggguviiiicio
                   ogaagaggiicijcco
                   oahaaaagicccccjo
                   oaaabahaccjccaco
                   obaaaaaaccccecco
                   oaahabaacjcccceo
                   .ooaaahaccecjoo.
                   ...oobaacccoo...
                   .....ooaeoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     a: {78, 120, 54},
                     b: {90, 134, 60},
                     c: {64, 102, 48},
                     d: {116, 158, 74},
                     w: {236, 230, 202},
                     r: {158, 104, 52},
                     l: {70, 51, 40},
                     s: {55, 40, 33},
                     e: {40, 29, 25},
                     m: {92, 69, 53}
                   },
                   top: [
                     {8,
                      """
                      abacbdab
                      bdababca
                      cabbacbb
                      abcabdba
                      badabbac
                      bbacabab
                      acbabdba
                      dbabcaab
                      """},
                     {6,
                      """
                      babdacba
                      acbabbab
                      babcabda
                      dbabbaca
                      abcadbab
                      bababcab
                      cadbbaba
                      abbacabd
                      """},
                     # Small white flowers.
                     {1,
                      """
                      abacbdab
                      bdawabca
                      cabbacbb
                      abcabdwa
                      bwdabbac
                      bbacabab
                      acbawdba
                      dbabcaab
                      """},
                     # Leaves that the wind left.
                     {1,
                      """
                      abacbdab
                      brrbabca
                      cabracbb
                      abcabdba
                      badabbac
                      bbacarab
                      acbabrra
                      dbabcaab
                      """}
                   ],
                   side: [
                     {5,
                      """
                      bdabbadb
                      abcabacb
                      cacblcab
                      lclscllc
                      lllmllsl
                      slmlllle
                      lllllmll
                      melsllll
                      """},
                     {4,
                      """
                      adbabdab
                      bacbabca
                      acabcacb
                      slcllclc
                      lmlllsll
                      lllellml
                      lslmllll
                      lllllsle
                      """},
                     # A longer tuft hangs over the edge.
                     {2,
                      """
                      bdabbadb
                      abcabbcb
                      cacbacab
                      lclcbclc
                      lllmcasl
                      slmllcle
                      lllllmll
                      melsllll
                      """}
                   ],
                   bottom: """
                   lldllmll
                   slllllel
                   llmlllls
                   lesllmll
                   llllssll
                   mllsllle
                   llelllml
                   slllmlls
                   """
                 }
               },
               override: true
  end

  defblock SandyLoam do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {58, 40, 25},
                     u: {240, 226, 192},
                     t: {182, 142, 94},
                     v: {160, 121, 77},
                     h: {172, 131, 84},
                     a: {146, 108, 67},
                     b: {120, 87, 54},
                     q: {214, 194, 154},
                     c: {116, 84, 52},
                     i: {134, 98, 61},
                     p: {180, 158, 120},
                     e: {92, 65, 41}
                   },
                   drawing: """
                   ......oooo......
                   ....oottvtoo....
                   ..oottuttttvoo..
                   otvttttttvtttuto
                   oattuttvtttttvco
                   ohaattttuttticco
                   oaabaahtvccicpco
                   oaqaaaaacccccceo
                   oaaaahabcicecico
                   ohabaaaacccccpco
                   oaaaaqaaepccicco
                   obaahaaaccccccco
                   .ooaaabaiccecoo.
                   ...ooqaaccioo...
                   .....ooaeoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     l: {150, 112, 70},
                     s: {168, 129, 84},
                     d: {130, 95, 59},
                     e: {106, 76, 48},
                     q: {220, 202, 164}
                   },
                   # Pale grains of quartz.
                   side: [
                     {6,
                      """
                      llsllldl
                      dllqllls
                      llllsldl
                      sldlllll
                      llllellq
                      lqsllldl
                      dllllsll
                      lldlllle
                      """},
                     {6,
                      """
                      lllsldll
                      sqlllllq
                      lldlllsl
                      lelllldl
                      lllslqll
                      dllllles
                      lsldllll
                      lllllsdl
                      """},
                     # A lens of coarser sand.
                     {2,
                      """
                      llsllldl
                      dlllllls
                      llsssqll
                      ssqsssss
                      lsssqssl
                      ldlsslll
                      dlllllel
                      lqllsldl
                      """},
                     # Pebbles.
                     {1,
                      """
                      llsllldl
                      dqqlllls
                      lsqelldl
                      leelllll
                      lllllqsl
                      ldlllsel
                      sllqllll
                      lldlllde
                      """}
                   ]
                 }
               },
               override: true
  end

  # Iron red, and smooth where the brook cut it.
  defblock RedClay do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {62, 20, 19},
                     u: {226, 138, 108},
                     t: {190, 88, 65},
                     v: {166, 70, 52},
                     h: {184, 82, 61},
                     a: {158, 62, 47},
                     b: {126, 45, 37},
                     c: {124, 45, 37},
                     i: {146, 57, 44},
                     e: {96, 32, 29},
                     w: {220, 190, 154},
                     y: {180, 146, 116}
                   },
                   drawing: """
                   ......oooo......
                   ....ooutttoo....
                   ..oottttttvvoo..
                   otttvvttuutttvto
                   oattttttttttttco
                   ohaatvvttttuiico
                   oahhaaattiicccco
                   oaaaahhaccciiceo
                   owbbaaaacccceeyo
                   oawwbbaacceeyyco
                   oaaawwbbeeyyccco
                   obbaaawwyycccceo
                   .oobbaaacccceoo.
                   ...oobaacceoo...
                   .....oobeoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     r: {158, 63, 47},
                     s: {172, 74, 55},
                     h: {192, 94, 70},
                     d: {136, 51, 40},
                     k: {108, 38, 32},
                     w: {206, 176, 140}
                   },
                   side: [
                     {6,
                      """
                      rrrssrrr
                      rrrrrrrr
                      shhsrrrr
                      rrrrddrr
                      rrrrrkdd
                      rrsrrrrr
                      ddrrrrsh
                      rkdrrrrr
                      """},
                     {6,
                      """
                      rrrrrrss
                      rsrrrrrr
                      rrrrshhs
                      ddrrrrrr
                      rkddrrrr
                      rrrrrrrr
                      rrssrrdd
                      rrrrrrkr
                      """},
                     # Flakes that are coming off.
                     {3,
                      """
                      rrrssrrr
                      rhhhhrrr
                      rhssskrr
                      rrkkkkrr
                      rrrrrrrr
                      srrhhhhr
                      rrrhsssk
                      rrrrkkkr
                      """},
                     # A thin seam of pale silt.
                     {1,
                      """
                      rrrssrrr
                      rrrrrrrr
                      rrrrrsss
                      wwrrrdww
                      dwwwwwwd
                      rdddddrr
                      rrrrrrsh
                      rkdrrrrr
                      """}
                   ],
                   top: [
                     {6,
                      """
                      rrsrrrrr
                      rrrrrssr
                      srrdrrrr
                      rrrrrrrr
                      rrshsrrd
                      rrrrrrrr
                      drrrrsrr
                      rrrsrrrr
                      """},
                     # Dry enough to crack.
                     {2,
                      """
                      rrkrrrrr
                      rrkrrssr
                      srdkrrrk
                      kkkrkkkd
                      rrshkrrr
                      rrrrkrrr
                      drrrdksr
                      rrrsrkrr
                      """}
                   ]
                 }
               },
               override: true
  end

  # Sharp chips of the pale bedrock uphill.
  defblock GraniteGravel do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {50, 45, 47},
                     w: {206, 205, 206},
                     t: {185, 183, 184},
                     p: {188, 176, 173},
                     g: {157, 155, 157},
                     k: {117, 115, 119},
                     h: {182, 180, 180},
                     a: {164, 161, 163},
                     q: {168, 156, 155},
                     b: {134, 132, 134},
                     n: {106, 105, 109},
                     i: {158, 156, 157},
                     c: {142, 140, 142},
                     r: {146, 135, 135},
                     e: {117, 115, 119}
                   },
                   drawing: """
                   ......oooo......
                   ....oowtkgoo....
                   ..ootkppwktwoo..
                   owtkwtkpgktkppto
                   oakppktwtkwtkgco
                   ohankgtkppktnico
                   oanhabkwtrnccneo
                   oqqnahhniincrrno
                   onqbnhanicenrnco
                   ohhnqqnbncciniio
                   oabnnqbarrnccneo
                   onhhannhrnicenco
                   .oonahabnciinoo.
                   ...oobnqrneoo...
                   .....oonnoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     b: {167, 164, 165},
                     w: {193, 191, 192},
                     p: {175, 163, 161},
                     g: {146, 144, 146},
                     k: {113, 112, 115},
                     n: {100, 99, 103}
                   },
                   side: [
                     {6,
                      """
                      wkbbnpkw
                      bbkbgkpp
                      kgnkwwnb
                      ppkbwbkg
                      npgkkgnk
                      wkkpbbkb
                      wbnkbgnw
                      kgkwknkb
                      """},
                     {6,
                      """
                      bgkwwknp
                      knbwbkpp
                      ppkngkbk
                      pgkbbknw
                      nkwwbgkb
                      bknwkkpk
                      bbgknppg
                      gkkbbnkw
                      """},
                     # One larger piece.
                     {3,
                      """
                      wkbbnpkw
                      bbkkgkpp
                      kkwwbknb
                      pkwbpbkg
                      nkbpbgnk
                      wkkbggkb
                      wbnkkknw
                      kgkwpnkb
                      """}
                   ]
                 }
               },
               override: true
  end

  # Rounded stones of many colors that the brook brought from elsewhere.
  defblock Cobbles do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {36, 33, 32},
                     n: {58, 52, 47},
                     w: {236, 226, 204},
                     x: {198, 186, 164},
                     s: {132, 146, 158},
                     z: {92, 104, 118},
                     y: {212, 172, 118},
                     j: {162, 124, 80},
                     r: {184, 104, 76},
                     q: {128, 68, 52},
                     g: {164, 160, 152},
                     f: {116, 112, 107}
                   },
                   drawing: """
                   ......oooo......
                   ....oowwnsoo....
                   ..oonwwxnsssoo..
                   osssnnnyynnnggno
                   onsssnyyyjnggffo
                   owwnnnyjjnnnfnno
                   owxxnrrnnnzznyjo
                   onxnrrrqnzzznjjo
                   osnnrqqnjnznnnno
                   osssnqnyjjnnffqo
                   oszznnnnjjnfffqo
                   onznyyngnnnffnno
                   .oonyjnfgfnnnoo.
                   ...oonnffnzoo...
                   .....oonnoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     n: {62, 56, 50},
                     w: {222, 211, 188},
                     x: {186, 174, 152},
                     s: {122, 135, 147},
                     z: {90, 101, 114},
                     y: {196, 156, 104},
                     j: {154, 118, 77},
                     r: {168, 94, 69},
                     q: {126, 68, 53},
                     g: {154, 150, 142},
                     f: {118, 114, 108}
                   },
                   side: [
                     {5,
                      """
                      nwwwnssn
                      wwwxnssz
                      wwxxnszz
                      nxxnnnnn
                      nnnyyyng
                      rrnyyjjn
                      rqnyjjjn
                      qnnnjjng
                      """},
                     {5,
                      """
                      ssnnggnn
                      szngggfn
                      znngggfw
                      nrrngffn
                      rrrqnnnn
                      rrqqnssn
                      nqqnsssz
                      ynnnnzzn
                      """},
                     {4,
                      """
                      nyyynnrr
                      yyyjjnrq
                      nyjjnnnn
                      nnnnsssn
                      nggnsssz
                      gggfszzz
                      ggffnzzn
                      nffnnnnw
                      """}
                   ]
                 }
               },
               override: true
  end

  # Warm beds, one on top of the other. All drawings part at the same heights.
  defblock Sandstone do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {84, 58, 34},
                     u: {248, 230, 188},
                     t: {230, 202, 150},
                     v: {212, 178, 122},
                     s: {224, 194, 140},
                     a: {204, 168, 112},
                     d: {158, 118, 72},
                     i: {186, 150, 98},
                     c: {166, 130, 82},
                     e: {124, 90, 54}
                   },
                   drawing: """
                   ......oooo......
                   ....ootuttoo....
                   ..oottttvvttoo..
                   ouuttvvtttttuuto
                   osttttttuutttvio
                   oassvvttttvtiico
                   oaaasssttiiiccco
                   odaaaassiicccceo
                   osddaadacccceeio
                   oassddaacceeiico
                   oaaassddeeiiccco
                   odaadassiicceceo
                   .oodaaaacccceoo.
                   ...oodaacceoo...
                   .....oodeoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     b: {204, 169, 114},
                     s: {218, 187, 133},
                     h: {234, 209, 160},
                     d: {182, 145, 92},
                     k: {150, 113, 70},
                     r: {176, 110, 66}
                   },
                   side: [
                     {6,
                      """
                      sshsssss
                      bbbbbsbb
                      bbdbbbbb
                      kddkkddk
                      shhsssss
                      sbbbssbb
                      bbbbbbdb
                      kkddkkkd
                      """},
                     # Beds that wind laid at a slant.
                     {5,
                      """
                      sssshhss
                      bbbbbbbb
                      bsbbbbdb
                      ddkkkddk
                      hssssshh
                      bbsssbbb
                      dbbbssbb
                      kkkddkkd
                      """},
                     # A band of iron.
                     {2,
                      """
                      sshsssss
                      bbbbbsbb
                      rrbbbrrr
                      krrrrrdk
                      shhsssss
                      sbbbssbb
                      bbbbbbdb
                      kkddkkkd
                      """}
                   ],
                   top: [
                     {6,
                      """
                      sbsssbss
                      ssssssbs
                      bsshssss
                      ssssssss
                      ssbsssdb
                      sssssbss
                      hssbssss
                      sssssshs
                      """},
                     # The edge of a worn bed.
                     {4,
                      """
                      ssssshss
                      sbssssss
                      ssshhhss
                      hhhdddhh
                      dddbbbdd
                      bbbbsbbb
                      bsbbbbbs
                      bbbbbbbb
                      """}
                   ]
                 }
               },
               override: true
  end

  # Dark and flat. It parts along close seams.
  defblock Slate do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {24, 28, 36},
                     u: {146, 162, 174},
                     t: {108, 121, 134},
                     v: {90, 102, 115},
                     h: {104, 117, 130},
                     a: {80, 91, 104},
                     d: {50, 57, 69},
                     i: {80, 91, 104},
                     c: {60, 69, 81},
                     e: {38, 44, 54}
                   },
                   drawing: """
                   ......oooo......
                   ....oottttoo....
                   ..oouttttvvvoo..
                   otttuuttvvvtttto
                   ohttttuuttttttio
                   oahhvtttuuttiico
                   odaahhhttiiicceo
                   ohddaahhiicceeio
                   oahhddaacceeiico
                   odaahhddeeiicceo
                   oaddaahhiicceeco
                   odaaddaacceecceo
                   .oodaaddeecceoo.
                   ...oodaacceoo...
                   .....oodeoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     b: {76, 86, 99},
                     m: {90, 101, 114},
                     h: {112, 125, 138},
                     d: {62, 70, 83},
                     k: {44, 50, 61}
                   },
                   side: [
                     {6,
                      """
                      mmmhhmmm
                      bbbbbbbb
                      kkkddkkk
                      mhmmmmmm
                      bbbbbdbb
                      dkkkkkkd
                      mmmmmhhm
                      kddkkkkk
                      """},
                     {6,
                      """
                      hmmmmmmh
                      bbbdbbbb
                      dkkkkkkd
                      mmmmhhmm
                      bbbbbbbb
                      kkddkkkk
                      mmhmmmmm
                      kkkkkddk
                      """},
                     # A flake split off.
                     {2,
                      """
                      mmmhhmmm
                      bbbbbbbb
                      kkkddkkk
                      mkddddkm
                      bkddddkb
                      dhhhhhhd
                      mmmmmhhm
                      kddkkkkk
                      """}
                   ],
                   top: [
                     {6,
                      """
                      mmmmmmbm
                      mmbmmmmm
                      mmmmmmmm
                      hhmmmmmb
                      mmhhhmmm
                      bbbmmhhh
                      bbbbbbbb
                      mmmmbmmm
                      """},
                     {5,
                      """
                      mmmbmmmm
                      mmmmmmhm
                      mbmmmhdm
                      mmmmhdbm
                      mmmhdbbm
                      mmmhdbmm
                      bmmmmmmm
                      mmmmmbmm
                      """}
                   ]
                 }
               },
               override: true
  end

  # Pale stone with narrow dark joints, where water goes down.
  defblock Limestone do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {76, 74, 68},
                     u: {248, 247, 238},
                     t: {230, 228, 215},
                     v: {212, 209, 194},
                     k: {128, 123, 111},
                     h: {222, 219, 205},
                     a: {204, 200, 185},
                     b: {184, 180, 164},
                     n: {104, 100, 91},
                     c: {164, 160, 146},
                     i: {180, 176, 161},
                     e: {140, 136, 124}
                   },
                   drawing: """
                   ......oooo......
                   ....oottutoo....
                   ..oottttttkvoo..
                   ottuttttkkttttuo
                   oattttkkttvtttco
                   ohaakkttuttticco
                   oahanaattciccceo
                   oaaanaaacccnccco
                   onnaanhaccnnccno
                   obannaaaicnccnno
                   oaaaannaccnnncco
                   ohabaannnnnccico
                   .ooaaahanccecoo.
                   ...oobaancioo...
                   .....ooaeoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     b: {212, 208, 193},
                     w: {228, 225, 212},
                     s: {194, 190, 174},
                     g: {168, 163, 148},
                     j: {116, 111, 101}
                   },
                   # The level joint meets that of the next block.
                   side: [
                     {6,
                      """
                      wwbbbbsb
                      bbbbwbbb
                      bsbbbbbb
                      bbbbbbwb
                      bbjjgbbb
                      jjgwwjjj
                      wbbbbbww
                      bbbsbbbb
                      """},
                     # An upright joint crosses it.
                     {5,
                      """
                      bbbjwbbb
                      wbbjbbsb
                      bbbgjbbb
                      bsbbjwbb
                      bbbbjbbj
                      jjjgjjjg
                      wwbjwbbw
                      bbbjbbbb
                      """},
                     # A shell from an older sea.
                     {1,
                      """
                      wwbbbbsb
                      bbgwgwgb
                      bbgwgwgb
                      bbbgwgbb
                      bbbbgbbb
                      jjgwbjjj
                      wbbbbbww
                      bbbsbbbb
                      """}
                   ],
                   top: [
                     {6,
                      """
                      bwbbbbbs
                      bbbbwbbb
                      bbsbbbbb
                      wbbbbbwb
                      bbbbsbbb
                      bbwbbbbb
                      sbbbbbbw
                      bbbbwbbb
                      """},
                     {3,
                      """
                      bwbjbbbs
                      bbbjwbbb
                      bbsgjbbb
                      wbbbjbwb
                      bbbbjgbb
                      bbwbbjbb
                      sbbbbjbw
                      bbbbgjbb
                      """}
                   ]
                 }
               },
               override: true
  end
end
