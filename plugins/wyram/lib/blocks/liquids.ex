defmodule Wyram.Blocks.Liquids do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.{Liquid, Material}

  defblock Water do
    template Wyram.Blocks.Fluid
    capability %Liquid{flow_ms: 200, max_level: 7}

    capability %Material{
      icon: %Icon{
        palette: %{
          a: {30, 112, 152},
          b: {64, 150, 188},
          w: {168, 220, 236},
          o: {40, 42, 52},
          M: {146, 152, 164},
          L: {196, 202, 212},
          D: {100, 106, 120}
        },
        drawing: """
        ......oooo......
        ....ooLLLLoo....
        ...oLLooooLLo...
        ..oLoo....ooLo..
        ..oLLLLLLLLLLo..
        .oLawbaaaabbaDo.
        .oLaabbwaaabaDo.
        .oLLaaaaaaaaDDo.
        .oLMDDDDDDDDDDo.
        ..oLMMMMMMMDDo..
        ..oLMMMMMMMDDo..
        ..oDDDDDDDDDDo..
        ...oLMMMMMDDo...
        ...oLMMMMMDDo...
        ....oLMMMDDo....
        .....oooooo.....
        """
      },
      mode: :blended,
      opacity: 180,
      texture: %Texture{
        motion: 1.5,
        palette: %{a: {22, 98, 136}, b: {30, 112, 152}, c: {64, 144, 180}},
        side: [
          {3,
           """
           aaabaaaa
           abbaaaaa
           aaaaabba
           aaaaaaab
           baaaaaaa
           abaabaaa
           aaaaabaa
           aabaaaaa
           """},
          {2,
           """
           aaaaaaaa
           aabccbaa
           abaaaabb
           aaaaaaaa
           aaabaaaa
           bcbaaabc
           aaaaaaaa
           aaaaabaa
           """}
        ]
      }
    }
  end

  defblock Lava do
    template Wyram.Blocks.Fluid
    capability %Liquid{flow_ms: 800, max_level: 3, thickness: 3.0, buoyancy: 1.1}

    capability %Material{
      icon: %Icon{
        palette: %{
          a: {236, 82, 16},
          b: {255, 150, 40},
          w: {255, 220, 120},
          o: {40, 42, 52},
          M: {146, 152, 164},
          L: {196, 202, 212},
          D: {100, 106, 120}
        },
        drawing: """
        ......oooo......
        ....ooLLLLoo....
        ...oLLooooLLo...
        ..oLoo....ooLo..
        ..oLLLLLLLLLLo..
        .oLawbaaaabbaDo.
        .oLaabbwaaabaDo.
        .oLLaaaaaaaaDDo.
        .oLMDDDDDDDDDDo.
        ..oLMMMMMMMDDo..
        ..oLMMMMMMMDDo..
        ..oDDDDDDDDDDo..
        ...oLMMMMMDDo...
        ...oLMMMMMDDo...
        ....oLMMMDDo....
        .....oooooo.....
        """
      },
      mode: :emissive,
      texture: %Texture{
        motion: 0.375,
        palette: %{
          I: {245, 90, 18},
          J: {255, 150, 40},
          K: {196, 48, 10},
          L: {255, 208, 100},
          M: {92, 34, 24}
        },
        side: [
          {4,
           """
           IIJIKIII
           IJLJIIKI
           KIJIIIII
           IIIIKIJI
           IKIIIJLJ
           IIIJIIJI
           JIKIIIIK
           IIIIKIIJ
           """},
          # Crust that cooled down.
          {1,
           """
           IIJIIIII
           IKKKIIJI
           KMMMKIII
           KMMMMKIJ
           IKMMKIII
           IIKKIIJI
           JIIIIIKK
           IIJIIIIJ
           """}
        ]
      }
    }
  end
end
