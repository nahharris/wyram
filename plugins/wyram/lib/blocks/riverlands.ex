defmodule Wyram.Blocks.Riverlands do
  @moduledoc """
  Deposits of the river and the plants at the water's edge.
  Wetlands uses the same flood silt. The woods come from Woodland.
  """
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Material, Tags}

  # Fine layers settle in slack water. A thin pale seam bends around a buried pebble.
  defblock FloodSilt do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {31, 31, 38},
                     u: {158, 149, 133},
                     t: {125, 122, 117},
                     v: {107, 103, 102},
                     h: {127, 121, 113},
                     a: {97, 94, 93},
                     b: {76, 74, 78},
                     c: {69, 69, 75},
                     i: {89, 86, 88},
                     e: {50, 52, 60},
                     w: {175, 155, 128},
                     y: {133, 119, 105}
                   },
                   drawing: """
                   ......oooo......
                   ....oottvtoo....
                   ..ootttttuttoo..
                   ottutvtttttvttto
                   ohuttttvttttutio
                   oaahttutttvticco
                   obbaaahttviicceo
                   ohhbbbaaccceeeco
                   oahhhhbbieeiiico
                   owwaahhhiiiccyyo
                   obbwwwaaccyyycco
                   oaabbbwwyycceeeo
                   .ooaabbbceeccoo.
                   ...ooahacicoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     a: {105, 99, 94},
                     b: {94, 89, 87},
                     d: {83, 79, 81},
                     h: {117, 110, 102},
                     w: {132, 121, 108},
                     p: {144, 134, 117}
                   },
                   side: [
                     {7,
                      """
                      aaaahhaa
                      habbaaaa
                      bbbabbbb
                      ahhaaaaa
                      wwwhhahw
                      bbbwwwwb
                      aabbbbaa
                      baaaaabb
                      """},
                     {6,
                      """
                      aahhhhaa
                      aaaabbaa
                      bbbbbabb
                      ahhhaaah
                      whhhhwww
                      bwwwwbbb
                      babbbaab
                      baaaaaab
                      """},
                     {2,
                      """
                      aaahaaaa
                      abbbbaaa
                      bbaabbbb
                      aahpphaa
                      wwadbdww
                      bbwwwwbb
                      aabbbbaa
                      baaaaaab
                      """}
                   ],
                   top: [
                     {7,
                      """
                      aaaahaaa
                      hahaaabb
                      aaabbaaa
                      baaaaaha
                      ahhaaaaa
                      aaaahhha
                      aabbaaaa
                      haaaaaba
                      """},
                     {5,
                      """
                      aabbbaaa
                      baaaahha
                      aahhaaaa
                      aaaaaaaa
                      hhhaaaab
                      aaaabbba
                      aaaaaaah
                      aahhaaha
                      """},
                     {2,
                      """
                      aaaabaaa
                      haaaahha
                      aaahpaaa
                      aahbaaaa
                      baaaahha
                      aaaaabba
                      ahhaaaaa
                      aaabaaha
                      """}
                   ]
                 }
               },
               override: true
  end

  # Blue-green blades and pale seed tips. Lowercase pixels and the bottom
  # preserve the weighted drawings of bare silt, even around the pebble.
  defblock FloodSiltGrass do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {31, 31, 38},
                     U: {161, 192, 108},
                     T: {107, 162, 84},
                     V: {83, 141, 82},
                     G: {78, 132, 78},
                     I: {53, 96, 68},
                     h: {127, 121, 113},
                     a: {97, 94, 93},
                     b: {76, 74, 78},
                     c: {69, 69, 75},
                     i: {89, 86, 88},
                     e: {50, 52, 60},
                     w: {175, 155, 128},
                     y: {133, 119, 105}
                   },
                   drawing: """
                   ......oooo......
                   ....ooTUTToo....
                   ..ooTTTVTTTUoo..
                   oTVTUTTUTTVTTUTo
                   oGTTTTVTTUTTTTIo
                   oGGGTUTTTTTVIIIo
                   oGaGGGGUTVIIcIIo
                   ohGbbGGGIIcIeGco
                   oahhhGbbIeiIiico
                   owwaahhhiiiccyyo
                   obbwwwaaccyyycco
                   oaabbbwwyycceeeo
                   .ooaabbbceeccoo.
                   ...ooahacicoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     A: {86, 132, 73},
                     B: {96, 142, 74},
                     C: {76, 121, 69},
                     D: {113, 155, 80},
                     E: {65, 103, 62},
                     a: {105, 99, 94},
                     b: {94, 89, 87},
                     d: {83, 79, 81},
                     h: {117, 110, 102},
                     w: {132, 121, 108},
                     p: {144, 134, 117}
                   },
                   side: [
                     {7,
                      """
                      BADABBAB
                      ABBCACBA
                      CbBAEbCC
                      EhhCaaaE
                      wwwhhahw
                      bbbwwwwb
                      aabbbbaa
                      baaaaabb
                      """},
                     {6,
                      """
                      ABDABADB
                      BCABACBA
                      bCEbBCbA
                      aEhhaEaC
                      whhhhwww
                      bwwwwbbb
                      babbbaab
                      baaaaaab
                      """},
                     {2,
                      """
                      DBABABBA
                      BACAABCA
                      ACaabCBA
                      CEhpphEa
                      wwadbdww
                      bbwwwwbb
                      aabbbbaa
                      baaaaaab
                      """}
                   ],
                   top: [
                     {7,
                      """
                      ABBAACAA
                      ABDAACCB
                      AABBAAAB
                      CAAABBAA
                      BAACABBD
                      BCCAAAAB
                      AAABBACA
                      BAABDABA
                      """},
                     {6,
                      """
                      ACAAABBA
                      BAABBDBA
                      BBAABAAA
                      CAAACAAB
                      BDCACCAA
                      ABAAABBA
                      AABBBDAA
                      CAABAACA
                      """},
                     {2,
                      """
                      ABABACBA
                      BCAABBCA
                      AABEEBAC
                      BCEahEBA
                      ABEabCAB
                      BACECABA
                      CABABDBA
                      ABDAACBB
                      """}
                   ],
                   bottom: [
                     {7,
                      """
                      aaaahaaa
                      hahaaabb
                      aaabbaaa
                      baaaaaha
                      ahhaaaaa
                      aaaahhha
                      aabbaaaa
                      haaaaaba
                      """},
                     {5,
                      """
                      aabbbaaa
                      baaaahha
                      aahhaaaa
                      aaaaaaaa
                      hhhaaaab
                      aaaabbba
                      aaaaaaah
                      aahhaaha
                      """},
                     {2,
                      """
                      aaaabaaa
                      haaaahha
                      aaahpaaa
                      aahbaaaa
                      baaaahha
                      aaaaabba
                      ahhaaaaa
                      aaabaaha
                      """}
                   ]
                 }
               },
               override: true
  end

  # Finer than the brook's cobbles. Warm chips and white quartz in slate grit.
  defblock RiverGravel do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {35, 34, 38},
                     n: {70, 64, 61},
                     d: {58, 55, 58},
                     p: {202, 189, 164},
                     w: {238, 228, 202},
                     s: {153, 162, 166},
                     b: {104, 114, 123},
                     a: {158, 143, 119},
                     c: {114, 103, 93},
                     r: {193, 103, 68},
                     q: {146, 73, 52}
                   },
                   drawing: """
                   ......oooo......
                   ....oonswpoo....
                   ..oowwnbpanroo..
                   ospnppnaassnqnso
                   obsnsnwwnnbnppbo
                   onrnbnppssnaanco
                   opqnaqnabnnbdcbo
                   oancwwnnbnddppdo
                   onssnpnqdnqdcndo
                   onbbnrqndnbbdsbo
                   oawnnapnacdbdndo
                   onpnssncndppdcco
                   .oonabnncddcboo.
                   ...oonrqdbdoo...
                   .....ooncoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     n: {97, 91, 85},
                     a: {134, 123, 109},
                     c: {114, 104, 94},
                     p: {152, 139, 119},
                     w: {178, 166, 143},
                     s: {133, 136, 135},
                     b: {104, 110, 118},
                     r: {145, 108, 84},
                     q: {119, 91, 75}
                   },
                   side: [
                     {5,
                      """
                      ccaaccnb
                      capancsb
                      ncannbsc
                      bnccaccc
                      sbcapnnb
                      nncapcsb
                      ccnbnccc
                      anbsbnca
                      """},
                     {5,
                      """
                      bcncaacb
                      cnnappcn
                      csrcancb
                      bqccnnss
                      ncccbnab
                      pcnssbcc
                      accnbnca
                      bcncaacn
                      """},
                     {4,
                      """
                      csbncaac
                      bbncapac
                      ncaacccn
                      cpcsbcnb
                      canbcnss
                      nbnccacc
                      bsscpaac
                      ccnnccnc
                      """},
                     {2,
                      """
                      cnaccncs
                      bbppcnnb
                      srcncncc
                      bqnbbscr
                      ccnssbqr
                      apcnncnb
                      caccbsnc
                      cnbcnscc
                      """}
                   ]
                 }
               },
               override: true
  end

  # Pale ripples trail off into individual bright grains.
  defblock QuartzSand do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {73, 59, 46},
                     w: {255, 248, 217},
                     t: {242, 225, 190},
                     u: {225, 204, 171},
                     h: {238, 218, 179},
                     a: {214, 192, 156},
                     b: {192, 166, 132},
                     c: {164, 140, 115},
                     i: {186, 161, 130},
                     e: {145, 122, 104}
                   },
                   drawing: """
                   ......oooo......
                   ....ootwttoo....
                   ..oottttuuttoo..
                   ottwwwuuttttwwto
                   ohuutttttwwtuuio
                   oaahhtwwttuuccio
                   oahaahhtuiicccio
                   oaabaaaaciccieco
                   ohaaahbaicicccco
                   obaahaaaccciccio
                   oahbabahcceccico
                   oaaaahbaiccicceo
                   .ooahaaacicceoo.
                   ...oobaacicoo...
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     a: {219, 199, 165},
                     b: {210, 189, 157},
                     c: {198, 176, 148},
                     h: {230, 212, 177},
                     w: {239, 226, 196}
                   },
                   side: [
                     {7,
                      """
                      ahaaabaa
                      aaabaaha
                      baaaabaa
                      haahaacb
                      aaaabbba
                      baaaahaa
                      ahabaaaa
                      aaaaabah
                      """},
                     {6,
                      """
                      aabaaaha
                      abaaaaba
                      aaawhbaa
                      haabaaha
                      aabaaaba
                      abcaaaha
                      aaaaabaa
                      haabaaaa
                      """},
                     {2,
                      """
                      aahaabaa
                      baaaahaa
                      aahaahaa
                      baahhaab
                      haaaaaha
                      abbcccbb
                      baaabaaa
                      aaahaaba
                      """}
                   ],
                   top: [
                     {6,
                      """
                      aabaaaah
                      ahaahhha
                      aahhbbba
                      hhbbaaah
                      bbaaaaba
                      aaahaahh
                      ahaahhbb
                      baahbaaa
                      """},
                     {6,
                      """
                      ahaaabaa
                      aaaahaaa
                      aahaahhw
                      ahhhhbba
                      hbbbaaaa
                      baaaahaa
                      aahaabaa
                      aaabaaah
                      """},
                     {3,
                      """
                      ahaaaaba
                      baawhaaa
                      haaaabha
                      aabaaaah
                      aahwwhba
                      abaabbaa
                      aaaahaaa
                      haabaaaa
                      """}
                   ]
                 }
               },
               override: true
  end

  # Scarlet rods spring from a single dark stool. Keep daylight between them.
  defblock RedOsier do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {171, 61, 44},
      icon: %Icon{
        palette: %{
          t: {81, 38, 39},
          d: {120, 38, 43},
          r: {192, 44, 45},
          h: {234, 82, 53},
          p: {253, 164, 90},
          l: {158, 180, 81},
          g: {99, 137, 61},
          s: {65, 96, 51}
        },
        drawing: """
        .......p......l.
        ....l..hr....lg.
        ..p.lg.hr...gs..
        ..hr.gsrd..hr...
        l.hr..phd..hd.l.
        lg.rd..rd.pr.lg.
        .gsrd..hd.rdgs..
        ..phd..rd.hr.p..
        p..hr..pd.rdhr..
        hr.rd..hr.drd...
        .hr.rd.rd.hr..p.
        ..hrhd.rd.rd.hr.
        ...drd.hdrd.hr..
        ....trdrdrdrd...
        .....tdrdtdt....
        ......ttttt.....
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          t: {81, 38, 39},
          d: {120, 38, 43},
          r: {192, 44, 45},
          h: {234, 82, 53},
          p: {253, 164, 90},
          l: {158, 180, 81},
          g: {99, 137, 61}
        },
        side: [
          {6,
           """
           xxxpxxxl
           xlxrxxgx
           pxghxhxx
           xhrdxrxl
           xrhxrhgx
           hxdxrdxx
           xrdrrdxx
           xxtdttxx
           """},
          {5,
           """
           xxxxxxxx
           lxxxpxxx
           xghxrxxp
           xxrxhxhx
           hxdxrxrx
           xhrrdrxx
           xxdrddxx
           xxxtttxx
           """},
          {4,
           """
           xxxxxpxx
           xxpxxrxx
           pxhrxdxl
           hrxdxhgx
           xrxdxrxp
           xhxrdrhx
           xxhdrdxx
           xxtdttxx
           """}
        ]
      }
    }
  end

  # Opposite pairs of cool leaves below short, lilac flower spikes.
  defblock RiverMint do
    template Wyram.Blocks.LooseSpray

    capability %Material{
      color: {70, 145, 103},
      icon: %Icon{
        palette: %{
          t: {31, 76, 61},
          s: {40, 104, 78},
          g: {63, 146, 100},
          l: {123, 186, 117},
          v: {116, 72, 155},
          b: {175, 126, 204},
          p: {237, 195, 234}
        },
        drawing: """
        ........pb......
        .......bpbv.....
        .......pbvv.....
        ...p...vbpv.....
        ..bpb...bv...pb.
        ..pbv...gt..bpbv
        ...vg.llg.llvbbv
        lgg.g.sggggs.gt.
        .slgg..sggt.lg..
        ...stg..gt.ggs..
        .lllsg.lgtgs....
        .sglgsggttg.llg.
        ...sggggttglgs..
        .....ssgtggs....
        ......sgtst.....
        .......tt.......
        """
      },
      texture: %Texture{
        upright: true,
        palette: %{
          x: {255, 0, 255},
          t: {31, 76, 61},
          s: {40, 104, 78},
          g: {63, 146, 100},
          l: {123, 186, 117},
          v: {116, 72, 155},
          b: {175, 126, 204},
          p: {237, 195, 234}
        },
        side: [
          {6,
           """
           xxxxxxxx
           xxxpbxxx
           xxxbvxxx
           xlgxgxlx
           xxsgggsx
           lgxsgxlg
           xsggggsx
           xxsttsxx
           """},
          {5,
           """
           xxxxxxxx
           xxxxxxxx
           xpbxxpxx
           xbvxxbvx
           xxglxgxl
           lggsgggs
           xsggsgsx
           xxsttsxx
           """},
          {3,
           """
           xxxxxxxx
           xxxpxxxx
           xxpbvxxx
           xxxbvxlx
           llxgxgsx
           xggggslg
           xlsgsgsx
           xxsgtxxx
           """}
        ]
      }
    }
  end
end
