defmodule Wyram.Blocks.CrystalDark do
  @moduledoc "Blocks of the crystal dark, the first biome of the underworld."
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Capability.Material

  # Rock that no light has reached since it was made.
  defblock DarkRock do
    template Wyram.Blocks.Solid

    capability %Material{
                 icon: %Icon{
                   palette: %{
                     c: {42, 43, 60},
                     v: {76, 79, 100},
                     a: {62, 64, 83},
                     b: {52, 54, 71},
                     h: {80, 83, 105},
                     n: {28, 28, 41},
                     t: {90, 93, 116},
                     o: {17, 17, 27},
                     u: {112, 116, 142},
                     e: {33, 34, 48}
                   },
                   drawing: """
                   ......oooo......
                   ....ooutttoo....
                   ..ootttttvttoo..
                   outtvttnttttvuto
                   oaautttnnvttucco
                   ohaaauttttuccnco
                   oaannaaauccccnco
                   oabannaaccecceco
                   oaaaanhacccccceo
                   ohaabaaacecnccco
                   oabaaaaaccnncceo
                   oaaanhaaccncccco
                   .ooannaaccccooo.
                   ...ooabaecoo....
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   palette: %{
                     a: {62, 64, 83},
                     b: {52, 54, 71},
                     c: {76, 79, 100},
                     d: {37, 38, 53}
                   },
                   side: [
                     # Broken in long, slanting plates.
                     {6,
                      """
                      aaacaaab
                      aacaaabb
                      acaaabba
                      aaaabaaa
                      aabbaaac
                      abbaaaca
                      baaaacaa
                      aaaabaaa
                      """},
                     {6,
                      """
                      abaaaaca
                      baaaacaa
                      aaabaaaa
                      aabbaaab
                      caaaaabb
                      aaaacaaa
                      abacaaaa
                      bbaaaaba
                      """},
                     {2,
                      """
                      aaacaaab
                      caaddaab
                      aadacaba
                      adaacaaa
                      adaaaabc
                      ddcaabba
                      acaaaaad
                      aaabaadd
                      """},
                     {1,
                      """
                      ddbcaaab
                      dbcaaaaa
                      bcaaabba
                      caaaaaba
                      aaacaaaa
                      abcaaaac
                      aaaaabcb
                      baaaacbd
                      """}
                   ]
                 }
               },
               override: true
  end

  # Clear and hard, and it shines without any fire.
  defblock BlueCrystal do
    template Wyram.Blocks.Solid

    capability %Material{
                 mode: :emissive,
                 icon: %Icon{
                   palette: %{
                     a: {42, 104, 222},
                     b: {74, 150, 250},
                     c: {128, 196, 255},
                     d: {28, 74, 184},
                     e: {22, 54, 144},
                     o: {12, 24, 66},
                     w: {214, 240, 255}
                   },
                   drawing: """
                   ......oooo......
                   ....oowccboo....
                   ..oowccbbccboo..
                   owccbbccwwcbbcco
                   obwccwwccbbccddo
                   obbawccbbccddedo
                   obabbacwcddedddo
                   oabbacbdaddddeao
                   obbacbbdddddeado
                   obacbbadadeadddo
                   oacbbabdddaddedo
                   ocbbabbdaddddeeo
                   .oobabbdddedeoo.
                   ...oobbddeeoo...
                   .....oadeoo.....
                   .......oo.......
                   """
                 },
                 # It glows, so it is drawn darker than it looks.
                 texture: %Texture{
                   upright: true,
                   palette: %{
                     a: {26, 84, 204},
                     b: {50, 124, 236},
                     c: {138, 200, 255},
                     d: {17, 58, 160}
                   },
                   # Long facets that run on from block to block, with a bright edge.
                   side: [
                     {6,
                      """
                      dbbbcaaa
                      dbbbcaaa
                      dbbbcaaa
                      dbbbcaaa
                      dbbbcaaa
                      dbbbcaaa
                      dbbbcaaa
                      dbbbcaaa
                      """},
                     # The edge gives way to a flaw inside.
                     {3,
                      """
                      dbbbcaaa
                      dbbbcaaa
                      dbbcbaaa
                      dbbcbaad
                      dbbcbada
                      dbbbcaaa
                      dbbbcaaa
                      dbbbcaaa
                      """},
                     {2,
                      """
                      dbbbcaaa
                      dbabcaaa
                      dabbcaaa
                      dbbbcaca
                      dbbbccaa
                      dbbbcaaa
                      dbbbcaaa
                      dbbbcaaa
                      """}
                   ],
                   top: """
                   aaabbbbb
                   aaacbbbb
                   aacbbbbb
                   acbbbbbd
                   cbbbbbda
                   bbbbbdaa
                   bbbbdaaa
                   bbbbaaaa
                   """
                 }
               },
               override: true
  end

  # Small crystals that grow in the dark rock.
  defblock CrystalRock do
    template Wyram.Blocks.Solid

    capability %Material{
                 mode: :emissive,
                 icon: %Icon{
                   palette: %{
                     a: {62, 64, 83},
                     b: {52, 54, 71},
                     c: {42, 43, 60},
                     e: {33, 34, 48},
                     g: {42, 104, 222},
                     o: {17, 17, 27},
                     q: {92, 168, 255},
                     t: {90, 93, 116},
                     u: {112, 116, 142},
                     w: {206, 236, 255}
                   },
                   drawing: """
                   ......oooo......
                   ....ooutttoo....
                   ..ootttqwtttoo..
                   outttqgttttttuto
                   oaautttttqttucco
                   oaaaauttqwuccgco
                   oaqaaaauucccqwgo
                   oawqaaacccccgqco
                   oagqgaaccecccgco
                   oaagaaacccccccco
                   obaaaqaccgqcceco
                   oaaaqwgcccgccceo
                   .ooaagaccccceoo.
                   ...ooabcecoo....
                   .....ooacoo.....
                   .......oo.......
                   """
                 },
                 texture: %Texture{
                   # The rock glows too, so it is drawn darker than it looks.
                   palette: %{
                     a: {17, 19, 30},
                     b: {13, 14, 23},
                     c: {22, 25, 40},
                     g: {30, 78, 190},
                     q: {74, 150, 250},
                     w: {196, 230, 255}
                   },
                   side: [
                     {2,
                      """
                      aacaaaab
                      acaagaab
                      aaagqaba
                      aaaqwgaa
                      abaagqaa
                      bbaaagac
                      baacaaca
                      aaaabaaa
                      """},
                     {3,
                      """
                      abaaaaca
                      baagacaa
                      aagqaaaa
                      aabgaaab
                      caaaaabg
                      aaaacagq
                      abacaaag
                      bbaaaaba
                      """},
                     {4,
                      """
                      aacaaaab
                      aqgaaaab
                      agaaabba
                      aaaacaaa
                      abcaaaaa
                      aaaaagaa
                      bbaagwqa
                      baaaagaa
                      """},
                     {7,
                      """
                      aaaaacab
                      abaacaaa
                      bbaaaaga
                      aaaaaaaa
                      agaaabca
                      aaaabbaa
                      caaaaaaa
                      aacaabaa
                      """}
                   ]
                 }
               },
               override: true
  end
end
