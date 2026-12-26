defmodule Wyram.Blocks.WoodlandGrassSoils do
  @moduledoc """
  Grass that grows on each soil of the Woodland.

  The soil pixels of the sides and the whole bottom copy the drawings of the soil below,
  which are in `Wyram.Blocks.Woodland` and `Wyram.Blocks.WoodlandFloor`. In all palettes
  the capital letters are grass and the small ones are that soil.
  """
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Material, Tags}

  # Dark forest loam under deep green.
  defblock ForestLoamGrass do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     G: {93, 130, 62},
                     I: {65, 96, 47},
                     T: {103, 146, 71},
                     U: {133, 174, 90},
                     V: {86, 122, 59},
                     a: {68, 49, 39},
                     b: {48, 35, 29},
                     c: {52, 38, 31},
                     e: {36, 26, 23},
                     h: {88, 66, 51},
                     j: {66, 49, 39},
                     l: {156, 102, 50},
                     m: {104, 67, 36},
                     o: {24, 17, 15}
                   },
                   drawing: """
                   ......oooo......
                   ....ooTUTVoo....
                   ..ooTTTTUTTUoo..
                   oTUTTVTTTTTVTTUo
                   oGTTUTTTTTTUTTIo
                   oGGGUTTVTTUTIIIo
                   oGhGGGGUVIIIIeIo
                   oGabGaGGIIcIccco
                   ollaahGaIjccccjo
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
                   upright: true,
                   palette: %{
                     A: {86, 122, 59},
                     B: {97, 135, 65},
                     C: {71, 104, 51},
                     D: {117, 153, 79},
                     E: {62, 85, 45},
                     d: {55, 40, 33},
                     e: {40, 29, 25},
                     l: {70, 51, 40},
                     m: {92, 69, 53},
                     r: {128, 82, 42},
                     w: {150, 128, 100}
                   },
                   top: [
                     {8,
                      """
                      ABACBDAB
                      BDABABCA
                      CABBACBB
                      ABCABDBA
                      BADABBAC
                      BBACABAB
                      ACBABDBA
                      DBABCAAB
                      """},
                     {6,
                      """
                      BABDACBA
                      ACBABBAB
                      BABCABDA
                      DBABBACA
                      ABCADBAB
                      BABABCAB
                      CADBBABA
                      ABBACABD
                      """},
                     {1,
                      """
                      ABACBDAB
                      BDABABCA
                      CABEECBB
                      ABEmlEBA
                      BACElEAC
                      BBACEBAB
                      ACBABDBA
                      DBABCAAB
                      """}
                   ],
                   side: [
                     {6,
                      """
                      BDABBADB
                      ABCABACB
                      CAmCBlAC
                      EedElmCl
                      llllddll
                      mlldllle
                      llelllml
                      dlllmlld
                      """},
                     {5,
                      """
                      ADBABDAB
                      BACBABCA
                      AlACBClB
                      llElEldC
                      elllmlll
                      llmdlllm
                      ldllleld
                      lllmllll
                      """},
                     {2,
                      """
                      BDABBADB
                      ABCABBCB
                      CBrCABlC
                      lEdlCAlE
                      lllldErl
                      mlldlrrl
                      llellllm
                      dlllmlld
                      """},
                     {1,
                      """
                      BABDABAB
                      ABACBBCA
                      lCBElACd
                      leClwmEl
                      llllwwll
                      mlldllwe
                      llelllwl
                      dlllmlwd
                      """}
                   ],
                   bottom: [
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

  # Sun-dried grass over sandy loam.
  defblock SandyLoamGrass do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     G: {115, 139, 73},
                     I: {86, 108, 55},
                     T: {131, 161, 83},
                     U: {160, 185, 106},
                     V: {109, 134, 69},
                     a: {146, 108, 67},
                     b: {120, 87, 54},
                     c: {116, 84, 52},
                     e: {92, 65, 41},
                     h: {172, 131, 84},
                     i: {134, 98, 61},
                     o: {58, 40, 25},
                     p: {180, 158, 120},
                     q: {214, 194, 154}
                   },
                   drawing: """
                   ......oooo......
                   ....ooUTTToo....
                   ..ooTVTTTTUToo..
                   oTTTUTTTVTTTTUTo
                   oGTTTTUTTTTTVTIo
                   oGGGTVTTTTTTIIIo
                   oGGbGGGTUIIIcIIo
                   oaqaGaGGIIIcIceo
                   oaaaaGabcIcecico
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
                   upright: true,
                   palette: %{
                     A: {109, 134, 69},
                     B: {120, 145, 76},
                     C: {93, 117, 60},
                     D: {140, 162, 93},
                     E: {89, 102, 54},
                     d: {130, 95, 59},
                     e: {106, 76, 48},
                     l: {150, 112, 70},
                     q: {220, 202, 164},
                     s: {168, 129, 84}
                   },
                   top: [
                     {8,
                      """
                      ABACBDAB
                      BDABABCA
                      CABBACBB
                      ABCABDBA
                      BADABBAC
                      BBACABAB
                      ACBABDBA
                      DBABCAAB
                      """},
                     {6,
                      """
                      BABDACBA
                      ACBABBAB
                      BABCABDA
                      DBABBACA
                      ABCADBAB
                      BABABCAB
                      CADBBABA
                      ABBACABD
                      """},
                     {1,
                      """
                      ABACBDAB
                      BDABABCA
                      CABEECBB
                      ABEslEBA
                      BACElEAC
                      BBACEBAB
                      ACBABDBA
                      DBABCAAB
                      """}
                   ],
                   side: [
                     {6,
                      """
                      ABDABBAD
                      CABBACBA
                      BClAsCBA
                      EldlllEl
                      llllellq
                      lqsllldl
                      dllllsll
                      lldlllle
                      """},
                     {6,
                      """
                      BABDABAB
                      ABACBBCA
                      lCBElACl
                      leClllEl
                      lllslqll
                      dllllles
                      lsldllll
                      lllllsdl
                      """},
                     {2,
                      """
                      ADBABDAB
                      BACBABCA
                      AlACBClB
                      ssEsEssC
                      lsssqssl
                      ldlsslll
                      dlllllel
                      lqllsldl
                      """},
                     {1,
                      """
                      BDABBADB
                      ABCABACB
                      CAqCBlAC
                      EeeEllCl
                      lllllqsl
                      ldlllsel
                      sllqllll
                      lldlllde
                      """}
                   ],
                   bottom: [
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

  # Olive grass over iron red clay. The banks below keep their upright flakes.
  defblock RedClayGrass do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     G: {108, 132, 65},
                     I: {79, 101, 50},
                     T: {121, 152, 74},
                     U: {152, 178, 96},
                     V: {101, 127, 62},
                     a: {158, 62, 47},
                     b: {126, 45, 37},
                     c: {124, 45, 37},
                     e: {96, 32, 29},
                     h: {184, 82, 61},
                     i: {146, 57, 44},
                     o: {62, 20, 19},
                     w: {220, 190, 154},
                     y: {180, 146, 116}
                   },
                   drawing: """
                   ......oooo......
                   ....ooTUTVoo....
                   ..ooTTTTUTTUoo..
                   oTUTTVTTTTTVTTUo
                   oGTTUTTTTTTUTTIo
                   oGGGUTTVTTUTIIIo
                   oGhGGGGUVIIIIcIo
                   oGaaGhGGIIcIiceo
                   owbbaaGaIccceeyo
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
                     A: {101, 127, 62},
                     B: {112, 138, 68},
                     C: {86, 110, 54},
                     D: {133, 156, 84},
                     E: {89, 93, 49},
                     d: {136, 51, 40},
                     h: {192, 94, 70},
                     k: {108, 38, 32},
                     r: {158, 63, 47},
                     s: {172, 74, 55},
                     w: {206, 176, 140}
                   },
                   top: [
                     {8,
                      """
                      ABACBDAB
                      BDABABCA
                      CABBACBB
                      ABCABDBA
                      BADABBAC
                      BBACABAB
                      ACBABDBA
                      DBABCAAB
                      """},
                     {6,
                      """
                      BABDACBA
                      ACBABBAB
                      BABCABDA
                      DBABBACA
                      ABCADBAB
                      BABABCAB
                      CADBBABA
                      ABBACABD
                      """},
                     {1,
                      """
                      ABACBDAB
                      BDABABCA
                      CABEECBB
                      ABErdEBA
                      BACEdEAC
                      BBACEBAB
                      ACBABDBA
                      DBABCAAB
                      """}
                   ],
                   side: [
                     {6,
                      """
                      BABDABAB
                      ABACBBCA
                      sCBErACr
                      rrCrddEr
                      rrrrrkdd
                      rrsrrrrr
                      ddrrrrsh
                      rkdrrrrr
                      """},
                     {6,
                      """
                      BDABBADB
                      ABCABACB
                      CArCBhAC
                      EdrErrCr
                      rkddrrrr
                      rrrrrrrr
                      rrssrrdd
                      rrrrrrkr
                      """},
                     {3,
                      """
                      ADBABDAB
                      BACBABCA
                      AhACBCrB
                      rrEkEkrC
                      rrrrrrrr
                      srrhhhhr
                      rrrhsssk
                      rrrrkkkr
                      """},
                     {1,
                      """
                      ABDABBAD
                      CABBACBA
                      BCrArCBA
                      EwrrrdEw
                      dwwwwwwd
                      rdddddrr
                      rrrrrrsh
                      rkdrrrrr
                      """}
                   ],
                   bottom: [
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

  # Cool, thin grass between chips of granite.
  defblock GraniteGravelGrass do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     G: {105, 135, 82},
                     I: {77, 104, 63},
                     T: {118, 156, 92},
                     U: {149, 181, 117},
                     V: {98, 130, 77},
                     a: {164, 161, 163},
                     b: {134, 132, 134},
                     c: {142, 140, 142},
                     e: {117, 115, 119},
                     h: {182, 180, 180},
                     i: {158, 156, 157},
                     n: {106, 105, 109},
                     o: {50, 45, 47},
                     q: {168, 156, 155},
                     r: {146, 135, 135}
                   },
                   drawing: """
                   ......oooo......
                   ....ooUTTToo....
                   ..ooTVTTTTUToo..
                   oTTTUTTTVTTTTUTo
                   oGTTTTUTTTTTVTIo
                   oGGGTVTTTTTTIIIo
                   oGGhGGGTUIIIcIIo
                   oqqnGhGGIIIcIrno
                   onqbnGaniIenrnco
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
                   upright: true,
                   palette: %{
                     A: {98, 130, 77},
                     B: {109, 141, 85},
                     C: {84, 113, 68},
                     D: {131, 159, 103},
                     E: {82, 102, 66},
                     b: {167, 164, 165},
                     g: {146, 144, 146},
                     k: {113, 112, 115},
                     n: {100, 99, 103},
                     p: {175, 163, 161},
                     w: {193, 191, 192}
                   },
                   top: [
                     {8,
                      """
                      ABACBDAB
                      BDABABCA
                      CABBACBB
                      ABCABDBA
                      BADABBAC
                      BBACABAB
                      ACBABDBA
                      DBABCAAB
                      """},
                     {6,
                      """
                      BABDACBA
                      ACBABBAB
                      BABCABDA
                      DBABBACA
                      ABCADBAB
                      BABABCAB
                      CADBBABA
                      ABBACABD
                      """},
                     {1,
                      """
                      ABACBDAB
                      BDABABCA
                      CABEECBB
                      ABEbgEBA
                      BACEgEAC
                      BBACEBAB
                      ACBABDBA
                      DBABCAAB
                      """}
                   ],
                   side: [
                     {6,
                      """
                      ADBABDAB
                      BACBABCA
                      AgACBCnB
                      ppEbEbkC
                      npgkkgnk
                      wkkpbbkb
                      wbnkbgnw
                      kgkwknkb
                      """},
                     {6,
                      """
                      ABDABBAD
                      CABBACBA
                      BCkAgCBA
                      EgkbbkEw
                      nkwwbgkb
                      bknwkkpk
                      bbgknppg
                      gkkbbnkw
                      """},
                     {3,
                      """
                      BDABBADB
                      ABCABBCB
                      CBwCABnC
                      pEwbCAkE
                      nkbpbEnk
                      wkkbggkb
                      wbnkkknw
                      kgkwpnkb
                      """}
                   ],
                   bottom: [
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
end
