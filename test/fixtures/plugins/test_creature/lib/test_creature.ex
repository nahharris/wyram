defmodule TestCreature do
  @moduledoc "Test-only game whose creatures move with abilities that the engine doesn't know."
  use Wyram.Plugin
  catalog TestCreature.BlockCatalog
  catalog TestCreature.Models
  catalog TestCreature.Poses
  catalog TestCreature.Characters
  game TestCreature.Game
end

defmodule TestCreature.BlockCatalog do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :block
  alias Wyram.Capability.Material

  defblock Rock do
    capability %Material{color: {120, 116, 110}}
  end
end

defmodule TestCreature.Models do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :model

  defmodel Lizard do
    %{
      base_height: 0.6,
      bones: [
        %{name: "root", parent: nil, role: "root", pivot: [0.0, 0.0, 0.0], boxes: []},
        %{
          name: "rump",
          parent: "root",
          role: "hips",
          pivot: [0.0, 0.3, 0.16],
          boxes: [%{center: [0.0, 0.06, 0.0], size: [0.24, 0.16, 0.32], color: [82, 148, 64]}]
        },
        %{
          name: "tail",
          parent: "rump",
          role: "",
          pivot: [0.0, 0.06, 0.14],
          boxes: [%{center: [0.0, 0.0, 0.16], size: [0.1, 0.09, 0.36], color: [74, 134, 58]}]
        },
        %{
          name: "chest",
          parent: "rump",
          role: "torso",
          pivot: [0.0, 0.0, -0.14],
          boxes: [%{center: [0.0, 0.07, -0.14], size: [0.27, 0.18, 0.3], color: [90, 160, 70]}]
        },
        %{
          name: "head",
          parent: "chest",
          role: "head",
          pivot: [0.0, 0.1, -0.28],
          boxes: [
            %{center: [0.0, 0.02, -0.1], size: [0.22, 0.15, 0.24], color: [102, 176, 80]},
            %{center: [-0.09, 0.09, -0.1], size: [0.07, 0.07, 0.07], color: [232, 214, 96]},
            %{center: [0.09, 0.09, -0.1], size: [0.07, 0.07, 0.07], color: [232, 214, 96]}
          ]
        },
        %{
          name: "front_left",
          parent: "chest",
          role: "left_arm",
          pivot: [-0.12, 0.02, -0.18],
          boxes: [%{center: [0.0, -0.15, 0.0], size: [0.08, 0.34, 0.09], color: [70, 126, 56]}]
        },
        %{
          name: "front_right",
          parent: "chest",
          role: "right_arm",
          pivot: [0.12, 0.02, -0.18],
          boxes: [%{center: [0.0, -0.15, 0.0], size: [0.08, 0.34, 0.09], color: [70, 126, 56]}]
        },
        %{
          name: "back_left",
          parent: "rump",
          role: "left_leg",
          pivot: [-0.11, 0.02, 0.08],
          boxes: [%{center: [0.0, -0.15, 0.0], size: [0.09, 0.34, 0.1], color: [70, 126, 56]}]
        },
        %{
          name: "back_right",
          parent: "rump",
          role: "right_leg",
          pivot: [0.11, 0.02, 0.08],
          boxes: [%{center: [0.0, -0.15, 0.0], size: [0.09, 0.34, 0.1], color: [70, 126, 56]}]
        }
      ]
    }
  end
end

defmodule TestCreature.Poses do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose

  # Upside down below a ceiling. The legs that hold on move back as evenly as the body moves
  # forward, and the other two reach ahead meanwhile.
  defpose Cling do
    %{
      loop: :blocks_forward,
      length: 0.46,
      touching: :ceiling,
      look: :none,
      frames: [
        {0.0, %{root: {0, 180}, left_arm: {30, 30}, right_leg: {30, 30}, head: {15, 0, -8}}},
        {0.1,
         %{left_arm: {20, 30}, right_leg: {20, 30}, right_arm: {-30, 30}, left_leg: {-30, 30}}},
        {0.3, %{right_arm: {0, 60}, left_leg: {0, 60}}},
        {0.5,
         %{
           left_arm: {-20, 30},
           right_leg: {-20, 30},
           right_arm: {30, 30},
           left_leg: {30, 30},
           head: {15, 0, 8}
         }},
        {0.6,
         %{left_arm: {-30, 30}, right_leg: {-30, 30}, right_arm: {20, 30}, left_leg: {20, 30}}},
        {0.8, %{left_arm: {0, 60}, right_leg: {0, 60}}}
      ]
    }
  end
end

defmodule TestCreature.Characters do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :character

  defcharacter Gecko do
    %{
      model: TestCreature.Models.Lizard,
      body: %Wyram.Character.Body{radius: 0.3, postures: %{stand: {0.6, 0.45}}},
      poses: %{cling: TestCreature.Poses.Cling},
      abilities: [
        %TestCreature.Cling{},
        %Wyram.Ability.Jump{speed: 11.0},
        %Wyram.Ability.Walk{}
      ]
    }
  end

  defcharacter Squirrel do
    %{
      model: TestCreature.Models.Lizard,
      body: %Wyram.Character.Body{radius: 0.3, postures: %{stand: {0.6, 0.45}}},
      abilities: [
        %TestCreature.Cling{speed: 4.0, at_edge: :let_go},
        %Wyram.Ability.Jump{speed: 11.0},
        %Wyram.Ability.Walk{}
      ]
    }
  end

  defcharacter Glitch do
    %{
      model: TestCreature.Models.Lizard,
      body: %Wyram.Character.Body{radius: 0.3, postures: %{stand: {0.6, 0.45}}},
      abilities: [%TestCreature.Glitch{}, %Wyram.Ability.Walk{}]
    }
  end

  defcharacter Muddle do
    %{
      model: TestCreature.Models.Lizard,
      body: %Wyram.Character.Body{radius: 0.3, postures: %{stand: {0.6, 0.45}}},
      abilities: [%TestCreature.Glitch{bug: :nonsense}, %Wyram.Ability.Walk{}]
    }
  end
end

defmodule TestCreature.Game do
  @moduledoc false
  use Wyram.Game
  alias TestCreature.{Blocks, Characters}

  palette surface: Blocks.Rock, soil: Blocks.Rock, rock: Blocks.Rock
  player Characters.Gecko
  spawn Characters.Squirrel, id: "squirrel", position: {3.5, 71.38, 0.5}
  spawn Characters.Glitch, id: "glitch", position: {5.5, 71.38, 0.5}
  spawn Characters.Muddle, id: "muddle", position: {7.5, 71.38, 0.5}
end
