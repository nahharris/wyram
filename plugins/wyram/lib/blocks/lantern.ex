defmodule Wyram.Blocks.Lantern do
  @moduledoc """
  Mantle oak whose furrows hold the last sunlight of the day.

  Only the amber letters of the drawings do, and they light nothing around them. The glow
  belongs to the material, so a strip keeps it wherever somebody puts it up.
  """
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Geometry, Material, Tags}
  alias Wyram.Shape.Connecting

  defblock LanternBark do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:log"]}

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {32, 23, 20},
                     b: {94, 65, 43},
                     h: {226, 174, 96},
                     n: {182, 122, 58},
                     r: {136, 98, 64},
                     p: {108, 76, 50},
                     q: {80, 54, 38},
                     a: {244, 174, 58},
                     m: {198, 122, 36},
                     c: {87, 61, 42},
                     i: {66, 45, 33},
                     e: {42, 31, 26}
                   },
                   drawing: """
                   ......oooo......
                   ....oobhhboo....
                   ..oobhhnnhhboo..
                   obhhnnhhhhnnhhbo
                   orbhhnnhhnnhhbeo
                   orpabhhnnhhbcmeo
                   orpaqrbhhbeccmeo
                   orpaqrpacieccmeo
                   orpaqrpaciecmieo
                   oppaqrpmcieimieo
                   orpmaqpmcceimiio
                   orpqarpacieccmeo
                   .ooqarpacieccoo.
                   ...oorpacieoo...
                   .....oopioo.....
                   .......oo.......
                   """
                 },
                 # The bark of `MantleOakLog` with amber in its middle furrow. The edges of
                 # all drawings meet, also those of the ordinary log.
                 texture: %Texture{
                   upright: true,
                   afterglow: [:a, :m],
                   palette: %{
                     r: {130, 94, 62},
                     p: {105, 74, 49},
                     q: {78, 53, 37},
                     d: {48, 35, 29},
                     s: {34, 25, 22},
                     a: {238, 166, 54},
                     m: {190, 114, 34},
                     h: {218, 166, 90},
                     k: {188, 130, 64},
                     n: {150, 96, 46}
                   },
                   side: [
                     {6,
                      """
                      rppqarpd
                      rppqarpq
                      rpqmarpq
                      rpqarppd
                      ppqarppm
                      rpqmarpa
                      rppqarpm
                      rppqarpd
                      """},
                     # Two ridges trade places, and the amber goes with the furrow.
                     {4,
                      """
                      rppqarpd
                      rpqmappd
                      ppqarppq
                      pqmarpqd
                      qmarrpqd
                      darrppqm
                      qrppqmpd
                      rppqarpd
                      """},
                     # A knot with light around it.
                     {1,
                      """
                      rppqarpd
                      rpqamrpd
                      rqmppqpd
                      papsspqm
                      pmpsspqa
                      rqmppqpd
                      rpqamrpd
                      rppqarpd
                      """}
                   ],
                   # Cut wood is that of any mantle oak.
                   top: """
                   dqpqqpqd
                   qhhhhhhq
                   phkkkkhp
                   qhkhhkhq
                   qhkhnkhq
                   phkkkkhp
                   qhhhhhhq
                   dqpqqpqd
                   """
                 }
               },
               override: true
  end

  # A thin batten. Strips over one another make a longer one, and wood beside it holds it.
  defblock LanternStrip do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["wyram:lantern_strip"]}

    capability %Geometry{
      shape: %Connecting{width: 2, holds: ["wyram:lantern_strip", "wyram:log"]}
    }

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     o: {32, 23, 20},
                     r: {136, 98, 64},
                     p: {108, 76, 50},
                     q: {80, 54, 38},
                     a: {244, 174, 58},
                     m: {198, 122, 36},
                     h: {226, 174, 96}
                   },
                   drawing: """
                   ..........ooo...
                   .........ohhho..
                   ........orpaqo..
                   ........orpaqo..
                   .......orpaqo...
                   .......orpaqo...
                   ......orpmaqo...
                   ......orpaqo....
                   .....orpaqqo....
                   .....orpaqo.....
                   ....orpmaqo.....
                   ....orpaqo......
                   ...orpaqqo......
                   ...orpaqo.......
                   ...oqqqo........
                   ....ooo.........
                   """
                 },
                 # The middle two columns are the ones that a strip on its own shows.
                 texture: %Texture{
                   upright: true,
                   afterglow: [:a, :m],
                   palette: %{
                     r: {130, 94, 62},
                     p: {105, 74, 49},
                     q: {78, 53, 37},
                     a: {238, 166, 54},
                     m: {190, 114, 34},
                     h: {218, 166, 90},
                     k: {188, 130, 64}
                   },
                   side: [
                     {3,
                      """
                      rppqarpq
                      rppqarpq
                      rpqmarpq
                      rpqarppq
                      rpqarppq
                      rpqmarpq
                      rppqarpq
                      rppqarpq
                      """},
                     {2,
                      """
                      rppqarpq
                      rpqmarpq
                      rpqarppq
                      rpqmmrpq
                      rppqarpq
                      rppqarpq
                      rppqmrpq
                      rppqarpq
                      """}
                   ],
                   top: """
                   hhkhhkhh
                   khhkhhkh
                   hhkhhkhh
                   khhkhhkh
                   hhkhhkhh
                   khhkhhkh
                   hhkhhkhh
                   khhkhhkh
                   """
                 }
               },
               override: true
  end
end
