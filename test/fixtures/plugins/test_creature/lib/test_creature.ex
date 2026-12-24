defmodule TestCreature do
  @moduledoc "Test-only game whose creatures move with abilities that the engine doesn't know."
  use Wyram.Plugin
  catalog TestCreature.BlockCatalog
  catalog TestCreature.Models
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
        %{
          name: "root",
          parent: nil,
          role: "root",
          pivot: [0.0, 0.0, 0.0],
          boxes: [%{center: [0.0, 0.3, 0.0], size: [0.4, 0.6, 0.5], color: [90, 160, 70]}]
        }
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
      abilities: [
        %TestCreature.Cling{},
        %Wyram.Ability.Jump{height: 1.7},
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
        %Wyram.Ability.Jump{height: 1.7},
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
