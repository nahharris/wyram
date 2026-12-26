defmodule Wyram.Blocks.WoodlandTrees.Parts do
  @moduledoc """
  The parts that every wood has. Each species brings its own drawings and colors.

  A part takes one palette for its icon and its texture. In the palettes of trunks a
  capital letter is the same bark on the shaded side of the icon.
  """

  @doc "A log with its cut ends, and the bark that covers a thicker trunk of the same wood."
  defmacro trunk(log, bark, art) do
    quote do
      part(unquote(log), "wyram:log", [], unquote(art ++ [icon: art[:log], upright: true]))
      bark(unquote(bark), unquote(art |> Keyword.delete(:top) |> Keyword.put(:icon, art[:bark])))
    end
  end

  @doc "Bark on all six faces. It carries the tag of logs, so roots and branches hold it."
  defmacro bark(name, art) do
    quote do: part(unquote(name), "wyram:log", [], unquote(art ++ [upright: true]))
  end

  defmacro leaves(name, art) do
    quote do: part(unquote(name), "wyram:leaves", [], unquote(art))
  end

  # A root can turn a corner, but its bark still has a top and a bottom.
  defmacro root(name, art) do
    holds = ["wyram:log", "wyram:root", "wyram:soil", "wyram:bone"]
    quote do: part(unquote(name), "wyram:root", unquote(holds), unquote(art ++ [upright: true]))
  end

  defmacro branch(name, art) do
    holds = ["wyram:log", "wyram:branch", "wyram:leaves"]
    quote do: part(unquote(name), "wyram:branch", unquote(holds), unquote(art))
  end

  # `defblock` reads literals, so all of this must be in place before it expands.
  defmacro part(name, tag, holds, art) do
    drawings = Keyword.take(art, [:palette, :side, :top, :upright])

    entries = [
      quote(do: template(Wyram.Blocks.Solid)),
      quote(do: capability(%Wyram.Capability.Tags{names: [unquote(tag)]})),
      quote do
        capability(
          %Wyram.Capability.Material{
            icon: %Wyram.Block.Icon{
              palette: unquote(art[:palette]),
              drawing: unquote(art[:icon])
            },
            texture: %Wyram.Block.Texture{unquote_splicing(drawings)}
          },
          override: true
        )
      end
      | connection(holds)
    ]

    quote do
      defblock unquote(name) do
        (unquote_splicing(entries))
      end
    end
  end

  defp connection([]), do: []

  defp connection(holds) do
    [
      quote do
        capability(%Wyram.Capability.Geometry{
          shape: %Wyram.Shape.Connecting{holds: unquote(holds)}
        })
      end
    ]
  end
end

defmodule Wyram.Blocks.WoodlandTrees do
  @moduledoc """
  The woods that grow beside mantle oak in the Woodland, and the bark of all seven.

  Every wood keeps its own log, bark, leaves, root and branch wherever it grows.
  """
  use Wyram.Plugin.Catalog, kind: :block
  import Wyram.Blocks.WoodlandTrees.Parts

  # Mantle oak: the furrows of its log, closed over the ends.

  bark(MantleOakBark,
    palette: %{
      o: {32, 23, 20},
      t: {158, 118, 78},
      r: {126, 89, 56},
      p: {108, 75, 48},
      q: {88, 61, 43},
      d: {68, 49, 39},
      s: {52, 39, 34},
      R: {96, 68, 46},
      P: {82, 57, 40},
      Q: {62, 43, 32},
      D: {40, 29, 25}
    },
    icon: """
    ......oooo......
    ....oottdtoo....
    ..oorttdrttroo..
    otttdrttdqtttdro
    orrttdqttdrttrRo
    orpqrttdrttqPQDo
    orpqdrrttrRPQDRo
    orpqdrpqRPQDRPQo
    oppqdrpqRPQDRPQo
    orpddrpdRPDDRPQo
    orqdrppdRQDRPPDo
    orpdrpqdRPDRPQDo
    .oodrpqdRPDRPoo.
    ...oorpqRPQoo...
    .....oopPoo.....
    .......oo.......
    """,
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
    ]
  )

  # White birch: chalk bark with charcoal dashes, and curls that show warm straw inside.

  trunk(WhiteBirchLog, WhiteBirchBark,
    palette: %{
      o: {58, 53, 54},
      w: {230, 225, 211},
      p: {210, 204, 193},
      g: {174, 167, 157},
      k: {84, 74, 70},
      s: {219, 184, 128},
      W: {190, 186, 183},
      P: {168, 163, 162},
      K: {38, 35, 40},
      S: {180, 146, 98},
      G: {136, 130, 128},
      h: {242, 223, 182},
      m: {223, 195, 146},
      n: {192, 156, 106}
    },
    log: """
    ......oooo......
    ....oowwkwoo....
    ..oowwhhhhwwoo..
    owkhhmmmmmmhhwwo
    owwhmmhnnhmmhwWo
    owpwwhmmmmhwWWPo
    okkwpwwhhwPWWWWo
    opwkkwwpWWWPWWPo
    owwwwwwwWPWKKWWo
    owpwwkkwWKKWWWWo
    okkwpwwkPWWWPKKo
    owwkwwwwWWPWKWPo
    .oowwwpwWKKWWoo.
    ...oowkkKWPoo...
    .....oowWoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oowwpwoo....
    ..oowkkwwwwpoo..
    owwpwwwkkwwwwwwo
    owwwkwwwwwpkkwWo
    opwwwkkwwwwwWWPo
    owwkkwwpwwWWKKWo
    owwwwkkwWPKKWWWo
    oggwwwwpWWWWWPWo
    ossggwwwWWWPWWWo
    owsssggwPWWWGGKo
    okwwsswwWKGGSSWo
    .oowwwwpKWSSWoo.
    ...ookkwWWWoo...
    .....oowPoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       wwpwwwwp
       gwkwwpww
       pwwwwwww
       wwwppgkg
       wpwwwwpp
       pgkwwwww
       wwwwwwpw
       wwwwwwww
       """},
      # A curl lifts and shows its warm inner face.
      {4,
       """
       wwpwwwwp
       wwwwgkkw
       wppggppw
       wpsssggw
       wwpsspww
       kgwwwwwp
       wwpwpgkw
       wwwwwwww
       """},
      # The dark eye of a shed limb.
      {2,
       """
       wwpwwwwp
       wwwpgwwp
       wpgkkgpw
       wgkpgkgw
       ppgggwpp
       wpwwwwwp
       pwwwwkgw
       wwwwwwww
       """}
    ],
    top: """
    kwwpwwkw
    wmhhhhmw
    phmmmmhw
    whmhhmhw
    whmnhmhp
    whmmmmhw
    wmhhhhmw
    wkwwpwwk
    """
  )

  leaves(WhiteBirchLeaves,
    palette: %{
      o: {42, 62, 32},
      l: {173, 194, 81},
      g: {149, 174, 71},
      s: {126, 154, 65},
      k: {104, 134, 62},
      y: {216, 184, 104},
      c: {168, 132, 70}
    },
    # Small diamonds that let the light through, and two fine catkins.
    icon: """
    ......oooo......
    ....oolglkoo....
    ..oolgkllgklloo.
    .oglllkglkllglo.
    oglkglklkglkgkso
    olgkkglllkgkslko
    oglgkgkgskgsssko
    oklkglgkkskksgko
    ogkglllgsksgkkso
    olgkglkyskgsskso
    ollgkkgyksksksko
    oglkglkcysskgsko
    .oogllgkyksskoo.
    ...ooglkcksoo...
    .....oogkoo.....
    .......oo.......
    """,
    side: [
      {9,
       """
       glgsskgg
       lllgsggl
       glggslgg
       sgskggss
       ssgglgks
       gglllgsg
       lgglggsg
       gssggksl
       """},
      {5,
       """
       gskglgss
       lggllgsg
       glgggsgg
       sggskgll
       ksgggglg
       ggllgsss
       glgggskg
       ggsksggl
       """},
      # Catkins.
      {2,
       """
       glgsskgg
       lllgsgyc
       glggslyc
       sgskggcs
       sygllgks
       gcylggsg
       gycgggsg
       gssggksl
       """}
    ]
  )

  root(WhiteBirchRoot,
    palette: %{
      o: {62, 54, 53},
      h: {242, 223, 182},
      m: {214, 182, 130},
      r: {230, 225, 211},
      p: {210, 204, 193},
      q: {174, 167, 157},
      d: {112, 100, 95},
      k: {84, 74, 70},
      s: {219, 184, 128}
    },
    # It straddles what it grew on.
    icon: """
    ................
    ......oooo......
    .....ohmmho.....
    .....orhhqo.....
    .....orkpqo.....
    ....orrpkpqo....
    ....orprpqqo....
    ...orpqoorpqo...
    ...orkdo.orpqo..
    ..orpqo...orqo..
    ..orpdo...orkdo.
    ..orpo.....orqo.
    .orpqo.....orpo.
    .orqqpo....opqdo
    ..oooooo....ooo.
    ................
    """,
    # Leave the charcoal dashes visible even on the narrow middle of a root.
    side: [
      {3,
       """
       rrprrrrp
       rrrrpqkr
       rrprrrrr
       rqkkrrrp
       prrrrprr
       rrrrkkqr
       rrprrrrr
       rrrrrrrr
       """},
      {2,
       """
       rrprrrrp
       rqkrrrrr
       rrrrrprr
       rrprqqqr
       pqkrrssr
       rrrrprrr
       rrrkqrrp
       rrrrrrrr
       """}
    ]
  )

  branch(WhiteBirchBranch,
    palette: %{
      o: {62, 55, 55},
      w: {230, 225, 211},
      p: {210, 204, 193},
      q: {174, 167, 157},
      k: {84, 74, 70},
      h: {242, 223, 182},
      n: {206, 170, 116}
    },
    # Slim and upright, with twigs on alternate sides.
    icon: """
    ................
    .......oo....oo.
    ......owpo..owpo
    ......owqo.owqo.
    .oo...okqoowqo..
    owpo..owpowqo...
    .owpo.owwpqo....
    ..owpoowpqo.....
    ...owpowqo......
    ....owwkqo......
    .....owpqo......
    .....owkko......
    .....owpqo......
    .....ohnno......
    ......ooo.......
    ................
    """,
    side: [
      {8,
       """
       wwpwqwwp
       wkkwwwpw
       pwwwpwwq
       wwqwwkkw
       wpwwwwwp
       qwwkwwpw
       wwpwwqww
       pwwwpwkk
       """},
      # A ring of bark has peeled away.
      {2,
       """
       wwpwqwwp
       wkkwwwpw
       pwqqqqwq
       wqhnhhqw
       wphhnhnp
       qwppppww
       wwpwwqww
       pwwwpwkk
       """}
    ]
  )

  # Copper hazel: smooth polished rods side by side, with pale pores and pale cut ends.

  trunk(CopperHazelLog, CopperHazelBark,
    palette: %{
      o: {58, 29, 23},
      l: {196, 131, 76},
      c: {175, 107, 63},
      d: {153, 87, 55},
      e: {123, 70, 48},
      y: {216, 160, 105},
      L: {164, 97, 59},
      C: {138, 74, 45},
      D: {110, 56, 37},
      E: {80, 40, 30},
      Y: {184, 136, 96},
      h: {245, 224, 180},
      m: {224, 191, 138},
      n: {184, 142, 92}
    },
    # Three rods grown into one stem.
    log: """
    ......oooo......
    ....oochhcoo....
    ..oochhmmhhcoo..
    occhcchhhhcchcco
    ochhhhccchhhhcLo
    oclchmmhchnhCLEo
    ocledchhhcCLEDCo
    ocledclcLCCLEDCo
    ocledylcLCCLEYCo
    oclydclcLYCLEDCo
    ocledclcLCCLEDCo
    ocledclyLCCYEDCo
    .ooedclcLCCLEoo.
    ...ooclcLCCoo...
    .....oocLoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oolcceoo....
    ..oolccellccoo..
    olccellcyellccdo
    oclleccllccelcLo
    oclycellcccdCLEo
    ocledcclcdCLEDCo
    ocledclcLCCLEDCo
    ocledclcLCCYEDCo
    ocyedylcLCCLEDCo
    ocleeeecLYCLEDCo
    ocledlllDDDLEYCo
    .ooedclcLLLDDoo.
    ...ooclyLCCoo...
    .....oocLoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       cledclcd
       cledclcd
       cledylcd
       cledclcd
       clydclcd
       cledcccd
       cledclyd
       cledclcd
       """},
      # The ring where a bud once sat.
      {5,
       """
       cledclcd
       cledclyd
       cledeeed
       cledlllc
       eeedclcd
       llldclcd
       cydcclcd
       cledclcd
       """},
      # The pale stub of a cut cane.
      {1,
       """
       cledclcd
       cleeeecd
       clehhmed
       clehnmed
       clemmmed
       cldeeecd
       cledclyd
       cledclcd
       """}
    ],
    top: """
    dccddccd
    chhcchhc
    chmhhmhc
    dchhmhcd
    dchmnhcd
    chmhhmhc
    chhcchhc
    dccddccd
    """
  )

  leaves(CopperHazelLeaves,
    palette: %{
      o: {28, 48, 27},
      l: {137, 164, 68},
      g: {112, 145, 59},
      s: {90, 125, 55},
      k: {71, 103, 49},
      y: {236, 196, 88},
      c: {190, 140, 54},
      n: {206, 150, 88}
    },
    # Broad hearts and hanging gold catkins.
    icon: """
    ......oooo......
    ....ookllkoo....
    ..oolgkgllgkgoo.
    .ollgllkgklglgo.
    ogllllgklglllgko
    okgllgkglgllgkso
    olkggklllgkgksgo
    ollkkgllgksksggo
    olllgkggksgksgko
    ogllykgkkgggskso
    okggysksygggskso
    olkkcyksyksskgso
    .oolkygscyskkoo.
    ...ookcskcsoo...
    .....ookyoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       llkllgks
       lglllgkg
       glllgskl
       kgggskgl
       skgkslll
       ggskglgl
       llgkgllg
       gllgkggk
       """},
      {5,
       """
       skgllkll
       gksgllgl
       lgkglllg
       llgkgggs
       llgskgsk
       gsskllkl
       kkgllgll
       gkgglllg
       """},
      # Gold catkins.
      {2,
       """
       llkllgks
       lgylygkg
       glcgyskl
       kgygcygl
       skckycll
       ggskgcgl
       llgkgllg
       gllgkggk
       """},
      # Two nuts in their folded husks.
      {1,
       """
       llkllgks
       lglllgkg
       glkkkskl
       kglnlngl
       skncncll
       ggskkkgl
       llgkgllg
       gllgkggk
       """}
    ]
  )

  root(CopperHazelRoot,
    palette: %{
      o: {54, 29, 23},
      h: {245, 224, 180},
      m: {216, 178, 124},
      r: {196, 131, 76},
      p: {175, 107, 63},
      q: {153, 87, 55},
      d: {123, 70, 48},
      y: {216, 160, 105}
    },
    # The knotted stool that all the canes rise from.
    icon: """
    ................
    ..ooo....ooo....
    .ohmho..ohmho...
    .orhpo..orhpooo.
    .orpqo..orpqohmo
    ..orpqo.orpqorpo
    ..orpqoorpqorpqo
    ...orrprrpprpqo.
    ..orrpqqrrpqpdo.
    .orrqddqprpppqdo
    .orpqddqppqrrpdo
    orrppqqpqqdqppqo
    orpqdppqdddoqpdo
    oqpdoqqdoo.oqqdo
    .ooo.ooo....ooo.
    ................
    """,
    side: [
      {3,
       """
       prdqprpq
       prqqpryq
       prdqprpq
       pryqprrp
       rqqpprqq
       rdqpryqp
       ddpprqpp
       prdqprpq
       """},
      {2,
       """
       prdqprpq
       pryqprpq
       prdqprpq
       prdddprq
       prrrrddq
       rpqprrrp
       qpryqprq
       prdqprpq
       """}
    ]
  )

  branch(CopperHazelBranch,
    palette: %{
      o: {60, 30, 23},
      h: {245, 224, 180},
      m: {218, 182, 128},
      l: {196, 131, 76},
      c: {175, 107, 63},
      d: {153, 87, 55},
      e: {123, 70, 48},
      y: {216, 160, 105}
    },
    # Straight rods with pale ends.
    icon: """
    ................
    ..oo....oo...oo.
    .ohmo..ohmo.ohmo
    .olco..olco.olco
    .olco..olco.olco
    ..olco.olcoolco.
    ..olco.olcoolco.
    ..olcoolcdolco..
    ...olcolcdolco..
    ...olcolcolcdo..
    ....olllcoldo...
    ....olcclcddo...
    .....olccceo....
    .....olcddeo....
    ......ooooo.....
    ................
    """,
    side: [
      {8,
       """
       lccdlccd
       lccdlcyd
       lcydlccd
       cccdlccc
       lccdcccd
       lccelccd
       lccdlccd
       cycdlcce
       """},
      {2,
       """
       lccdlccd
       lccdlcyd
       eeedlccd
       lllcdddc
       lccdlllc
       lccelccd
       lccdlccd
       cycdlcce
       """}
    ]
  )

  # Flag alder: nearly black scales, with russet wood in the cracks between them.

  trunk(FlagAlderLog, FlagAlderBark,
    palette: %{
      o: {22, 18, 20},
      g: {90, 81, 73},
      d: {73, 63, 58},
      k: {54, 48, 47},
      r: {127, 80, 49},
      b: {102, 62, 43},
      G: {72, 63, 61},
      D: {52, 45, 45},
      K: {31, 26, 29},
      R: {112, 53, 34},
      h: {240, 152, 88},
      m: {214, 112, 57},
      n: {168, 76, 40}
    },
    log: """
    ......oooo......
    ....ookggkoo....
    ..ookghhhhgkoo..
    okghhmmmmmmhhgko
    oggmmmhhhhmmmgGo
    odkkgmmnnmgkGGDo
    odkggkgmmgKKDDKo
    okkddkggGGKGKDKo
    oggkdkddDDKDDKGo
    oddkkrddDKKDKGDo
    odkrggkkKRGKKDDo
    okkgddkgGGDGGDKo
    .oodddkdDDKDDoo.
    ...ookkdDKKoo...
    .....oorKoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....ooggkgoo....
    ..ooggdkgddkoo..
    oggdkkggddkkggko
    oddkggdkrkggdkGo
    odkkddkggdkkGGDo
    odkggkkddkKKDDKo
    okkddkggGGKGKDKo
    oggkdkddDDKDDKGo
    orbrkrddDKKDKGDo
    okrbrgkkKRGKKDDo
    oggkddkgGGDGGDKo
    .oogddkdDDKDDoo.
    ...ookkdDKKoo...
    .....oorKoo.....
    .......oo.......
    """,
    side: [
      {7,
       """
       ggdkggdk
       dddkdddk
       ddkrddkk
       kkkgkkrg
       kggdkggd
       kdddkddd
       rddkkddk
       kkkrkkkk
       """},
      # Broader scales.
      {5,
       """
       ggdkggdk
       dddkdddk
       dddgdddk
       kdddddkr
       kkddkkgg
       gkkrkgdd
       ddkkkddk
       kkkrkkkk
       """},
      # A lost scale.
      {2,
       """
       ggdkggdk
       dddkdddk
       ddkkddkr
       krrrkkkg
       kgrbrkgd
       kdbrbkdd
       kddkkkdk
       kkkrkkkk
       """}
    ],
    top: """
    kgkkggkk
    ghhhhhhk
    khmmmmhg
    ghmnnmhk
    khmnmmhg
    ghmmmmhk
    khhhhhhg
    kkggkkgk
    """
  )

  leaves(FlagAlderLeaves,
    palette: %{
      o: {18, 33, 26},
      l: {108, 140, 77},
      g: {86, 122, 68},
      s: {69, 103, 63},
      k: {50, 82, 55},
      c: {104, 70, 50},
      n: {54, 37, 32}
    },
    # Blunt round leaves in tiers, with dark button cones below them.
    icon: """
    ......oooo......
    ....oogllgoo....
    ..ooggllllggoo..
    ogllgklllgkgllgo
    ollllgkggkgllllo
    ogllgkkggkkgllso
    okggkgllllgkggko
    okkkglllgggskkko
    ogllggggggsssggo
    ollllgkskksgggso
    ogllgkcnksksssko
    okkkkgnnkcnkkkko
    .oogllgkgnnssoo.
    ...oogggsssoo...
    .....ookkoo.....
    .......oo.......
    """,
    side: [
      {9,
       """
       kgllgkss
       gllllgkg
       glllggkl
       sggggskl
       kskkskgg
       gllgskkk
       llllgsgl
       glggskll
       """},
      {5,
       """
       llgkskgl
       lggskgll
       ggskglll
       skkkglgg
       kglgksgs
       gllllgkk
       gllggskg
       ksggskgl
       """},
      # Button cones.
      {2,
       """
       kgllgkss
       gllllgkg
       glllggkl
       sgggkskl
       kcnkcnkg
       gnnsnnkk
       llkcngsl
       glgnnkll
       """}
    ]
  )

  root(FlagAlderRoot,
    palette: %{
      o: {21, 18, 20},
      h: {240, 152, 88},
      m: {204, 102, 52},
      r: {90, 81, 73},
      p: {73, 63, 58},
      q: {54, 48, 47},
      d: {34, 28, 31},
      s: {176, 164, 140},
      c: {127, 80, 49}
    },
    # Splayed toes with the pale line of an old flood.
    icon: """
    ................
    .....ooooo......
    ....ohmmmho.....
    ....orhhhqo.....
    ....orppqdo.....
    ....orprpqdo....
    ...orrpqrpqdo...
    ..orrpqqprpqdo..
    ..orpqdrpqrpqdo.
    .ossqdosspoosqdo
    .orpdoorpqoorpdo
    orpqdoorpqdoorpo
    orpdo.orppdo.oro
    oqpdo.oqpqdo.oqo
    .ooo...oooo...o.
    ................
    """,
    side: [
      {3,
       """
       rrpqrrpq
       ppqpppqp
       qqcppqqq
       rrqqqrrc
       pppqrppp
       ppqppqqq
       qqrppqrr
       qqqcqqqq
       """},
      # Silt that dried on the wood.
      {1,
       """
       rrpqrrpq
       pppqpppq
       pqqqppqc
       qrrqqcrr
       sssqsqss
       qppqpppq
       pcqqppqq
       qqqcqqqq
       """}
    ]
  )

  branch(FlagAlderBranch,
    palette: %{
      o: {23, 19, 21},
      h: {240, 152, 88},
      m: {198, 98, 50},
      r: {90, 81, 73},
      p: {73, 63, 58},
      q: {54, 48, 47},
      d: {36, 30, 32},
      c: {127, 80, 49}
    },
    # Held straight out like the pole of a flag, over a short torn spur.
    icon: """
    ................
    ................
    ............oo..
    ...oo......orpo.
    ..orpo....orpo..
    ..orpqo..orpqo..
    ooorrpqoorpqdooo
    ohhrrrrrrrrrrrpo
    ohmpppcppppcppqo
    omrqqqqrqqqqqqdo
    oooddddrpdddddo.
    ....ooorpqoooo..
    ......orhmo.....
    ......ohmmo.....
    .......ooo......
    ................
    """,
    side: [
      {8,
       """
       rrpqrppq
       ppqdppqd
       qddrpqdr
       drrppcrp
       rppqqdpp
       ppqdcrrq
       cddrrppq
       qrpppqqd
       """},
      # The orange scar of a torn spur.
      {1,
       """
       rrpqrppq
       ppqdppqd
       qdcmmcdr
       drmhhmcp
       rpmhmmpp
       ppcmmcrq
       cddrrppq
       qrpppqqd
       """}
    ]
  )

  # Red willow: dark red ridges that lean across one another around pale, buttery wood.

  trunk(RedWillowLog, RedWillowBark,
    palette: %{
      o: {42, 18, 21},
      l: {168, 85, 63},
      r: {148, 70, 57},
      d: {124, 57, 50},
      k: {96, 45, 43},
      L: {140, 63, 50},
      R: {112, 46, 40},
      D: {82, 34, 34},
      K: {53, 23, 27},
      h: {250, 229, 170},
      m: {234, 203, 136},
      n: {202, 162, 98}
    },
    log: """
    ......oooo......
    ....oorllroo....
    ..oorlhhhhlroo..
    orlhhhmmmmhhhlro
    olrhmmmhnmmmhrLo
    orlrlhmmmmhlRLRo
    odrlkrlhhlRLRKDo
    okdrlkrlLRKDRLRo
    orkdrlkrRKDRLRKo
    olrkdrlkKDRLRKDo
    orlrkrldDRLRKKDo
    odrlrdrlLLRKDRLo
    .oorlrdrRRDRLoo.
    ...oolrdRRLoo...
    .....oolLoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oolrkroo....
    ..oolrkdrlrkoo..
    olrkdrlrkdrlrkro
    orlrkdrlrkdrlrLo
    orlrlrkdrlrkRLRo
    odrlkrlrkrRLRKDo
    okdrlkrlLRKDRLRo
    orkdrlkrRKDRLRKo
    olrkdrlkKDRLRKDo
    olrrkrldDRLRKKDo
    orldrrlrLLRKDRLo
    .oordlrdRRDRLoo.
    ...oolrkKRLoo...
    .....oorRoo.....
    .......oo.......
    """,
    side: [
      {7,
       """
       lrkdrlrk
       rlrkdrlr
       drlrkkrl
       kdrlrkdr
       rkdrlrkd
       lrkkrlrk
       rlrdrlrk
       lrkdrlrk
       """},
      # Two ridges cross.
      {5,
       """
       lrkdrlrk
       rlrkrlrk
       krlrlrkd
       dkrllkdr
       rdlrrlkr
       rlrkkrlr
       lrkddrlr
       lrkdrlrk
       """},
      # Smooth young skin in a healed split.
      {1,
       """
       lrkdrlrk
       rkddlrkr
       rkllrldk
       dklrlldk
       rkllrldr
       lkdlldkr
       rlkddkrk
       lrkdrlrk
       """}
    ],
    top: """
    rlrrlrlr
    lhhhhhhr
    rhmmmmhl
    lhmhmmhr
    rhmmnmhr
    lhmmmmhl
    rhhhhhhr
    rlrlrrlr
    """
  )

  # Its leaves hang, so they keep their direction.
  leaves(RedWillowLeaves,
    palette: %{
      o: {38, 50, 32},
      w: {168, 190, 130},
      l: {144, 169, 100},
      g: {122, 151, 82},
      s: {103, 132, 73},
      k: {80, 110, 64},
      r: {182, 74, 54},
      y: {226, 224, 206}
    },
    icon: """
    ......oooo......
    ....oolrlgoo....
    ..oolgrlwgrloo..
    olwgrlglrgwlrgoo
    olgrlwgrlwgrlgso
    owgrlgkrwgkrgkso
    olkrwgklrgsrkgso
    ogklrgswgksgrsko
    olgwrkglgsgkrgso
    owglkrwgksgrksko
    olkgwrglsgkrsgko
    ogolgkwgkgsosoko
    .o.owoglgoko.o..
    ...olo.wso.o....
    ....o..oko......
    ........o.......
    """,
    side: [
      {8,
       """
       lgkwrgsl
       lsklrgkw
       gskgrskl
       kglsrlgk
       kwgkwgsl
       glgklgkw
       slskgsgl
       kgkgksgl
       """},
      {6,
       """
       lgkwrgsl
       wgkgrskg
       lsglkgks
       gkslgkwk
       ksgwsklg
       gwkskslg
       glgkglgs
       kgkgkgsl
       """},
      # Silver catkins at the tips.
      {2,
       """
       lgkwrgsl
       lskyrgkw
       gygyrskl
       kylwrlgk
       kwgkygsl
       glgkygkw
       slskwsgl
       kgkgksgl
       """}
    ],
    top: """
    lgskglwg
    gwlgksgs
    krrlgkgl
    gsgrrwlk
    lgksgrrg
    wlgkgsgl
    sgglwgks
    gkslgskg
    """,
    upright: true
  )

  root(RedWillowRoot,
    palette: %{
      o: {42, 19, 21},
      h: {250, 229, 170},
      m: {222, 186, 118},
      l: {168, 85, 63},
      r: {148, 70, 57},
      p: {124, 57, 50},
      q: {96, 45, 43},
      d: {62, 28, 31}
    },
    # Loops that wrap a bank and let the water through.
    icon: """
    ................
    ...oooo.........
    ..ohmmho........
    ..olhhqo.ooo....
    ..olrpqoolrpoo..
    ..olrrplrpqqrpo.
    .olrpqrrpdooorpo
    .olpqorpqo..olpo
    olrpo.olpqoolpqo
    olpo...olrplrqo.
    olpo..ooolrrpdo.
    orpqoolrrpqolrpo
    .orrplrpqdo.olpo
    ..oppqqddo..oqpo
    ...ooooo.....oo.
    ................
    """,
    side: [
      {3,
       """
       lrqprlrq
       rlrqprlr
       prlrqprl
       qprlrqlr
       lrqprlrq
       rlrqqprl
       prlrqrlr
       lrqprlrq
       """},
      # Strands cross.
      {2,
       """
       lrqprlrq
       rlrqlrqp
       prllrqpr
       qrlrqqrl
       rlrqprlr
       lrqprlrq
       rqprllrq
       lrqprlrq
       """}
    ]
  )

  branch(RedWillowBranch,
    palette: %{
      o: {46, 19, 22},
      h: {250, 229, 170},
      m: {222, 186, 118},
      l: {168, 85, 63},
      r: {148, 70, 57},
      p: {124, 57, 50},
      q: {96, 45, 43}
    },
    # One sweeping arm with whips that trail from its tip.
    icon: """
    ................
    .......ooooo....
    .....oolllrloo..
    ....olrrrprrrpo.
    ...olrppoorprlro
    ...orpqo.olopopo
    ..olrpo..oro.olo
    ..orpqo...olo.oo
    ..olpo....oro.ro
    .olrpo....opo.oo
    .orpqo...olo....
    .olrqo...oro....
    olrpo.....o.....
    ohmmo...........
    .ooo............
    ................
    """,
    side: [
      {8,
       """
       lrrplrpq
       rrpqrrpl
       rpqlrpqr
       pplrrpqr
       qlrrppll
       lrrpqlrr
       rrpqlrrp
       rpqprrpp
       """},
      # The pale nick of a stripped whip.
      {1,
       """
       lrrplrpq
       rrpqrrpl
       rpqhmpqr
       pplhhmqr
       qlrqmpll
       lrrpqlrr
       rrpqlrrp
       rpqprrpp
       """}
    ]
  )

  # Wing maple: smooth ash-gray skin, scars in facing pairs and a golden ripple in the wood.

  trunk(WingMapleLog, WingMapleBark,
    palette: %{
      o: {50, 48, 51},
      l: {179, 175, 164},
      a: {163, 159, 151},
      d: {148, 145, 139},
      e: {124, 121, 121},
      L: {144, 142, 139},
      A: {125, 122, 121},
      D: {103, 101, 102},
      E: {76, 74, 78},
      h: {246, 210, 132},
      m: {224, 174, 90},
      n: {184, 130, 62}
    },
    log: """
    ......oooo......
    ....oodaadoo....
    ..oodahmmhadoo..
    odahmhhmmhhmhado
    oadmhmmnnmmhmdAo
    olaadhmhhmhdAALo
    oalaadammdALAALo
    oalaeaaaAAAALAAo
    oalaadeaAAEALAAo
    oalaaaadDEAALADo
    odaalaaaAAAAAAAo
    oaaalaaaALAADAAo
    .oodaalaALAAAoo.
    ...ooalaAAAoo...
    .....ooaAoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oolaaloo....
    ..oolaaaaaaloo..
    olaadaaaaaadaalo
    oalaaeaaaaeaalAo
    olaaaadeedaaAALo
    oalaaaaddaALAALo
    oaeaaaaaAAAALEAo
    oalaeaaaAAEALAAo
    oalaadeaAEAALADo
    odaaaaadDAAAAAAo
    oaaalaaaALAADAAo
    .oodaalaALAAAoo.
    ...ooalaAAAoo...
    .....ooaAoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       alaadaal
       alaadaaa
       aaaaaala
       aadaaala
       ladaaaaa
       laaaadaa
       aaalaaaa
       alaadaal
       """},
      # The scars of two facing twigs.
      {4,
       """
       alaadaal
       aeaaaaea
       adeaaeda
       aadeedaa
       aaaddaaa
       alaaaala
       aaaaaaaa
       alaadaal
       """},
      # A shallow wrinkle.
      {3,
       """
       alaadaal
       aaaaaala
       addaaaaa
       aaedddaa
       llaaaeda
       aaallaaa
       adaaaala
       alaadaal
       """}
    ],
    top: """
    aladalaa
    dhmhhmhl
    ahhmmhha
    amhnmhma
    lmhmnhmd
    ahhmmhha
    ahmhhmha
    aaladala
    """
  )

  leaves(WingMapleLeaves,
    palette: %{
      o: {32, 48, 28},
      l: {143, 172, 79},
      g: {119, 154, 66},
      s: {98, 135, 61},
      k: {78, 113, 51},
      w: {232, 158, 72},
      c: {234, 112, 92},
      r: {178, 70, 66}
    },
    # Five-pointed leaves with warm tips over a pair of coral seeds.
    icon: """
    ......oooo......
    ....ookwlkoo....
    ..ookgkllkgkoo..
    owkgllllllllgkwo
    ollkkgllllgkkllo
    ogllllgllgkglsso
    oklllkgkkgksgsko
    owgllgkggkwgggko
    okllllksgkkggsso
    oglkkgcskckssgko
    olkgkccrccckskso
    ogkwkcrkkrcwkgko
    .ookgrkgskrgsoo.
    ...ookllgskoo...
    .....oogsoo.....
    .......oo.......
    """,
    side: [
      {8,
       """
       kklkkskg
       lklkllkg
       kglllgkk
       lllllllk
       kglllgks
       klgkglkl
       kgkskgkl
       skkglkgg
       """},
      # Warm tips.
      {5,
       """
       gksgkkwk
       lkkkwkll
       wklkglll
       kllllkgl
       lllllgkk
       kglgkskg
       kwkklkgl
       skgkgkkl
       """},
      # Seed pairs.
      {2,
       """
       kklkkskg
       lkllckcg
       kglccrcc
       lllcrkrc
       kglllgks
       ckcggllk
       ccrcckgl
       crkrckgg
       """}
    ]
  )

  root(WingMapleRoot,
    palette: %{
      o: {48, 45, 48},
      h: {246, 210, 132},
      m: {212, 160, 82},
      r: {179, 175, 164},
      p: {163, 159, 151},
      q: {148, 145, 139},
      d: {124, 121, 121}
    },
    # Two shallow arms that grip a slope from both sides.
    icon: """
    ................
    ................
    .....oooooo.....
    ....ohmmmmho....
    ....orhhhhqo....
    ....orprpqqo....
    ....orppqpqo....
    ...orrpqpppqo...
    ..orrppqdpppqoo.
    oorrppqddqpppqqo
    orrppqdoodqpppqo
    orpqqdo..oqdpppo
    oqpdoo....oodpqo
    .ooo........ooo.
    ................
    ................
    """,
    side: [
      {3,
       """
       prppqppr
       prppqppp
       rpppqppp
       pppppprp
       ppprpppr
       pprppppp
       pppqpppp
       prppqppr
       """},
      {2,
       """
       prppqppr
       pprppppp
       ppprppqp
       pppppqdp
       pqppdqpp
       ppqqpppp
       rpppprpp
       prppqppr
       """}
    ]
  )

  branch(WingMapleBranch,
    palette: %{
      o: {50, 47, 50},
      h: {246, 210, 132},
      m: {208, 156, 78},
      r: {179, 175, 164},
      p: {163, 159, 151},
      q: {148, 145, 139},
      d: {124, 121, 121}
    },
    # Two arms leave one fork at the same height.
    icon: """
    ................
    .oo..........oo.
    orpo........orpo
    orpqo......orpqo
    .orpqo....orpqo.
    .orrpqo..orppqo.
    ..orrpqoorppqo..
    ...orrpqrppqo...
    ....orrppppo....
    .....orppqo.....
    .....orpqdo.....
    .....orppqo.....
    .....orpqdo.....
    .....ohhmmo.....
    ......oooo......
    ................
    """,
    side: [
      {8,
       """
       rpppqppr
       pprppppp
       ppppprpq
       qpprpppp
       ppppqppr
       rpqppppp
       pppprrpp
       pqpppppq
       """},
      # The ring below a pair of buds.
      {2,
       """
       rpppqppr
       pprppppp
       pdpppppd
       qqdqqdqq
       rrpddprr
       rpqppppp
       pppprrpp
       pqpppppq
       """}
    ]
  )

  # Seam elm: a gray braid that runs with the shaft over dark interlocked wood.

  trunk(SeamElmLog, SeamElmBark,
    palette: %{
      o: {30, 27, 30},
      r: {135, 127, 111},
      p: {118, 110, 98},
      q: {99, 93, 87},
      d: {77, 72, 71},
      R: {112, 106, 101},
      P: {90, 84, 82},
      Q: {66, 60, 62},
      D: {42, 38, 42},
      h: {158, 110, 76},
      m: {122, 80, 56},
      n: {84, 53, 42}
    },
    log: """
    ......oooo......
    ....ooqrpqoo....
    ..ooqphmmhrqoo..
    orphmnmhhnmmhpqo
    oqrmhhnmmhhnmrRo
    orpqrmmnnmmpPQDo
    oqrpdqphmrDRPQRo
    odqrpdrpRPQRPDDo
    orpdrrpqQRPRQDRo
    orpdqrpdDQRPQDRo
    oqrprpqdDRPRPQPo
    odqrrpdrRPDQRPDo
    .oorpqrpRPDDRoo.
    ...oorpqQRPoo...
    .....oorPoo.....
    .......oo.......
    """,
    bark: """
    ......oooo......
    ....oorpdroo....
    ..oorpqdrpqroo..
    orpqdrprpqdrpqro
    oqrprpqdrprpqdRo
    orpqrpdqrpqpPQDo
    oqrpdqrprpDRPQRo
    odqrpdrpRPQRPDDo
    orpdrrpqQRPRQDRo
    orpdqrpdDQRPQDRo
    oqrprpqdDRPRPQPo
    odqrrpdrRPDQRPDo
    .oorpqrpRPDDRoo.
    ...oorpqQRPoo...
    .....oorPoo.....
    .......oo.......
    """,
    side: [
      {7,
       """
       qrpdqqrp
       dqrpdrpq
       ddqrrpqd
       dqqrppqd
       ddrpqrpd
       drpqdqrp
       qrpdqqrp
       qrpdqqrp
       """},
      # The other strand passes in front.
      {5,
       """
       qrpdqqrp
       qrpdqrpd
       dqrprpqd
       ddqrrpdd
       dqrpdrpd
       qrpqddrp
       qrpdqqrp
       qrpdqqrp
       """},
      # Loose strands around a deep crack.
      {2,
       """
       qrpdqqrp
       qrpdqqrp
       rpqddrpq
       rpdddqrp
       qrpdddrp
       qrpqddrp
       dqrpdqrp
       qrpdqqrp
       """}
    ],
    top: """
    qpdrpqdp
    phmmnhmq
    rmnhmmnd
    dhmnnhmp
    pnhmnmhr
    qmmnhnmp
    dhnmmhmq
    pqdprpdq
    """
  )

  leaves(SeamElmLeaves,
    palette: %{
      o: {28, 38, 30},
      l: {132, 151, 83},
      g: {110, 131, 72},
      s: {89, 111, 63},
      k: {68, 90, 54},
      w: {216, 220, 152},
      y: {168, 164, 92}
    },
    # Leaves with a saw edge and a crooked base, and bunches of thin round seeds.
    icon: """
    ......oooo......
    ....ooklgkoo....
    ..ookglklgkgoo..
    okglgllgkglkllgo
    oglklgkwwkglglko
    oklgkgwyywkglkso
    oglkglkwwksgksgo
    olgkllgkkgksgkso
    oklglklgsksgsgko
    ogllkgkkgsgksgso
    olgwwkglskwwkkgo
    okwyywkgkwyywsko
    .ookwwkgskwwkoo.
    ...ooglksgkoo...
    .....oogsoo.....
    .......oo.......
    """,
    side: [
      {9,
       """
       kgllgkkg
       glllsgkg
       gllsllgk
       kgsllglk
       gkgllgkg
       lgkkgkgl
       llgkkgll
       slgggkgl
       """},
      {5,
       """
       ggkkgllg
       lgkgllsl
       lgkglsll
       gkkgsllg
       kgglggkk
       gllgkkgg
       glsgkgll
       kglgkgls
       """},
      # Seeds.
      {2,
       """
       kgllgkkg
       glllswwg
       gllswyyw
       kgsllwwk
       gkwwgkkg
       lwyywkgl
       llwwkgll
       slgggkgl
       """}
    ]
  )

  root(SeamElmRoot,
    palette: %{
      o: {30, 27, 30},
      h: {158, 110, 76},
      m: {112, 72, 52},
      r: {135, 127, 111},
      p: {118, 110, 98},
      q: {99, 93, 87},
      d: {77, 72, 71}
    },
    # A narrow waist above a fan that goes straight down into the slots.
    icon: """
    ................
    .....oooooo.....
    ....ohmmmmho....
    .....orhhqo.....
    ......orqo......
    ......opqo......
    .....orpqdo.....
    ....orrpqpdo....
    ...orprqrpqpo...
    ..orpqrpqrpqpo..
    .orpqorpqoprqpo.
    orpqdorpdorpdqpo
    orpdo.orpdorpdpo
    orpo..orpo.orpdo
    orqo..oqpo.oqpoo
    .oo....oo...oo..
    """,
    side: [
      {3,
       """
       qrpdqqrp
       dqrpqrpd
       ddqrrpqd
       dqrppqdd
       qrpqddrp
       rpqddqrp
       pqdqrpqd
       qrpdqqrp
       """},
      {2,
       """
       qrpdqqrp
       qrpdqrpd
       dqrpdrpq
       ddqrrpqd
       dqrpqrpd
       qrpddqrp
       rpqdqqrp
       qrpdqqrp
       """}
    ]
  )

  branch(SeamElmBranch,
    palette: %{
      o: {32, 29, 32},
      h: {158, 110, 76},
      m: {112, 72, 52},
      r: {135, 127, 111},
      p: {118, 110, 98},
      q: {99, 93, 87},
      d: {77, 72, 71}
    },
    # Limbs that sweep up together into a vase.
    icon: """
    ................
    oo....oo.....oo.
    orpo.orpo...orpo
    .orpoorpo..orpo.
    .orpqorpo..orqo.
    ..orpoorpoorpo..
    ..orpqorpoorqo..
    ...orpqrporpqo..
    ...orpqrprpqo...
    ....orprpqpdo...
    ....orrprpqo....
    .....orpqpdo....
    .....orrpqo.....
    .....ohhmmo.....
    ......oooo......
    ................
    """,
    side: [
      {8,
       """
       rpqdrrpq
       prpqrpqd
       qrrprpdq
       dqrrpqdr
       qrpprpqr
       rpqdqrpp
       rpddqrrp
       prpqrpqq
       """},
      # The scar of a lost twig.
      {1,
       """
       rpqdrrpq
       prpqrpqd
       qrqddqdq
       dqdhhdqr
       qrdhmdqr
       rpqddrpp
       rpddqrrp
       prpqrpqq
       """}
    ]
  )
end
