defmodule Wyram.Blocks.Wooden do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.Texture
  alias Wyram.Capability.Material

  defblock Wood do
    template Wyram.Blocks.Solid

    capability %Material{
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     p: {110, 76, 46},
                     q: {86, 58, 37},
                     r: {134, 95, 58},
                     s: {66, 45, 31},
                     t: {168, 128, 84}
                   },
                   # The furrows of all drawings meet at the edges.
                   side: [
                     {6,
                      """
                      pqrpsprq
                      pqrpsppq
                      psrpqprq
                      pqrqqpsq
                      ppsqrpsq
                      pqsqrppq
                      rqpqrprq
                      rqrpsprq
                      """},
                     {4,
                      """
                      pqrpsprq
                      ppqrspqq
                      rpqrsprq
                      rpqpqprs
                      rqspqprs
                      pqspqrpq
                      pqrpspqq
                      pqrpsprq
                      """},
                     # A knot.
                     {1,
                      """
                      pqrpsprq
                      pqpqqprq
                      pqqrrqpq
                      pqrssrqq
                      pqrssrqq
                      pqqrrqpq
                      pqpqqprq
                      pqrpsprq
                      """},
                     # Bark that came off.
                     {1,
                      """
                      pqrpsprq
                      pqsttsrq
                      pqsttrsq
                      psttrtsq
                      pstrttsq
                      pqsttrsq
                      pqrstsrq
                      pqrpsprq
                      """}
                   ],
                   top: """
                   qqpqqpqq
                   qrrrrrrq
                   prttttrp
                   qrtrrtrq
                   qrtrrtrq
                   prttttrp
                   qrrrrrrq
                   qqpqqpqq
                   """
                 }
               },
               override: true
  end

  defblock Leaves do
    template Wyram.Blocks.Solid

    capability %Material{
                 texture: %Texture{
                   palette: %{
                     u: {66, 102, 56},
                     v: {84, 124, 64},
                     w: {45, 74, 43},
                     x: {112, 150, 78},
                     y: {150, 112, 58}
                   },
                   side: [
                     {6,
                      """
                      uvuwuvxu
                      wuvuuwuv
                      uvxuwuuu
                      uwuuvuvw
                      vuuwuxuu
                      uuvuuwuv
                      xuwuvuuw
                      uvuuuvwu
                      """},
                     {5,
                      """
                      wuuvuuwu
                      uvxuuvuu
                      uuvwuuuv
                      vuuuwuxv
                      uwuvuuuu
                      uuuxvuwu
                      vwuuuuvu
                      uuvuwuuv
                      """},
                     # The first leaves of autumn.
                     {1,
                      """
                      uvuwuvxu
                      wuyuuwuv
                      uvyyuuuu
                      uwuuvuvw
                      vuuwuyuu
                      uuvuuyyv
                      xuwuvuuw
                      uvuuuvwu
                      """}
                   ]
                 }
               },
               override: true
  end
end
