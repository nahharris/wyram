defmodule Wyram.Blocks.Ocean do
  @moduledoc "The silt of the open sea, and the shell beds, kelp and luminous corals of the shallows."
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Geometry, Material, Tags}
  alias Wyram.Shape.Connecting

  # Dark and cool, so that pale bones stand out on it.
  defblock Silt do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 texture: %Texture{
                   palette: %{
                     s: {49, 57, 61},
                     b: {63, 73, 75},
                     p: {77, 89, 88},
                     h: {104, 117, 111}
                   },
                   side: [
                     {8,
                      """
                      bbbbppbb
                      ppbbbbbb
                      bbbbbbss
                      ssbbbbbb
                      bbbbpppb
                      pbbbbbbb
                      bbbssbbb
                      bbbbbbbb
                      """},
                     {5,
                      """
                      bbbbbbbb
                      bppbbbsb
                      bbbbbbbb
                      bbbsbbpp
                      ssbbbbbb
                      bbbpppbb
                      bbbbbbbb
                      bsbbbbbb
                      """},
                     # Something small sank here.
                     {1,
                      """
                      bbbbbppb
                      bpbbbbbb
                      bbbshbbb
                      bbshpsbb
                      bbbssbbb
                      ppbbbbbs
                      bbbbppbb
                      bbbbbbbb
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock ShellSand do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:soil"]}

    capability %Material{
                 texture: %Texture{
                   palette: %{
                     s: {172, 151, 117},
                     b: {206, 187, 148},
                     p: {222, 206, 167},
                     h: {247, 232, 197}
                   },
                   side: [
                     {8,
                      """
                      bbbppppb
                      pppbbbbb
                      bbbbbssb
                      ssbbbbbb
                      bbbppppp
                      pppbbbbb
                      bbbbbsbb
                      bbbsbbbb
                      """},
                     {5,
                      """
                      ppbbbbbp
                      bbbbbppb
                      bppppbbb
                      bbbbbbsb
                      bbbssbbb
                      ppbbbbbp
                      bbpppppb
                      bbbbbbbb
                      """},
                     {2,
                      """
                      bbbbbppp
                      pbpppbbb
                      bbbbbbsb
                      bsshppbb
                      bbhphsbb
                      pbbssbbp
                      bppppppb
                      bbbbbbsb
                      """}
                   ]
                 }
               },
               override: true
  end

  defblock Kelp do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:kelp"]}

    capability %Geometry{
      shape: %Connecting{width: 2, holds: ["wyram:kelp", "wyram:kelp_blade", "wyram:soil"]}
    }

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     s: {23, 55, 37},
                     b: {60, 121, 57},
                     p: {139, 179, 62},
                     h: {219, 216, 92}
                   },
                   drawing: """
                   ..........sss...
                   .........spps...
                   ........sphbs...
                   ..sss..sphbs....
                   ..spps.sphbs....
                   ..sbhpsspbs.....
                   ...sbppshbs.sss.
                   ....ssbspbsspps.
                   ......sshbsphbs.
                   ..ssss.spbphbs..
                   ..sphpsshbbss...
                   ...sbppspbs.....
                   ....ssbshbs.....
                   ......sspbs.....
                   .......shbs.....
                   .......ssss.....
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     s: {47, 100, 13},
                     b: {112, 169, 16},
                     p: {178, 211, 28},
                     h: {239, 234, 55}
                   },
                   side: """
                   sbpbpsbb
                   sbbppssb
                   bsbppbsb
                   bsbphbsb
                   bspphbsb
                   sbppbbsb
                   sbpbpsbb
                   sbpbpsbb
                   """
                 }
               },
               override: true
  end

  defblock KelpBlade do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:kelp_blade"]}
    capability %Geometry{shape: %Connecting{width: 4, holds: ["wyram:kelp"]}}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     s: {23, 55, 37},
                     b: {60, 121, 57},
                     p: {139, 179, 62},
                     h: {219, 216, 92}
                   },
                   drawing: """
                   ................
                   ..........sssss.
                   ........ssppphs.
                   .......sppphhbs.
                   ......sppphppbs.
                   .....sppphbpbs..
                   ....sppphbpbs...
                   ....spphbppbs...
                   ....sphbppbs....
                   ...sphbbsss.....
                   ...shbss........
                   ..shbs..........
                   ..sbs...........
                   .sbs............
                   .ss.............
                   ................
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     s: {61, 132, 8},
                     b: {131, 199, 14},
                     p: {195, 233, 20},
                     h: {255, 248, 45}
                   },
                   side: """
                   sbphppbs
                   sbpphpps
                   ssbphpbs
                   sbphppbs
                   bpphpbsb
                   bphppbss
                   sbhppbbs
                   sbphppbs
                   """
                 }
               },
               override: true
  end

  defblock SeaGrass do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:sea_grass"]}
    capability %Geometry{shape: %Connecting{width: 2, holds: ["wyram:sea_grass", "wyram:soil"]}}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     s: {31, 81, 45},
                     b: {46, 141, 64},
                     p: {114, 196, 64},
                     h: {198, 222, 66}
                   },
                   drawing: """
                   ................
                   .........ss.....
                   ........shs.....
                   ...ss..shs......
                   ...shs.sps...ss.
                   ...spssps...shs.
                   ....spsps..sps..
                   ....sbsps.sps...
                   ..ss.sbss.sbs...
                   ..spssbsssbs....
                   ...sbssbsbs.sss.
                   ....sbssbbssps..
                   ....ssbbbbpbs...
                   ......sbbbss....
                   .......sss......
                   ................
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     s: {35, 105, 28},
                     b: {48, 151, 46},
                     p: {109, 197, 42},
                     h: {196, 221, 47}
                   },
                   side: """
                   bpspphsp
                   bpsphpbp
                   spbhppbs
                   bpsppsbp
                   bpsppsbp
                   bspbpshp
                   bspbpshp
                   bpspphsp
                   """
                 }
               },
               override: true
  end

  defblock FireCoral do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:coral"]}
    capability %Geometry{shape: %Connecting{width: 3, holds: ["wyram:coral", "wyram:soil"]}}

    capability %Material{
                 mode: :emissive,
                 icon: %Icon{
                   palette: %{
                     s: {97, 34, 55},
                     b: {202, 58, 65},
                     p: {252, 117, 72},
                     h: {255, 220, 135}
                   },
                   drawing: """
                   .......ss.......
                   ......shps......
                   ......spbs...ss.
                   ..ss..spbs..shps
                   .shps.spbs..spbs
                   .spbs.spbs..spbs
                   .spbs.spbssspbbs
                   .spbs.spbpppbbs.
                   .spbssspbbssss..
                   .spbppppbs......
                   ..ssbbbpbs.ss...
                   ....ssspbsspps..
                   ......spbppbs...
                   .....spbbbss....
                   ....spbbbbs.....
                   ....sssssss.....
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     s: {132, 29, 52},
                     b: {198, 51, 48},
                     p: {239, 97, 50},
                     h: {254, 174, 88}
                   },
                   side: """
                   bbsbppbb
                   bpbphspb
                   pshbppbb
                   bppbbsbp
                   bsbppbbp
                   bbphsppb
                   ppbppbhs
                   bhsbbbpp
                   """
                 }
               },
               override: true
  end

  defblock MoonCoral do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:coral"]}
    capability %Geometry{shape: %Connecting{width: 2, holds: ["wyram:coral", "wyram:soil"]}}

    capability %Material{
                 mode: :emissive,
                 icon: %Icon{
                   palette: %{
                     s: {31, 54, 91},
                     b: {47, 135, 163},
                     p: {75, 211, 203},
                     h: {193, 255, 210}
                   },
                   drawing: """
                   ................
                   ................
                   ......ssss......
                   ....ssphhpss....
                   ...sphpppphps...
                   ...spbbppbbps...
                   .ssspbshpsbpsss.
                   sphspbppppbpshps
                   spbsbppbbppbsbps
                   spbpbbbbbbbbpbps
                   .sbppbbppbbppbs.
                   ..sbbpphhppbbs..
                   ...ssbbbbbbss...
                   .....ssssss.....
                   ................
                   ................
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     s: {34, 74, 122},
                     b: {42, 127, 163},
                     p: {61, 190, 187},
                     h: {126, 235, 201}
                   },
                   side: """
                   bbpppbbb
                   bphbhppb
                   ppbsbbhp
                   bpsbpbbp
                   bbphppbb
                   pbbbpbhp
                   hppbbpsb
                   bbphbbpb
                   """
                 }
               },
               override: true
  end
end
