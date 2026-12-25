defmodule Example.Blocks do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Geometry, Material, Tags}

  defblock AmberRail do
    capability %Tags{names: ["example:amber"]}
    capability %Geometry{shape: %Wyram.Shape.Connecting{holds: ["example:amber"]}}

    capability %Material{
      texture: %Texture{
        palette: %{a: {213, 130, 43}, b: {231, 156, 54}, c: {183, 97, 33}, d: {255, 201, 95}},
        side: """
        aaaabbaa
        acaabbba
        ccaaabba
        aaabdaaa
        aaabaaca
        baaaacca
        bbaaaabb
        abbaaaba
        """
      },
      icon: %Icon{
        palette: %{o: {93, 47, 24}, a: {227, 136, 36}, h: {255, 207, 93}, c: {165, 78, 22}},
        drawing: """
        ................
        ......oooo......
        .....ohhhho.....
        .....oaaaco.....
        .....oaaaco.....
        .oooooaaacooooo.
        ohhhhhaaachhhhho
        oaaaaaaaacaaaaao
        occcccaaacccccco
        .oooooaaacooooo.
        .....oaaaco.....
        .....oaaaco.....
        .....oaaaco.....
        .....occcco.....
        ......oooo......
        ................
        """
      }
    }
  end

  defblock Amber, id: "amber" do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["example:amber"]}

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

  # Bones of the Coilbacks, from young to old. None is the rock they lie in.
  defblock BrightAmber do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["example:amber"]}
    capability %Material{color: {255, 236, 178}}, override: true
  end

  defblock PaleAmber do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["example:amber"]}
    capability %Material{color: {214, 178, 118}}, override: true
  end

  defblock DullAmber do
    template Wyram.Blocks.Solid
    capability %Tags{names: ["example:amber"]}
    capability %Material{color: {138, 122, 100}}, override: true
  end
end
