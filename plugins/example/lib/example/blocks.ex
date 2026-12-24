defmodule Example.Blocks do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.Texture
  alias Wyram.Capability.Material

  defblock Amber, id: "amber" do
    template Wyram.Blocks.Solid

    capability %Material{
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
