defmodule Wyram.Characters do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :character
  alias Wyram.Ability.{Climb, Crawl, Fly, Jump, Roll, Slide, Sneak, Walk, WallSlide}
  alias Wyram.Character.Body
  alias Wyram.{Models, Poses, Units}

  # Abilities run in the order of the list, and the earlier one wins.
  defcharacter Player do
    %{
      model: Models.Player,
      body: %Body{
        radius: Units.pixels(3),
        postures: %{
          stand: {Units.blocks(1, 3), Units.blocks(1, 1)},
          crouch: {Units.pixels(10), Units.pixels(7)},
          prone: {Units.pixels(7), Units.pixels(4)}
        }
      },
      poses: %{
        skid: Poses.Skid,
        skid_back: Poses.SkidBack,
        skid_left: Poses.SkidLeft,
        skid_right: Poses.SkidRight
      },
      abilities: [
        %Fly{},
        %Roll{},
        %WallSlide{},
        %Climb{},
        %Jump{},
        %Crawl{},
        %Sneak{},
        %Walk{},
        %Slide{}
      ]
    }
  end

  defcharacter Companion do
    %{
      model: Models.Companion,
      body: %Body{
        radius: Units.pixels(3),
        postures: %{
          stand: {Units.blocks(1, 3), Units.blocks(1, 1)},
          crouch: {Units.pixels(10), Units.pixels(7)},
          prone: {Units.pixels(7), Units.pixels(4)}
        }
      },
      poses: %{
        skid: Poses.Skid,
        skid_back: Poses.SkidBack,
        skid_left: Poses.SkidLeft,
        skid_right: Poses.SkidRight
      },
      abilities: [
        %Roll{distance: 2.0},
        %Climb{height: 2},
        %Jump{},
        %Crawl{},
        %Sneak{},
        %Walk{walk_speed: 3.2, run_speed: 6.5},
        %Slide{}
      ]
    }
  end
end
