defmodule Wyram.Blocks.AncientTrees do
  @moduledoc """
  The three ancient species: Archwood, Wellheart and Broadmast, in all three generations.

  A living giant has its own log, bark, leaves, root and branch. A hollow one is of weathered
  wood, which is still timber. The oldest are stone, with the bark and the grain of their species.

  The thin rings of all petrified trunks are `Wyram.Blocks.PetrifiedRing`, and the heart of a
  Broadmast is `Wyram.Blocks.PetrifiedHeart`. Worlds made before the species keep the other
  blocks without a species: wood, dead wood and petrified bark and wood.
  """
  use Wyram.Plugin.Catalog, kind: :block
  import Wyram.Blocks.WoodlandTrees.Parts
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.Material

  # Petrified blocks lie in standing and in fallen trunks. Only flutes and straight grain
  # have a direction, and they run up the trunks that still stand. Stone carries no tag, as before.

  # Archwood: ribs that spread into broad fins, copper bark and lobed rings around a cinnamon heart.

  trunk(ArchwoodLog, ArchwoodBark,
    palette: %{
      o: {44, 24, 20},
      h: {192, 126, 82},
      l: {172, 105, 67},
      m: {152, 87, 56},
      d: {127, 71, 50},
      k: {104, 58, 44},
      r: {226, 168, 116},
      t: {198, 132, 84},
      c: {168, 72, 40},
      H: {171, 110, 70},
      L: {148, 86, 52},
      M: {123, 67, 41},
      D: {94, 49, 33},
      K: {62, 33, 25}
    },
    log: """
    ......oooo......
    ....oorrrroo....
    ..oorrttttrroo..
    orrttrccccrttrro
    ohlrrttcttrrLMDo
    ohlmdrrrrrHLMDKo
    ohlmdhrrrKHLMDKo
    ohlmdhlmKHLMDHLo
    ohlmkhlmKHLMKHLo
    ollmkllmKLLMKHLo
    olmdkhlmKLMDKHLo
    ohlmkhldKHLMKHLo
    .oomkhlmKHLMKoo.
    ...oohlmKHLoo...
    .....oomKoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oollmloo....
    ..oomlkllkmloo..
    ollmkllmlkllmllo
    omllkmllmlklLDMo
    omlkdllkllKMLDMo
    omlkdmlllDKMLDMo
    omlkdmlkMDKMLDMo
    omdkmllkLDKMLKMo
    odkkmlmkLDKLMKDo
    okmllmdkMDKLDKMo
    omllmdkkMLKMDKLo
    .oolmdkmMLKMDoo.
    ...ookmlMLKoo...
    .....oomLoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       hlmdhlmk
       hlmdhlmk
       llmkhlmd
       lmmkllmd
       lmdkllmd
       lmmkhlmd
       hlmkhlmk
       hlmdhlmk
       """},
      # A rib spreads.
      {5,
       """
       hlmdhlmk
       hlmkhlmk
       llmkllmd
       lmmdlmmd
       lmmdlmdk
       llmkhlmk
       hlmkhllk
       hlmdhlmk
       """},
      # Bark that came off.
      {1,
       """
       hlmdhlmk
       hlmkhlmk
       lrrkllmd
       lrtkllmd
       ltrklmmd
       lmmkhlmd
       hlmkhlmk
       hlmdhlmk
       """}
    ],
    top: """
    dmmddmmd
    mrrttrrm
    mrtrrtrm
    dtrccrtd
    dtrccrtd
    mrtrrtrm
    mrrttrrm
    dmmddmmd
    """
  )

  leaves(ArchwoodLeaves,
    palette: %{
      o: {30, 38, 22},
      l: {160, 170, 78},
      g: {140, 148, 66},
      s: {116, 130, 58},
      k: {90, 108, 53},
      c: {184, 108, 62},
      L: {134, 140, 67},
      G: {100, 113, 49},
      S: {72, 86, 38},
      K: {43, 54, 28}
    },
    icon: """
    ......oooo......
    ....oollgloo....
    ..ooglkllgkloo..
    ollgkglllkgllglo
    oglkglgkllgkGSKo
    oglkglgkglSGLGKo
    olgksgkgkGKSGLGo
    oglgkglsGLGKSGSo
    okglgkgkLGLGKGKo
    osksgkclGLSKGLGo
    ogckglccKSKGLGKo
    occgkgcgSGKSGKSo
    .oogkskgLGSGKoo.
    ...ooglkGLSoo...
    .....oogSoo.....
    .......oo.......
    """,
    side: [
      {7,
       """
       glkglskl
       lglglgkg
       kglllgks
       skgggksg
       glkskglk
       lglkglgl
       glllkgll
       sgggskgg
       """},
      {6,
       """
       kglkglgs
       gllggllk
       slglllgk
       kgglggks
       lksggskl
       gglkskgl
       llglkgll
       kgllskgg
       """},
      # Copper tips.
      {2,
       """
       glkglskl
       lclglgkg
       kccclgks
       skcggksg
       glkskglk
       lglkcggl
       glllkccl
       sgggskcg
       """}
    ]
  )

  root(ArchwoodRoot,
    palette: %{
      o: {44, 24, 20},
      h: {192, 126, 82},
      l: {172, 105, 67},
      m: {152, 87, 56},
      d: {127, 71, 50},
      k: {104, 58, 44},
      r: {226, 168, 116}
    },
    icon: """
    ................
    .....oooooo.....
    ....ohlrrlmo....
    ....olllmmdo....
    ...ohllmmmddo...
    ...ollmmdmmdo...
    ..ohlmdkkdmmdo..
    ..ollmdookmmdo..
    .ohlmdo..okmmdo.
    .ollmdo..odmmdo.
    ohlmdo....okmmdo
    ollmdo....odmmdo
    olmmdo....odmmdo
    okmddo....okdddo
    .oooo......oooo.
    ................
    """,
    side: [
      {4,
       """
       hlmdhlmk
       hlmkhlmd
       llmkhlmd
       mlmdkhlm
       mmldkhll
       mdkhllmd
       lmkhllmd
       hlmdhlmk
       """},
      {3,
       """
       hlmdhlmk
       hlmdkhlm
       lmdklhlm
       mdklhlmd
       dklhllmd
       klhllmdk
       lhllmdkh
       hlmdhlmk
       """}
    ]
  )

  branch(ArchwoodBranch,
    palette: %{
      o: {44, 24, 20},
      h: {192, 126, 82},
      l: {172, 105, 67},
      m: {152, 87, 56},
      d: {127, 71, 50},
      r: {226, 168, 116},
      c: {168, 72, 40}
    },
    icon: """
    ................
    .oo..........oo.
    olmo........olmo
    ohlmo......ohlmo
    .ohlmo....ohlmdo
    ..ohlmo..ohlmdo.
    ...ohlmoohlmdo..
    ....ohlmllmdo...
    .....ohllmdo....
    .....ohllmdo....
    .....ohlmmdo....
    ....ohllmdo.....
    ....ohlmmdo.....
    ....orrcmdo.....
    .....ooooo......
    ................
    """,
    side: [
      {7,
       """
       mlhlmmdl
       mmlhlmmd
       dmmlhlmm
       ldmmlhlm
       lldmmlhl
       hlldmmlh
       lhlldmml
       mlhlldmm
       """},
      # The scar of a lost twig.
      {1,
       """
       mlhlmmdl
       mmlhlmmd
       dmddddmm
       ldrccdlm
       lldccrdl
       hldddmlh
       lhlldmml
       mlhlldmm
       """}
    ]
  )

  # What still stands of the second generation. It is a log to every root and branch.

  part(WeatheredArchwood, "wyram:log", [],
    palette: %{
      o: {40, 30, 28},
      h: {196, 162, 132},
      l: {166, 132, 106},
      m: {134, 103, 83},
      d: {101, 76, 64},
      k: {62, 46, 42},
      r: {186, 150, 120},
      t: {134, 103, 83},
      c: {160, 84, 54},
      H: {156, 129, 105},
      L: {132, 105, 84},
      M: {107, 82, 66},
      D: {80, 60, 51},
      K: {49, 36, 33}
    },
    icon: """
    ......oooo......
    ....oorrrroo....
    ..oorrttttrroo..
    orrttrkkkkrttrro
    ohlrrttkttrrLMDo
    ohlmdrrrrrHLMDKo
    ohlmdhrrrKHLMDKo
    ohlmdhlmKHLMDHLo
    ohlmkhlmKHLMKHLo
    ollmkllmKLLMKHLo
    olmdkhlmKLMDKHLo
    ohlmkhldKHLMKHLo
    .oomkhlmKHLMKoo.
    ...oohlmKHLoo...
    .....oomKoo.....
    .......oo.......
    """,
    side: [
      {6,
       """
       hlmdllmk
       hlmdllmk
       llmkhlmk
       lmdkhlmd
       lmdkhmmd
       lmmkllmd
       hlmdllmk
       hlmdllmk
       """},
      # Cinnamon wood behind a crack.
      {3,
       """
       hlmdllmk
       llmkllmk
       lckdhlmk
       lcckhldk
       mlckhldk
       lmckhlmk
       hlmkllmk
       hlmdllmk
       """}
    ],
    top: """
    dmmkdmmd
    mhllhhlm
    mlkkklhm
    khkkkklk
    mlkkkkhm
    dhlkklhd
    mlhhllhm
    dmmdkmmd
    """,
    upright: true
  )

  defblock PetrifiedArchwoodBark do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {40, 28, 29},
                     b: {152, 108, 88},
                     a: {128, 88, 74},
                     c: {102, 69, 61},
                     d: {66, 45, 44},
                     B: {121, 86, 70},
                     A: {102, 70, 59},
                     C: {81, 55, 48},
                     D: {52, 36, 35}
                   },
                   drawing: """
                   ......oooo......
                   ....oobbaboo....
                   ..ooabdbbdaboo..
                   obbadbbabdbbabbo
                   oabbdabbabdbBCAo
                   oabdcbbdbbDABCAo
                   oabdcabbbCDABCAo
                   oabdcabdACDABCAo
                   oacdabbdBCDABDAo
                   ocddabadBCDBADCo
                   odabbacdACDBCDAo
                   oabbacddABDACDBo
                   .oobacdaABDACoo.
                   ...oodabABDoo...
                   .....ooaBoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     b: {145, 105, 82},
                     a: {126, 89, 74},
                     c: {108, 75, 65},
                     d: {87, 61, 56}
                   },
                   side: [
                     {6,
                      """
                      abbadcba
                      bbacdcbb
                      bacddacb
                      acdabdac
                      ddabbadd
                      cdbbbacd
                      cbabbacb
                      bbacdabb
                      """},
                     {5,
                      """
                      babdacba
                      bbacdabb
                      aacddbab
                      cddabddc
                      dabbbacd
                      acbbbadc
                      bacabdab
                      bbacdabb
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock PetrifiedArchwoodWood do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {78, 58, 50},
                     b: {228, 202, 180},
                     a: {214, 182, 158},
                     c: {196, 160, 138},
                     d: {176, 136, 116},
                     B: {182, 161, 144},
                     A: {171, 145, 126},
                     C: {156, 128, 110}
                   },
                   drawing: """
                   ......oooo......
                   ....oobccboo....
                   ..oobcbbbbcboo..
                   obcbbcddcbbcbbbo
                   oaabcbbbbbcbAAAo
                   oaaaabcccbAABAAo
                   oabaaabbbAAABBAo
                   oabbaacaAACAABAo
                   oacabbaaABAACAAo
                   oaacaabbBBAAACAo
                   obaacaaaAABAAACo
                   oabaaacaACABAAAo
                   .oobaaabAACABoo.
                   ...ooaabAAAoo...
                   .....ooaAoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     b: {228, 202, 180},
                     a: {214, 182, 158},
                     c: {196, 160, 138},
                     e: {190, 112, 82}
                   },
                   side: [
                     {6,
                      """
                      aabbaaca
                      abaaacaa
                      baacaaab
                      aacabbaa
                      acaabaaa
                      aaabaaca
                      caaaacab
                      aabaacaa
                      """},
                     # The edge of a lobe.
                     {4,
                      """
                      aaccaaba
                      acbacaaa
                      cbaabcab
                      caabaaca
                      aabaaaca
                      abaaacba
                      baaccaab
                      aaaaabaa
                      """},
                     # A cinnamon seam.
                     {2,
                      """
                      aabaaaca
                      aeaaabaa
                      aaeacaab
                      baaeaaaa
                      aaaaeeca
                      abaacaea
                      caabaaaa
                      aacaabaa
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock PetrifiedArchwoodHeart do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {56, 30, 27},
                     d: {216, 158, 108},
                     b: {184, 112, 78},
                     a: {164, 90, 60},
                     c: {138, 70, 52},
                     B: {147, 89, 62},
                     A: {131, 72, 48},
                     C: {110, 56, 41}
                   },
                   drawing: """
                   ......oooo......
                   ....oobccboo....
                   ..oobcbbbbcboo..
                   obcbbcddcbbcbbbo
                   oaabcbbbbbcbAAAo
                   oaaaabcccbAABAAo
                   oabaaabbbAAABBAo
                   oabbaacaAACAABAo
                   oacabbaaABAACAAo
                   oaacaabbBBAAACAo
                   obaacaaaAABAAACo
                   oabaaacaACABAAAo
                   .oobaaabAACABoo.
                   ...ooaabAAAoo...
                   .....ooaAoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     d: {216, 158, 108},
                     b: {184, 112, 78},
                     a: {164, 90, 60},
                     c: {138, 70, 52}
                   },
                   side: [
                     {7,
                      """
                      aabbacaa
                      abaacaab
                      bacaabca
                      acabbaca
                      caabacab
                      abacaaba
                      aacaabaa
                      baaacaab
                      """},
                     # One pale lobe.
                     {4,
                      """
                      aaddaaca
                      adbbdaac
                      dbccbdaa
                      dbccbdab
                      adbbdaca
                      aaddacaa
                      caaacaab
                      abaaaaba
                      """}
                   ]
                 }
               },
               override: true
  end

  # Wellheart: deep flutes around a narrow dark heart, and upright sprays with silver backs.

  trunk(WellheartLog, WellheartBark,
    palette: %{
      o: {28, 28, 34},
      h: {150, 146, 128},
      l: {129, 124, 106},
      m: {110, 105, 93},
      d: {91, 87, 81},
      k: {72, 70, 69},
      r: {214, 206, 182},
      t: {172, 162, 142},
      c: {58, 52, 64},
      H: {136, 132, 112},
      L: {109, 104, 87},
      M: {85, 80, 69},
      D: {61, 57, 53},
      K: {36, 35, 38}
    },
    log: """
    ......oooo......
    ....oorrrroo....
    ..oorrrrrrrroo..
    orrrrtcccctrrrro
    ohlrrrtctrrrKLKo
    ohlkhrrrrrKMKLKo
    ohlkhlrrrLKMKLKo
    ohlkhlklHLKMKLKo
    ohlkhlklHLKMKLKo
    ohmkhlkmHLKMKLKo
    olmkhmkmHLKDKLKo
    ohlkhlklHMKDKMKo
    .ookhlklHLKMKoo.
    ...oolklHLKoo...
    .....oolHoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....ooldkloo....
    ..ooldklmdkloo..
    oldklmdklmdklmlo
    olmdklmdklmdMDKo
    olmkldklmdKLMDKo
    olmklmldlDKLMDKo
    olmklmdkMDKLMDKo
    olmklmdkMDKLMDKo
    ommklmdkMDKLMDKo
    ommkmmdkLDKLMKKo
    olmklldkMDKLMDKo
    .ooklmdkMDKLMoo.
    ...oomdkMDKoo...
    .....ookMoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       hlkhldkl
       hlkhldkl
       hlkhmdkl
       hlkhmdkm
       lmkhldkm
       hlkhldkl
       hlkhldkl
       hlkhldkl
       """},
      {5,
       """
       hlkhldkl
       hlkhmdkl
       hmkllkkl
       hmklldkl
       hlkhldkm
       hlkhldkm
       hlkhmdkl
       hlkhldkl
       """},
      # A flute that has split.
      {1,
       """
       hlkhldkl
       hlkhldkl
       hlkhkdkl
       hlkmkkkl
       hlkmkkkl
       hlkhkdkl
       hlkhldkl
       hlkhldkl
       """}
    ],
    top: """
    mkmmkmmk
    krrrrrrm
    mrtrrtrm
    mrrccrrk
    krrccrrm
    mrtrrtrm
    mrrrrrrk
    kmmkmmkm
    """
  )

  leaves(WellheartLeaves,
    palette: %{
      o: {24, 38, 40},
      w: {203, 220, 197},
      l: {163, 190, 163},
      g: {120, 155, 127},
      s: {94, 129, 109},
      k: {68, 104, 95},
      W: {182, 187, 180},
      L: {152, 163, 155},
      G: {89, 115, 97},
      S: {62, 88, 76},
      K: {35, 52, 51}
    },
    icon: """
    ......oooo......
    ....oowlwgoo....
    ..oolwgwlgwloo..
    ogwlkgwwlkgwlwgo
    ogwlskgwlksgLKGo
    ogwksgwlkgGLKSGo
    oglkswglkGWLKGLo
    osgkgwlkGWSKWLKo
    okskgwgkSGSKWLSo
    owlkslswKSGWKGSo
    owgskslwGKGWLKSo
    ogsgwksgLGKGLSKo
    .oogwlkgWLKSGoo.
    ...oolskLGSoo...
    .....oogKoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       kglsklgk
       gwlskwlg
       gwgskwgs
       glsgkgls
       ksgwlksg
       kswwlgks
       sgwlsglk
       glgsskwg
       """},
      {6,
       """
       sglkskgw
       kgwlskgw
       kgwlsgwl
       sslgkgls
       gkskwlsk
       wlgkwwgk
       wlgkglgs
       gsskgsks
       """}
    ]
  )

  root(WellheartRoot,
    palette: %{
      o: {28, 28, 34},
      h: {150, 146, 128},
      l: {129, 124, 106},
      m: {110, 105, 93},
      d: {91, 87, 81},
      k: {72, 70, 69},
      r: {214, 206, 182}
    },
    icon: """
    ................
    .....oooooo.....
    ....olkrrkmo....
    ....olkmlkdo....
    ....olkmlkdo....
    ....olkmlkdo....
    ...ohlkmlkmdo...
    ...olmkmlkmdo...
    ..ohlkolmkomdo..
    ..olmkolmkokdo..
    .ohlkoolmkookdo.
    .olmkoolmdookdo.
    olmko..olmdo.odo
    okdo...okddo.oko
    .oo.....ooo...o.
    ................
    """,
    side: [
      {4,
       """
       hlkhldkl
       hlkhldkl
       hlkhmdkl
       lmkhlmdk
       mkhlldkk
       khlldkhl
       hllkdhkl
       hlkhldkl
       """},
      {3,
       """
       hlkhldkl
       hlkhmdkl
       hmklhldk
       lmkllhdk
       mkhlldkl
       lkhldkhl
       hlkhmdkl
       hlkhldkl
       """}
    ]
  )

  branch(WellheartBranch,
    palette: %{
      o: {28, 28, 34},
      h: {150, 146, 128},
      l: {129, 124, 106},
      m: {110, 105, 93},
      d: {91, 87, 81},
      k: {72, 70, 69},
      r: {214, 206, 182},
      c: {58, 52, 64}
    },
    icon: """
    ................
    ....oo...oo.....
    ...ohmo.ohmo.oo.
    ...ohmo.ohmoohmo
    ...ohko.ohkoohko
    ...ohkooohkoohko
    ...ohlkoohkohmo.
    ....ohlkhlkhmo..
    .....olkhlkmo...
    .....ohkhlkdo...
    .....ohkhlkdo...
    .....ohkhmkdo...
    .....olkhmkdo...
    .....orrccrdo...
    ......oooooo....
    ................
    """,
    side: [
      {7,
       """
       lkhmlkhm
       lkhmlkhm
       lkhldkhl
       mkhldkhl
       mklhdklh
       lklhmklh
       lkhmmkhm
       lkhmlkhm
       """},
      # A sliver of the dark heart.
      {1,
       """
       hmklhmkl
       hlkmhmkl
       hlkmlhkd
       lhkmlhkd
       lhkllhkm
       hmkldckm
       hmkdcckl
       hmklhmkl
       """}
    ]
  )

  part(WeatheredWellheart, "wyram:log", [],
    palette: %{
      o: {36, 37, 44},
      h: {204, 204, 198},
      l: {172, 172, 167},
      m: {138, 138, 136},
      d: {100, 101, 104},
      k: {58, 60, 68},
      r: {190, 190, 184},
      t: {138, 138, 136},
      H: {163, 163, 158},
      L: {137, 137, 133},
      M: {110, 110, 108},
      D: {80, 80, 83},
      K: {46, 48, 54}
    },
    icon: """
    ......oooo......
    ....oorrrroo....
    ..oorrrrrrrroo..
    orrrrtkkkktrrrro
    ohlrrrtktrrrKLKo
    ohlkhrrrrrKMKLKo
    ohlkhlrrrLKMKLKo
    ohlkhlklHLKMKLKo
    ohlkhlklHLKMKLKo
    ohmkhlkmHLKMKLKo
    olmkhmkmHLKDKLKo
    ohlkhlklHMKDKMKo
    .ookhlklHLKMKoo.
    ...oolklHLKoo...
    .....oolHoo.....
    .......oo.......
    """,
    side: [
      {6,
       """
       hlkllmkh
       hlkhlmkh
       hmkhldkh
       lmkhldkl
       lmkhlmkl
       hlkhlmkh
       hlkllmkh
       hlkllmkh
       """},
      # The split widens.
      {3,
       """
       hlkllmkh
       hlkhlkkh
       hlkhlkkh
       hmklkkkh
       lmklkkkl
       lmkhlkkl
       hlkhlmkh
       hlkllmkh
       """}
    ],
    top: """
    mkmmkmmk
    khllllhm
    mlhkkhlm
    mlkkkklk
    klkkkklm
    mlhkkhlm
    mhllllhk
    kmmkmmkm
    """,
    upright: true
  )

  defblock PetrifiedWellheartBark do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {30, 33, 41},
                     b: {142, 150, 152},
                     a: {112, 120, 126},
                     c: {88, 95, 104},
                     d: {50, 55, 66},
                     B: {113, 120, 121},
                     A: {89, 96, 100},
                     C: {70, 76, 83},
                     D: {40, 44, 52}
                   },
                   drawing: """
                   ......oooo......
                   ....oobcdboo....
                   ..oobcdbacdboo..
                   obcdbacdbacdbabo
                   obacdbacdbacACDo
                   obadbcdbacDBACDo
                   obadbabcbCDBACDo
                   obadbacdACDBACDo
                   obadbacdACDBACDo
                   oaadbacdACDBACDo
                   oaadaacdBCDBADDo
                   obadbbcdACDBACDo
                   .oodbacdACDBAoo.
                   ...ooacdACDoo...
                   .....oodAoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     b: {131, 139, 143},
                     a: {111, 118, 123},
                     c: {94, 100, 108},
                     d: {72, 79, 89}
                   },
                   side: [
                     {6,
                      """
                      badbacdb
                      badbacdb
                      badaacdb
                      aadabcda
                      aadbbcda
                      badbacda
                      badbacdb
                      badbacdb
                      """},
                     {5,
                      """
                      badbacdb
                      badbaddb
                      bcdbaddb
                      bcdabddb
                      badabcdb
                      badabcda
                      badaacda
                      badbacdb
                      """}
                   ],
                   top: """
                   bacabdac
                   adbacbad
                   cabdabca
                   bacabacb
                   dabcadab
                   acbabcba
                   badabacd
                   cabcdabb
                   """
                 }
               },
               override: true
  end

  defblock PetrifiedWellheartWood do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {62, 68, 74},
                     b: {214, 217, 208},
                     a: {198, 202, 194},
                     c: {180, 185, 180},
                     d: {156, 164, 163},
                     B: {171, 173, 166},
                     A: {158, 161, 155},
                     C: {144, 148, 144}
                   },
                   drawing: """
                   ......oooo......
                   ....oobbbboo....
                   ..oobbcbbcbboo..
                   obbbbcddddcbbbbo
                   oacbbcbdbcbbACAo
                   oacabbbbbbCABCAo
                   oacababbbACABCAo
                   oacabacaBACABCAo
                   oacabaacBACAACAo
                   oabcbacaBAACACAo
                   oaacbacaBACACABo
                   ocaabacaBACABCAo
                   .ooabacaBACABoo.
                   ...ooacaBACoo...
                   .....ooaBoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     b: {214, 217, 208},
                     a: {198, 202, 194},
                     c: {180, 185, 180},
                     e: {112, 124, 134}
                   },
                   side: [
                     {7,
                      """
                      acabacab
                      acabacaa
                      abaaacab
                      cbaacabb
                      caabcaba
                      aabacaac
                      bacabaac
                      bacaabca
                      """},
                     {5,
                      """
                      baacabac
                      aacabbac
                      acaabaca
                      acabaaca
                      bacaacab
                      baacbaab
                      abacaaca
                      aabacaba
                      """},
                     # A dark seam.
                     {1,
                      """
                      acabacab
                      aceaacaa
                      abaeacab
                      cbaeaabb
                      caabeaba
                      aabaceac
                      bacabaac
                      bacaabca
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock PetrifiedWellheartHeart do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {22, 22, 32},
                     d: {128, 152, 172},
                     b: {78, 84, 104},
                     a: {58, 60, 78},
                     c: {42, 42, 58},
                     B: {62, 67, 83},
                     A: {46, 48, 62},
                     C: {33, 33, 46}
                   },
                   drawing: """
                   ......oooo......
                   ....oobbbboo....
                   ..oobbcbbcbboo..
                   obbbbcddddcbbbbo
                   oacbbcbdbcbbACAo
                   oacabbbbbbCABCAo
                   oacababbbACABCAo
                   oacabacaBACABCAo
                   oacabaacBACAACAo
                   oabcbacaBAACACAo
                   oaacbacaBACACABo
                   ocaabacaBACABCAo
                   .ooabacaBACABoo.
                   ...ooacaBACoo...
                   .....ooaBoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     e: {188, 208, 214},
                     d: {128, 152, 172},
                     b: {78, 84, 104},
                     a: {58, 60, 78},
                     c: {42, 42, 58}
                   },
                   side: [
                     {7,
                      """
                      acabaaca
                      caabacaa
                      aacaabac
                      bacacaab
                      aabaacba
                      cacabaaa
                      abaacaca
                      aacabaac
                      """},
                     # A small star.
                     {3,
                      """
                      acabaaca
                      caadacaa
                      aacdabac
                      bddedddb
                      aacdaaba
                      cacdbaaa
                      abaaacca
                      aacabaac
                      """}
                   ]
                 }
               },
               override: true
  end

  # Broadmast: long straight grain, thin close rings, paired shelves and leaves that the wind has combed.

  trunk(BroadmastLog, BroadmastBark,
    palette: %{
      o: {44, 33, 24},
      h: {188, 159, 110},
      l: {167, 138, 93},
      m: {149, 119, 78},
      d: {128, 101, 67},
      k: {107, 85, 61},
      r: {236, 206, 148},
      t: {204, 166, 106},
      c: {176, 130, 78},
      H: {164, 139, 92},
      L: {142, 116, 73},
      M: {120, 95, 59},
      D: {94, 72, 46},
      K: {68, 52, 36}
    },
    log: """
    ......oooo......
    ....oottttoo....
    ..ootrrrrrrtoo..
    ottrrtrrrrtrrtto
    olmtrrtttrrtDLMo
    olmhlttrttLMDLMo
    olmhlmtttHLMDLMo
    olmhlmdlMHLMDLMo
    olmhlmdlMHLMDLMo
    olmlhmdlMHLMDLMo
    olmhlmkmMHLMKLMo
    olmhlmdlMLHMDLMo
    .oohlmdlMHLMDoo.
    ...oomdlMHLoo...
    .....oolMoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oomllmoo....
    ..oollmmmllmoo..
    ommlllmmmmlllmmo
    omlmmlllmmllLKMo
    omldmmllmmDMLKMo
    omldmlmmlLDMLKMo
    omldmlkmMLDMLKMo
    omldmlkmMLDMLKMo
    odkkkkkdMLDMLKMo
    oklllllkMLDMLKMo
    odkkkkkdMLDMLDMo
    .oodmlkmMLDMLoo.
    ...oolkmMLDoo...
    .....oomMoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       lmhlmdlm
       lmhlmdlm
       lmhlmdlm
       lmlhmdlm
       lmlhmdmm
       lmhlmdlm
       lmhlmklm
       lmhlmdlm
       """},
      {5,
       """
       lmhlmdlm
       lmhlddlm
       mmhlmdlh
       mmhlmdlh
       lmhlmdlh
       lmhlmklm
       lmhlmklm
       lmhlmdlm
       """},
      # The scar of a lost shelf.
      {1,
       """
       lmhlmdlm
       lmhlmdlm
       lddddddm
       dkcccckd
       dkcccckd
       lddddddm
       lmhlmdlm
       lmhlmdlm
       """}
    ],
    top: """
    dmddmddm
    mttttttd
    dtrrrrtm
    mtrttrtd
    dtrttrtm
    mtrrrrtd
    dttttttm
    mddmddmd
    """
  )

  leaves(BroadmastLeaves,
    palette: %{
      o: {36, 42, 22},
      y: {218, 196, 112},
      l: {180, 176, 84},
      g: {157, 158, 71},
      s: {131, 138, 61},
      k: {106, 118, 54},
      Y: {174, 156, 89},
      L: {153, 150, 73},
      G: {118, 121, 52},
      S: {84, 94, 40},
      K: {51, 60, 28}
    },
    icon: """
    ......oooo......
    ....oollyloo....
    ..oogglllsggoo..
    ollsggllysgglllo
    oglgglllskggLLGo
    osgglllsggGLLSKo
    okksgglggLLGSKKo
    ollkksggLYLGSKSo
    ogglllksLGSKKGLo
    oksggyllSKKGGLLo
    oskksgglKGGLLYGo
    ogllskksGLLLGSKo
    .ooggllsLGSKKoo.
    ...oosggSKGoo...
    .....ookGoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       gglllsks
       skggllls
       kkskggll
       llskkskg
       glllskkg
       sggllysk
       kssggllk
       gkkssggl
       """},
      {6,
       """
       llskkggl
       gglllskk
       ksggylls
       kkssgggl
       llgskkss
       ggllgskk
       ksgglllg
       skkssggl
       """}
    ]
  )

  root(BroadmastRoot,
    palette: %{
      o: {44, 33, 24},
      h: {188, 159, 110},
      l: {167, 138, 93},
      m: {149, 119, 78},
      d: {128, 101, 67},
      k: {107, 85, 61},
      r: {236, 206, 148}
    },
    icon: """
    ................
    ..oooooo........
    .ohlrrlmo.......
    .olhlmmdo.......
    .olhlmmdoo......
    .olhllmmddooo...
    .olmhlllmmmddoo.
    .oklmhhllllmmmdo
    ..odmmmlllllmmdo
    ..oldkdmmmmmdddo
    ..olmdoodddddoo.
    ..ohlmdooooooo..
    ...olhlmmddddoo.
    ....oolllmmmmmdo
    ......oodddddddo
    ........ooooooo.
    """,
    side: [
      {4,
       """
       lmhlmdlm
       lmhlmdlm
       mlhhmdlm
       lhhlmdml
       hlmmdmlh
       lmmkmlhl
       mmdlmhlm
       lmhlmdlm
       """},
      {3,
       """
       lmhlmdlm
       lmhlddlm
       mlhhlmdm
       mllhhlmk
       ddlmlhhl
       mlddmllh
       lmhlmdlm
       lmhlmdlm
       """}
    ]
  )

  branch(BroadmastBranch,
    palette: %{
      o: {44, 33, 24},
      h: {188, 159, 110},
      l: {167, 138, 93},
      m: {149, 119, 78},
      d: {128, 101, 67},
      r: {236, 206, 148},
      c: {176, 130, 78}
    },
    icon: """
    ................
    ................
    ..oo......oo....
    ..olo.....olo...
    ..ohmo....ohmo..
    ooohlmooooohlmoo
    orhhhhhhhhhhhhlo
    orlllllllllllllo
    ormmmmmmmmmmmmdo
    ooodmdoooodmdooo
    ...omdo...omdo..
    ...omdo...omdo..
    ....oo.....oo...
    ................
    ................
    ................
    """,
    side: [
      {7,
       """
       hlllmmlh
       mmmhhlll
       llldmmmm
       hhlllmdd
       mmlllhhl
       ddmmmlll
       llhhhmml
       mmllllhh
       """},
      # The scar of a lost twig.
      {1,
       """
       hlllmmlh
       mmddddll
       lddrrddm
       hdrccrdd
       mdrccrdl
       dddrrddl
       llddddml
       mmllllhh
       """}
    ]
  )

  part(WeatheredBroadmast, "wyram:log", [],
    palette: %{
      o: {56, 47, 39},
      h: {222, 204, 164},
      l: {196, 176, 138},
      m: {166, 146, 112},
      d: {130, 112, 87},
      k: {84, 71, 58},
      r: {208, 189, 150},
      t: {166, 146, 112},
      H: {177, 163, 131},
      L: {156, 140, 110},
      M: {132, 116, 89},
      D: {104, 89, 69},
      K: {67, 56, 46}
    },
    icon: """
    ......oooo......
    ....oottttoo....
    ..ootrrrrrrtoo..
    ottrrtrrrrtrrtto
    olmtrrtttrrtDLMo
    olmhlttrttLMDLMo
    olmhlmtttHLMDLMo
    olmhlmdlMHLMDLMo
    olmhlmdlMHLMDLMo
    olmlhmdlMHLMDLMo
    olmhlmkmMHLMKLMo
    olmhlmdlMLHMDLMo
    .oohlmdlMHLMDoo.
    ...oomdlMHLoo...
    .....oolMoo.....
    .......oo.......
    """,
    side: [
      {6,
       """
       lhlmdlhm
       lhlmdlhm
       lhlmdllm
       lhhmdlmm
       llhmdlhm
       lhlmklhm
       lhlmdlhm
       lhlmdlhm
       """},
      {4,
       """
       lhlmdlhm
       lhlmdmhm
       mhlmkmhm
       mhlmkmhl
       lhlddmhl
       lhlmdlhl
       lhlmdlhm
       lhlmdlhm
       """},
      # The scar of a lost shelf.
      {1,
       """
       lhlmdlhm
       lhlmdlhm
       mddddddm
       dkkkkkkd
       dkkkkkkd
       mddddddm
       lhlmdlhm
       lhlmdlhm
       """}
    ],
    top: """
    dmddmddm
    mhlhhlhd
    dlmmmmlm
    mhmkkmhd
    dhmkkmhm
    mlmmmmld
    dhlhhlhm
    mddmddmd
    """,
    upright: true
  )

  defblock PetrifiedBroadmastBark do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {48, 38, 31},
                     b: {176, 150, 108},
                     a: {150, 124, 88},
                     c: {122, 99, 73},
                     d: {82, 66, 53},
                     B: {140, 120, 86},
                     A: {120, 99, 70},
                     C: {97, 79, 58},
                     D: {65, 52, 42}
                   },
                   drawing: """
                   ......oooo......
                   ....ooabbaoo....
                   ..oobbaaabbaoo..
                   oaabbbaaaabbbaao
                   oabaabbbaabbBDAo
                   oabcaabbaaCABDAo
                   oabcabaabBCABDAo
                   oabcabdaABCABDAo
                   oabcabdaABCABDAo
                   ocdddddcABCABDAo
                   odbbbbbdABCABDAo
                   ocdddddcABCABCAo
                   .oocabdaABCABoo.
                   ...oobdaABCoo...
                   .....ooaAoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     b: {165, 138, 99},
                     a: {147, 121, 89},
                     c: {129, 106, 80},
                     d: {106, 86, 68}
                   },
                   side: [
                     {7,
                      """
                      abcabdab
                      abcabdab
                      abcabdaa
                      bbcaadab
                      bacaadab
                      bacabcab
                      abcabdab
                      abcabdab
                      """},
                     # The scar of a lost shelf.
                     {2,
                      """
                      abcabdab
                      abcabdab
                      acddddca
                      cdbbbbdc
                      cdbbbbdc
                      acddddca
                      abcabdab
                      abcabdab
                      """}
                   ],
                   top: """
                   aabbaaca
                   bbaacabb
                   acaabbaa
                   aabbaaab
                   bbacdaba
                   aabbaaca
                   caaabbaa
                   abbaaaab
                   """
                 }
               },
               override: true
  end

  defblock PetrifiedBroadmastWood do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {82, 65, 46},
                     b: {234, 212, 170},
                     a: {222, 196, 148},
                     c: {202, 173, 124},
                     d: {174, 142, 97},
                     B: {187, 169, 136},
                     A: {177, 156, 118},
                     C: {161, 138, 99},
                     D: {139, 113, 77}
                   },
                   drawing: """
                   ......oooo......
                   ....oodbbdoo....
                   ..oodbbccbbdoo..
                   odbbcbbddbbcbbdo
                   oabdbcbbbcbdCABo
                   oabcadbcbdABCABo
                   oabcabdddCABCABo
                   oabcabdaACABCABo
                   oabcabdaACABCABo
                   oabcabdaACABDABo
                   oaacabcaACABCABo
                   oabcaadaAAABCABo
                   .oocabdaACABCoo.
                   ...oobdaACAoo...
                   .....ooaAoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     b: {234, 212, 170},
                     a: {222, 196, 148},
                     c: {202, 173, 124},
                     d: {174, 142, 97}
                   },
                   side: [
                     {6,
                      """
                      acbadabc
                      acbadabc
                      acbacabc
                      aabacabc
                      cabadaba
                      cabadabc
                      acbadabc
                      acbadabc
                      """},
                     {5,
                      """
                      acbadabc
                      abbadabc
                      abcadaac
                      acbadbac
                      acbacbac
                      acbacabc
                      abbadabc
                      acbadabc
                      """}
                   ],
                   top: """
                   aabaacaa
                   cabbaaca
                   aacaabaa
                   baaacabb
                   aacbaaac
                   abaaacaa
                   caabaaba
                   aacaabca
                   """
                 }
               },
               override: true
  end
end
