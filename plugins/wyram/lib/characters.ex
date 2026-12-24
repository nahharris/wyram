defmodule Wyram.Characters do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :character
  alias Wyram.Ability.{Crawl, Fly, Hang, Jump, Roll, Scramble, Slide, Sneak, Walk, WallSlide}
  alias Wyram.Character.Body
  alias Wyram.{Models, Poses, Units}

  # Abilities run in the order of the list, and the earlier one wins.
  defcharacter Player do
    %{
      model: Models.Player,
      poses: %{
        hang: Poses.Hang,
        hang_side: Poses.HangSide,
        pull_up: Poses.PullUp,
        go_over: Poses.GoOver,
        scramble: Poses.Scramble
      },
      body: %Body{
        radius: Units.pixels(3),
        postures: %{
          stand: {Units.blocks(1, 3), Units.blocks(1, 1)},
          crouch: {Units.pixels(10), Units.pixels(7)},
          prone: {Units.pixels(7), Units.pixels(4)}
        }
      },
      abilities: [
        %Fly{},
        %Roll{},
        %WallSlide{},
        %Hang{},
        %Scramble{},
        %Jump{},
        %Crawl{},
        %Sneak{},
        %Walk{run_speed: 10.0, run_acceleration: 10.5},
        %Slide{}
      ]
    }
  end

  defcharacter Companion do
    %{
      model: Models.Companion,
      poses: %{
        hang: Poses.Hang,
        hang_side: Poses.HangSide,
        pull_up: Poses.PullUp,
        go_over: Poses.GoOver
      },
      body: %Body{
        radius: Units.pixels(3),
        postures: %{
          stand: {Units.blocks(1, 3), Units.blocks(1, 1)},
          crouch: {Units.pixels(10), Units.pixels(7)},
          prone: {Units.pixels(7), Units.pixels(4)}
        }
      },
      abilities: [
        %Roll{distance: 2.0},
        %Hang{reach: 2},
        %Jump{},
        %Crawl{},
        %Sneak{},
        %Walk{walk_speed: 3.2, run_speed: 6.5},
        %Slide{}
      ]
    }
  end
end
