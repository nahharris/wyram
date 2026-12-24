defmodule Wyram.Character.Legacy do
  @moduledoc false
  # Says what a flat profile means as a body with abilities. This goes away together with profiles.
  alias Wyram.Ability.{Climb, Crawl, Fly, Jump, Roll, Slide, Sneak, Walk, WallSlide}
  alias Wyram.Character.Body

  def body(profile) do
    %Body{
      radius: profile.radius,
      gravity: profile.gravity,
      # A profile only ever limited falling.
      max_speed: 100.0,
      max_fall_speed: profile.terminal_speed,
      postures: %{
        stand: {profile.standing_height, profile.standing_eye},
        crouch: {profile.crouch_height, profile.crouch_eye},
        prone: {profile.prone_height, profile.prone_eye}
      }
    }
  end

  def abilities(profile) do
    optional = [
      {profile.fly_enabled, &fly/1},
      {profile.roll_enabled, &roll/1},
      {profile.wall_slide_enabled, &%WallSlide{speed: &1.wall_slide_speed}},
      {profile.climb_height > 0, &climb/1}
    ]

    for({true, ability} <- optional, do: ability.(profile)) ++
      [
        %Jump{speed: profile.jump_speed, delay: profile.jump_delay},
        %Crawl{speed: profile.crawl_speed},
        %Sneak{speed: profile.sneak_speed},
        walk(profile)
      ] ++ if(profile.slide_enabled, do: [slide(profile)], else: [])
  end

  defp fly(profile) do
    %Fly{
      speed: profile.fly_speed,
      acceleration: profile.fly_acceleration,
      landing_speed: profile.walk_speed,
      landing_duration: profile.landing_duration
    }
  end

  defp roll(profile) do
    %Roll{
      distance: profile.roll_distance,
      duration: profile.roll_duration,
      cooldown: profile.roll_cooldown
    }
  end

  defp climb(profile) do
    %Climb{
      height: profile.climb_height,
      speed: profile.climb_speed,
      landing_duration: profile.landing_duration
    }
  end

  defp walk(profile) do
    %Walk{
      walk_speed: profile.walk_speed,
      run_speed: profile.run_speed,
      ground_acceleration: profile.ground_acceleration,
      ground_deceleration: profile.ground_deceleration,
      air_acceleration: profile.air_acceleration,
      landing_duration: profile.landing_duration
    }
  end

  defp slide(profile) do
    %Slide{
      entry_speed: profile.slide_entry_speed,
      friction: profile.slide_friction,
      duration: profile.slide_duration
    }
  end
end
