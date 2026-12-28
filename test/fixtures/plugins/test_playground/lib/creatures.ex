defmodule TestPlayground.Builder do
  @moduledoc false
  # A straw figure on a post. Left out are arms that move and a face, so it is no dwarf.
  alias Wyram.Character.Model

  @wood [118, 84, 52]
  @straw [206, 172, 92]
  @rope [142, 104, 60]
  @iron [128, 134, 142]

  def light(id), do: figure(id, 0.3, @straw, [])
  def heavy(id), do: figure(id, 0.62, [148, 92, 66], [])

  def plated(id) do
    figure(id, 0.42, @straw, [
      box([0.0, 0.3, -0.2], [0.5, 0.52, 0.06], @iron),
      box([0.0, 0.3, 0.2], [0.5, 0.52, 0.06], @iron)
    ])
  end

  defp figure(id, wide, color, plates) do
    model = %Model{
      id: id,
      base_height: 1.5,
      bones: [
        bone("root", nil, "root", [0.0, 0.0, 0.0], [
          box([0.0, 0.03, 0.0], [0.5, 0.06, 0.5], @wood)
        ]),
        bone("post", "root", "hips", [0.0, 0.0, 0.0], [
          box([0.0, 0.28, 0.0], [0.12, 0.56, 0.12], @wood)
        ]),
        bone("body", "post", "torso", [0.0, 0.5, 0.0], [
          box([0.0, 0.29, 0.0], [wide, 0.58, 0.34], color),
          box([0.0, 0.12, 0.0], [wide + 0.02, 0.06, 0.36], @rope),
          box([0.0, 0.44, 0.0], [wide + 0.4, 0.1, 0.1], @wood) | plates
        ]),
        bone("head", "body", "head", [0.0, 0.58, 0.0], [
          box([0.0, 0.2, 0.0], [0.36, 0.38, 0.36], color),
          box([0.0, 0.05, 0.0], [0.38, 0.06, 0.38], @rope)
        ])
      ]
    }

    :ok = Model.validate(model)
    model
  end

  defp bone(name, parent, role, pivot, boxes),
    do: %{name: name, parent: parent, role: role, pivot: pivot, boxes: boxes}

  defp box(center, size, color), do: %{center: center, size: size, color: color}
end

defmodule TestPlayground.Models do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :model

  defmodel LightDummy, build: {TestPlayground.Builder, :light}
  defmodel HeavyDummy, build: {TestPlayground.Builder, :heavy}
  defmodel PlatedDummy, build: {TestPlayground.Builder, :plated}
end

defmodule TestPlayground.Poses do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :pose

  # It rocks on its post.
  defpose Struck do
    %{
      length: 0.3,
      blend: 0.05,
      look: :none,
      frames: [
        {0.0, %{hips: -12, head: 8}},
        {0.35, %{hips: 7, head: -5}},
        {0.7, %{hips: -3, head: 2}},
        {1.0, %{hips: 0, head: 0}}
      ]
    }
  end
end

defmodule TestPlayground.Characters do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :character
  alias TestPlayground.{Archer, Dummy, Models, Plates, Poses, Sparrer}
  alias Wyram.Character.Body
  alias Wyram.Units

  defcharacter LightDummy do
    %{
      model: Models.LightDummy,
      poses: %{struck: Poses.Struck},
      body: %Body{radius: 0.25, weight: 0.5, postures: %{stand: {1.5, 1.25}}},
      dies: false,
      abilities: [%Dummy{}]
    }
  end

  defcharacter HeavyDummy do
    %{
      model: Models.HeavyDummy,
      poses: %{struck: Poses.Struck},
      body: %Body{radius: 0.36, weight: 4.0, postures: %{stand: {1.5, 1.25}}},
      dies: false,
      abilities: [%Dummy{}]
    }
  end

  defcharacter PlatedDummy do
    %{
      model: Models.PlatedDummy,
      poses: %{struck: Poses.Struck},
      body: %Body{radius: 0.3, weight: 2.0, postures: %{stand: {1.5, 1.25}}},
      dies: false,
      abilities: [%Plates{}, %Dummy{}]
    }
  end

  # A dwarf with the bow of the game. It looks and draws like a player.
  defcharacter ArcherDummy do
    %{
      model: Wyram.Models.Companion,
      weapon: Wyram.Weapons.Bow,
      body: %Body{
        radius: Units.pixels(3),
        weight: 2.0,
        postures: %{stand: {Units.blocks(1, 3), Units.blocks(1, 1)}}
      },
      dies: false,
      abilities: [%Archer{}, %Dummy{}]
    }
  end

  # Keeps a round shield up while somebody is near.
  defcharacter BlockerDummy do
    %{
      model: Wyram.Models.Companion,
      weapon: Wyram.Weapons.ShortSword,
      gadget: Wyram.Gadgets.RoundShield,
      body: %Body{
        radius: Units.pixels(3),
        weight: 2.0,
        postures: %{stand: {Units.blocks(1, 3), Units.blocks(1, 1)}}
      },
      dies: false,
      abilities: [%Sparrer{blocks: true}, %Dummy{}]
    }
  end

  # Strikes with a sword whoever comes near.
  defcharacter StrikerDummy do
    %{
      model: Wyram.Models.Companion,
      weapon: Wyram.Weapons.ShortSword,
      body: %Body{
        radius: Units.pixels(3),
        weight: 2.0,
        postures: %{stand: {Units.blocks(1, 3), Units.blocks(1, 1)}}
      },
      dies: false,
      abilities: [%Sparrer{strikes: true}, %Dummy{}]
    }
  end
end
