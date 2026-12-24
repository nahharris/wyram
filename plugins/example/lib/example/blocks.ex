defmodule Example.Blocks do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.Material

  defblock Amber, id: "amber" do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     c: {198, 108, 20},
                     v: {234, 156, 44},
                     i: {222, 138, 34},
                     a: {230, 146, 36},
                     b: {208, 118, 24},
                     h: {252, 194, 88},
                     n: {74, 40, 16},
                     t: {250, 188, 78},
                     o: {96, 50, 14},
                     u: {255, 232, 158},
                     e: {172, 86, 14}
                   },
                   drawing: """
                   ......oooo......
                   ....oouuttoo....
                   ..oouutttvttoo..
                   outttvttttttttto
                   ohautttttttvucco
                   ohhaauttttuicceo
                   ohaaaaauucccccco
                   ohanaanaiccccceo
                   oaaannaacciccceo
                   oaannnabciccceeo
                   oananaabicccceco
                   oaaaaabbcccceceo
                   .oohaabbccceeoo.
                   ...ooabbcceoo...
                   .....oobeoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {232, 154, 44},
                     b: {244, 178, 72},
                     c: {206, 124, 28},
                     d: {112, 66, 24}
                   },
                   side: [
                     {12,
                      """
                      aabaaaca
                      abbaacca
                      abaaaaaa
                      aaaacaaa
                      caaaaaba
                      ccaaabba
                      aaacabaa
                      aaaaaaaa
                      """},
                     # Something got caught in it.
                     {1,
                      """
                      aabaaaca
                      abdaadca
                      abadaaaa
                      aaaddaaa
                      caaddaba
                      ccdaadba
                      aaacabaa
                      aaaaaaaa
                      """}
                   ]
                 }
               },
               override: true
  end
end
