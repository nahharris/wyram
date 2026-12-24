defmodule Wyram.Blocks.Skies do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.Texture
  alias Wyram.Capability.Material

  # The water of the islands: it runs in their brooks and falls from their edges. It is no
  # liquid, so it stays where the world put it and never floods the land below.
  defblock Brook do
    template Wyram.Blocks.Fluid

    capability %Material{
      mode: :blended,
      opacity: 175,
      texture: %Texture{
        motion: 2.5,
        palette: %{a: {112, 182, 218}, b: {158, 210, 234}, c: {232, 246, 252}},
        side: [
          {3,
           """
           abaabaaa
           abaabaca
           aaaabaca
           abaaaaca
           abaabaaa
           acaabaaa
           acaabaab
           aaaabaab
           """},
          {2,
           """
           aabaaaba
           aabaaaba
           caaaabaa
           caabaaaa
           caabaaba
           aaabaaba
           aabaaaaa
           aabaacaa
           """}
        ],
        top: """
        aaaaabba
        abbaaaaa
        aaaaaaaa
        aaacbaaa
        baaaaaab
        aaaaaaaa
        aabbaaaa
        aaaaaacb
        """
      }
    }
  end

  # What is left of a fall: it thins out in the air, far above the ground.
  defblock Mist do
    template Wyram.Blocks.Fluid

    capability %Material{
      mode: :blended,
      opacity: 110,
      texture: %Texture{
        motion: 0.5,
        palette: %{a: {222, 236, 244}, b: {244, 250, 252}, c: {196, 220, 234}},
        side: """
        abbaaaca
        aabaaaab
        caaabbaa
        aaaabbba
        abaaabaa
        bbacaaaa
        abaaaaab
        aaaabcaa
        """
      }
    }
  end
end
