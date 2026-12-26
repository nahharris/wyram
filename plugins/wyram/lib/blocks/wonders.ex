defmodule Wyram.Blocks.Wonders.Patterns do
  @moduledoc false

  # A solid colored sheet, with broken bevels that catch the light. The
  # cream seam on its upper edge makes a one-block landing legible.
  defmacro sailglass(name, opacity, palette) do
    quote do
      defblock unquote(name) do
        template Wyram.Blocks.Solid

        capability %Wyram.Capability.Material{
                     mode: :blended,
                     opacity: unquote(opacity),
                     icon: %Wyram.Block.Icon{
                       palette: unquote(palette),
                       drawing: """
                       ......oooo......
                       ....oohhhhoo....
                       ..oohhllbbhhoo..
                       oohhllbbllbbhhoo
                       ohhhbbllbbllhdso
                       ohllhhbbllhhdmso
                       ohbblbhhhhdmmhso
                       olbblmblhldmhlso
                       olbllbblhmshllso
                       olblbblhhslllmso
                       ohhbblhlhllmmmso
                       ohlblhlbhmmmssso
                       ..ohhlblhmmsoo..
                       ....ohllhmoo....
                       ......oooo......
                       ................
                       """
                     },
                     texture: %Wyram.Block.Texture{
                       palette: unquote(palette),
                       side: [
                         {5,
                          """
                          bbblbbbh
                          bblbbbhl
                          blbbbhll
                          mbbbllbb
                          mbblbbbl
                          mblbbblb
                          slmblmbb
                          smmmlbbb
                          """},
                         {3,
                          """
                          bbbbhllb
                          mbbhlbbb
                          bbllbbbb
                          bllbbblb
                          llbbblbm
                          lbbblbmm
                          bbblbbms
                          bblbmmms
                          """}
                       ],
                       top: """
                       hhhhhlhh
                       lbblblbl
                       lmblbbbl
                       hlbbbmml
                       hblmbmmb
                       lmlbbmml
                       lbbbbbbb
                       mssmmssm
                       """
                     }
                   },
                   override: true
      end
    end
  end

  # The long forked veins continue through a cup in bud, in bloom and in seed.
  defmacro ribbed(name, palette) do
    quote do
      defblock unquote(name) do
        template Wyram.Blocks.Solid

        capability %Wyram.Capability.Material{
                     icon: %Wyram.Block.Icon{
                       palette: unquote(palette),
                       drawing: """
                       ......oooo......
                       ....oohhhhoo....
                       ..oohlbbblhhoo..
                       oohlbllllbbblhoo
                       ohhlbhhhhbbhlmso
                       olbhhhllbhhmlmso
                       olblblhhhmlmlmso
                       oblbblbhsmmlbmso
                       obllblblsmlblsso
                       omblblblsblmlsso
                       ombbllblsllmsmso
                       osmbblblslmsmsso
                       ..omblblslsmoo..
                       ....omblsmoo....
                       ......oooo......
                       ................
                       """
                     },
                     texture: %Wyram.Block.Texture{
                       palette: unquote(palette),
                       upright: true,
                       side: [
                         {4,
                          """
                          lmbbhmbl
                          blmbhmbl
                          mblbhmlb
                          mblbhmlb
                          mbblhllb
                          bbbbhllm
                          bbblhlmm
                          mbblhlmm
                          """},
                         {3,
                          """
                          bhmbbmbl
                          bhlmbmbl
                          blhlmlbb
                          mbhllbbb
                          mbhllbbl
                          mbhlbblb
                          bblhllbm
                          bblhlbmm
                          """}
                       ],
                       top: """
                       lbhbbllm
                       bblblbbl
                       llhlmmbl
                       bmhblhhl
                       mbhhlmbb
                       llhlbbml
                       bhlbblbb
                       mlbllmbb
                       """
                     }
                   },
                   override: true
      end
    end
  end
end

defmodule Wyram.Blocks.Wonders do
  @moduledoc "Building stock and ground cover of the four outer Surface families."
  use Wyram.Plugin.Catalog, kind: :block
  import Wyram.Blocks.SurfaceArt
  import Wyram.Blocks.Wonders.Patterns
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Material, Surface}

  # All four are flower tissue. Even the stalk gives no timber.
  ribbed(ChaliceStem, %{
    o: {30, 51, 35},
    h: {159, 195, 97},
    l: {114, 161, 77},
    b: {86, 134, 71},
    m: {67, 109, 59},
    s: {46, 79, 46}
  })

  ribbed(RedPetal, %{
    o: {75, 20, 39},
    h: {255, 146, 103},
    l: {240, 86, 74},
    b: {214, 55, 59},
    m: {184, 43, 59},
    s: {141, 30, 52}
  })

  ribbed(ChaliceHusk, %{
    o: {63, 35, 26},
    h: {238, 182, 99},
    l: {203, 132, 67},
    b: {175, 98, 53},
    m: {145, 78, 49},
    s: {111, 54, 40}
  })

  ribbed(NightPetal, %{
    o: {56, 28, 61},
    h: {255, 244, 225},
    l: {250, 180, 181},
    b: {223, 110, 142},
    m: {185, 76, 126},
    s: {142, 52, 105}
  })

  flora(ChaliceBud, :flower, {78, 138, 57}, {242, 64, 62})
  flora(PetalFall, :carpet, {179, 46, 51}, {255, 123, 97})

  terrain(PaleSiltstone, :rock, {198, 171, 143}, {241, 215, 174})

  sailglass(AmberSailglass, 165, %{
    o: {91, 46, 28},
    h: {255, 239, 154},
    l: {255, 195, 85},
    b: {241, 140, 57},
    m: {204, 96, 47},
    d: {171, 80, 41},
    s: {139, 68, 42}
  })

  sailglass(GreenSailglass, 165, %{
    o: {13, 62, 69},
    h: {215, 255, 226},
    l: {117, 243, 213},
    b: {52, 196, 182},
    m: {25, 141, 157},
    d: {27, 116, 136},
    s: {32, 85, 106}
  })

  sailglass(FrostedSailglass, 213, %{
    o: {71, 77, 101},
    h: {255, 253, 239},
    l: {233, 236, 241},
    b: {205, 215, 231},
    m: {177, 191, 213},
    d: {146, 161, 184},
    s: {124, 137, 165}
  })

  flora(GlassChips, :carpet, {105, 168, 163}, {230, 253, 242})
  flora(LeeBroom, :shrub, {112, 129, 68}, {250, 197, 68})

  terrain(RoofIce, :ice, {115, 181, 224}, {217, 244, 255})
  flora(WinterBloom, :flower, {70, 139, 105}, {255, 141, 180})

  # The flower is inside solid ice. It leaves a hole in the roof when lifted.
  defblock IceBlossom do
    template Wyram.Blocks.Solid
    capability %Surface{slipperiness: 0.8}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {41, 68, 102},
                     h: {227, 251, 255},
                     c: {161, 217, 247},
                     i: {116, 184, 231},
                     d: {77, 141, 198},
                     p: {242, 106, 155},
                     w: {255, 209, 202},
                     g: {58, 131, 126}
                   },
                   drawing: """
                   ......oooo......
                   ....oohhhhoo....
                   ..oohhccccchoo..
                   oohhccciicccccoo
                   ohhhhccicccchido
                   ohcchhhccchhcido
                   occwwchhhhcciddo
                   ocwppwhchccdiddo
                   oiwpppiihciiddco
                   oicppcichiddicdo
                   oicggccihddicddo
                   oicggigihdicdddo
                   ..oggicihdddoo..
                   ....ogcihdoo....
                   ......oooo......
                   ................
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     h: {227, 251, 255},
                     c: {161, 217, 247},
                     i: {116, 184, 231},
                     d: {77, 141, 198},
                     p: {242, 106, 155},
                     w: {255, 209, 202},
                     g: {58, 131, 126}
                   },
                   upright: true,
                   side: """
                   iichiiic
                   icicwphc
                   ccwppwci
                   iippwhii
                   idcpgici
                   iccigigd
                   hciiggdi
                   ciidgiii
                   """,
                   top: """
                   iciiihic
                   ciiihcci
                   iicwpcic
                   iiwppwci
                   icpwwpci
                   hciwpidc
                   cciidcci
                   ciicciii
                   """
                 }
               },
               override: true
  end

  wood(DwarfWillow, {128, 62, 69}, {238, 184, 149}, {107, 149, 133}, {205, 217, 193})
  wood(PanePlum, {102, 92, 104}, {218, 144, 137}, {72, 138, 124}, {241, 219, 227})

  terrain(Pumice, :gravel, {153, 149, 148}, {90, 85, 96})
  flora(MoonShell, :carpet, {165, 162, 203}, {250, 243, 231})
  wood(ArchMangrove, {125, 75, 48}, {217, 117, 71}, {50, 113, 63}, {137, 175, 76})
end
