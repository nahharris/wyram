defmodule Wyram.Characters do
  @moduledoc false
  use Wyram.Plugin.Catalog, kind: :character

  alias Wyram.Ability.{
    Bounce,
    Crawl,
    Fly,
    Hang,
    Hook,
    Jump,
    Kick,
    Land,
    Punch,
    Roll,
    Scramble,
    Slide,
    Sneak,
    Swim,
    Walk,
    WallSlide
  }

  alias Wyram.Character.Body
  alias Wyram.{Models, Poses, Units}

  # Abilities run in the order of the list, and the earlier one wins.
  defcharacter Player do
    %{
      model: Models.Player,
      food: Wyram.Blocks.Hookberry,
      drink: Wyram.Blocks.Water,
      burn: Wyram.Blocks.Lava,
      poses: %{
        hang: Poses.Hang,
        hang_side: Poses.HangSide,
        pull_up: Poses.PullUp,
        go_over: Poses.GoOver,
        scramble: Poses.Scramble,
        skid: Poses.Skid,
        skid_back: Poses.SkidBack,
        skid_left: Poses.SkidLeft,
        skid_right: Poses.SkidRight,
        heavy_landing: Poses.HeavyLanding,
        rolling_landing: Poses.RollingLanding,
        rolling_landing_back: Poses.RollingLandingBack,
        rolling_landing_left: Poses.RollingLandingLeft,
        rolling_landing_right: Poses.RollingLandingRight,
        swim: Poses.Swim,
        tread: Poses.Tread,
        dive: Poses.Dive,
        hover: Poses.Hover,
        rise: Poses.Rise,
        sink: Poses.Sink,
        leap: Poses.Leap,
        plunge: Poses.Plunge,
        shoot: Poses.Shoot,
        swing: Poses.Swing,
        reel: Poses.Reel,
        punch: Poses.Punch,
        punch_left: Poses.PunchLeft,
        kick_charge: Poses.KickCharge,
        kick_charge_left: Poses.KickChargeLeft,
        kick: Poses.Kick,
        kick_left: Poses.KickLeft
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
        %Punch{},
        %Kick{},
        %Fly{run_multiplier: 2.5},
        %Bounce{},
        %Hook{},
        %Roll{},
        %WallSlide{},
        %Hang{},
        %Scramble{},
        %Swim{},
        %Jump{},
        %Land{safe_speed: 27.0, lethal_speed: 40.0, roll_relief: 8.0},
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
        go_over: Poses.GoOver,
        skid: Poses.Skid,
        skid_back: Poses.SkidBack,
        skid_left: Poses.SkidLeft,
        skid_right: Poses.SkidRight,
        heavy_landing: Poses.HeavyLanding,
        rolling_landing: Poses.RollingLanding,
        rolling_landing_back: Poses.RollingLandingBack,
        rolling_landing_left: Poses.RollingLandingLeft,
        rolling_landing_right: Poses.RollingLandingRight,
        swim: Poses.Swim,
        tread: Poses.Tread,
        dive: Poses.Dive,
        hover: Poses.Hover,
        rise: Poses.Rise,
        sink: Poses.Sink,
        leap: Poses.Leap,
        plunge: Poses.Plunge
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
        %Bounce{},
        %Roll{distance: 2.0},
        %Hang{reach: 2},
        %Swim{speed: 2.8, fast_speed: 4.4, leap_speed: 10.0},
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
