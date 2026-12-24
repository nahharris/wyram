defmodule Wyram.Characters do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :character
  alias Wyram.Ability.{Climb, Crawl, Fly, Jump, Land, Roll, Slide, Sneak, Walk, WallSlide}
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
        skid_right: Poses.SkidRight,
        heavy_landing: Poses.HeavyLanding,
        rolling_landing: Poses.RollingLanding,
        rolling_landing_back: Poses.RollingLandingBack,
        rolling_landing_left: Poses.RollingLandingLeft,
        rolling_landing_right: Poses.RollingLandingRight
      },
      abilities: [
        %Fly{},
        %Roll{},
        %WallSlide{},
        %Climb{},
        %Jump{},
        %Land{},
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
        skid_right: Poses.SkidRight,
        heavy_landing: Poses.HeavyLanding,
        rolling_landing: Poses.RollingLanding,
        rolling_landing_back: Poses.RollingLandingBack,
        rolling_landing_left: Poses.RollingLandingLeft,
        rolling_landing_right: Poses.RollingLandingRight
      },
      abilities: [
        %Roll{distance: 2.0},
        %Climb{height: 2},
        %Jump{},
        %Land{},
        %Crawl{},
        %Sneak{},
        %Walk{walk_speed: 3.2, run_speed: 6.5},
        %Slide{}
      ]
    }
  end
end
