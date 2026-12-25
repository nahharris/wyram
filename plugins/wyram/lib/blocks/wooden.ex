defmodule Wyram.Blocks.Wooden do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.Material

  defblock Wood do
    template Wyram.Blocks.Solid
    capability %Wyram.Capability.Tags{names: ["wyram:log"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     c: {84, 57, 36},
                     p: {114, 79, 48},
                     v: {146, 104, 64},
                     q: {88, 60, 38},
                     i: {102, 70, 44},
                     s: {62, 42, 28},
                     h: {142, 102, 64},
                     r: {126, 88, 54},
                     t: {204, 162, 110},
                     o: {40, 26, 18},
                     u: {168, 124, 78},
                     e: {64, 43, 28}
                   },
                   drawing: """
                   ......oooo......
                   ....oorttroo....
                   ..oortuuuutroo..
                   ortuuttttttuutro
                   opqrtuutvtuureco
                   ohpqprtuutriecio
                   ohpqphsrrceiecio
                   ohpqphspeciecieo
                   ohqqphspeciecieo
                   ospqphqpcieciceo
                   ohpqsphpecieeieo
                   ohpsqphpeciecieo
                   .oopqphscieceoo.
                   ...oopqhcieoo...
                   .....oopcoo.....
                   .......oo.......
                   """
                 },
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
    capability %Wyram.Capability.Tags{names: ["wyram:leaves"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     y: {176, 126, 60},
                     c: {54, 86, 47},
                     v: {70, 108, 56},
                     i: {72, 110, 58},
                     a: {74, 114, 58},
                     b: {54, 86, 47},
                     h: {98, 142, 74},
                     n: {38, 60, 36},
                     t: {96, 140, 70},
                     o: {24, 38, 24},
                     u: {134, 176, 92},
                     e: {38, 62, 37}
                   },
                   drawing: """
                   ......oooo......
                   ....ootutvoo....
                   ..ooutvttutnoo..
                   ovutntuttvtuttvo
                   oabtutvnutyttceo
                   ohabnvtutvuiceco
                   oabnhbatveiccneo
                   oahabahbcceiceco
                   onbhanabiecniceo
                   oahabhyaeciceceo
                   obabnaahcneiccio
                   oahbahbneciceieo
                   .oobahabceicnoo.
                   ...oonahiecoo...
                   .....oobeoo.....
                   .......oo.......
                   """
                 },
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
