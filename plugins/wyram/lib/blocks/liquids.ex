defmodule Wyram.Blocks.Liquids do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.Texture
  alias Wyram.Capability.{Liquid, Material}

  defblock Water do
    template Wyram.Blocks.Fluid
    capability %Liquid{flow_ms: 200, max_level: 7}

    capability %Material{
      mode: :blended,
      opacity: 180,
      texture: %Texture{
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
    capability %Liquid{flow_ms: 800, max_level: 3}

    capability %Material{
      mode: :emissive,
      texture: %Texture{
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
