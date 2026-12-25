defmodule Wyram.Blocks.Trees do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Geometry, Material, Tags}
  alias Wyram.Shape.Connecting

  defblock Root do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:root"]}

    capability %Geometry{
      shape: %Connecting{holds: ["wyram:log", "wyram:root", "wyram:soil", "wyram:bone"]}
    }

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {39, 27, 20},
                     s: {68, 44, 31},
                     b: {99, 67, 40},
                     p: {138, 94, 52},
                     t: {192, 144, 85}
                   },
                   drawing: """
                   .....oooo.......
                   ....ottppo......
                   ....opbbso......
                   ....opbbso......
                   ...opppbso......
                   ...opbbbsoo.....
                   ..oppbbbbbpo....
                   .opbbsobbsbpo...
                   .opbso.opbsspo..
                   opbso..opbsooo..
                   obso...opbso....
                   oso...opbso.....
                   oo...opbso......
                   ....obso........
                   ....ooo.........
                   ................
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     s: {63, 43, 30},
                     b: {84, 55, 36},
                     p: {105, 71, 42},
                     r: {127, 88, 54}
                   },
                   side: """
                   bpbbssbp
                   pbssbbpr
                   bbppprrp
                   prrppbbb
                   pbbbsbbp
                   ssbbppbb
                   bppprpps
                   prpbbssb
                   """
                 }
               },
               override: true
  end

  defblock Branch do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:branch"]}
    capability %Geometry{shape: %Connecting{holds: ["wyram:log", "wyram:branch", "wyram:leaves"]}}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {42, 27, 19},
                     s: {76, 47, 30},
                     b: {114, 76, 43},
                     p: {147, 104, 60},
                     t: {215, 173, 107}
                   },
                   drawing: """
                   ................
                   ............ooo.
                   ...........ottpo
                   ..........opbbso
                   ....ooo..opbbso.
                   ....oto.opbbso..
                   ....opbopbbso...
                   ....opppbbso....
                   .....opbbso.....
                   ....opbbso......
                   ...opbbso.......
                   ..opbbso........
                   .ottbso.........
                   .otpto..........
                   ..ooo...........
                   ................
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     s: {74, 49, 32},
                     b: {102, 68, 41},
                     p: {131, 89, 51},
                     r: {159, 116, 70}
                   },
                   side: """
                   ppbbsbbp
                   bssbbppb
                   bpppprpp
                   prrppbbp
                   bbbbsbbb
                   ppbbbsbp
                   bprppppb
                   sbbbppbs
                   """
                 }
               },
               override: true
  end
end
