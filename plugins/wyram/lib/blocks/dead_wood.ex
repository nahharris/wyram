defmodule Wyram.Blocks.DeadTrees do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Material, Tags}

  defblock DeadWood do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:log"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {48, 32, 26},
                     s: {79, 49, 38},
                     b: {126, 83, 56},
                     p: {162, 118, 78},
                     t: {212, 176, 121}
                   },
                   drawing: """
                   ......oooo......
                   ....oottptoo....
                   ..oottpbptptoo..
                   ootppbssbbbpttoo
                   opotppbbptptooso
                   otpoottpptoopbso
                   otpbsboooobsbpso
                   oppbssbtpsbspbso
                   osptbsbtpsbspbso
                   osptbspopsbbspbo
                   obpptsbopsbpbpbo
                   obspbsbopsppbpso
                   .oosbspppsbsboo.
                   ...oobptpbsoo...
                   .....oobboo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     s: {76, 52, 41},
                     b: {101, 71, 54},
                     p: {126, 87, 61},
                     r: {147, 107, 76},
                     t: {180, 143, 101}
                   },
                   side: [
                     {5,
                      """
                      bprpbspr
                      bprpbbpr
                      psrpbbpr
                      psrrpbpp
                      pbrrpbps
                      bbrppbps
                      bprpbspb
                      bprpbspr
                      """},
                     {4,
                      """
                      bprpbspr
                      bprpbspp
                      bprbbprp
                      bprsbrrp
                      pprsbprb
                      bprbpppb
                      bpppbspb
                      bprpbspr
                      """},
                     {1,
                      """
                      bprpbspr
                      brrbpspr
                      brtbsppr
                      prtsbprp
                      ptssbprp
                      prsbpprp
                      brrpbspr
                      bprpbspr
                      """}
                   ],
                   top: """
                   bppbprpb
                   prrbrtrp
                   prtspprr
                   brpssptp
                   prpbbptp
                   rtppprrb
                   prrttrpr
                   bprppbpp
                   """
                 }
               },
               override: true
  end
end
