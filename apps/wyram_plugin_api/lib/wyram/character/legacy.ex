defmodule Wyram.Character.Legacy do
  @moduledoc false
  # Runs a flat profile as a body with abilities, for the moves that are abilities already. The other
  # moves still read and write these fields of the state. This goes away together with the profile.
  alias Wyram.Ability.{Jump, Walk}
  alias Wyram.Character.{Body, Input, Runner}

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

  def move(state, input) do
    {ready, _posture} = state |> load() |> Runner.update(input, [])
    {moved, sweep} = Runner.move(ready, input, pace(state))
    [%{state: jump}, _walk] = moved.abilities

    {%{
       moved
       | action: state.action,
         jump_held: jump.held,
         jump_pending: jump.wait,
         jump_origin: if(jump.launch, do: state.position, else: state.jump_origin)
     }, sweep}
  end

  def settle(state, result) do
    loaded = load(state)
    contact = Runner.contact(loaded, result)
    next = %{Runner.settle(loaded, Input.idle(), contact) | action: state.action}
    if next.contact.landed, do: %{next | jump_origin: nil, jump_pending: nil}, else: next
  end

  defp load(%{profile: profile} = state) do
    jump = %Jump{speed: profile.jump_speed, delay: profile.jump_delay}

    walk = %Walk{
      walk_speed: profile.walk_speed,
      run_speed: profile.run_speed,
      ground_acceleration: profile.ground_acceleration,
      ground_deceleration: profile.ground_deceleration,
      air_acceleration: profile.air_acceleration,
      landing_duration: profile.landing_duration
    }

    [jump, walk] = Runner.entries([jump, walk])
    jump = %{jump | state: %{held: state.jump_held, wait: state.jump_pending, launch: false}}
    %{state | body: body(profile), abilities: [jump, walk], action: nil}
  end

  defp pace(%{posture: :crouch, profile: p}), do: %{pace: p.sneak_speed, mode: :sneak}
  defp pace(%{posture: :prone, profile: p}), do: %{pace: p.crawl_speed, mode: :crawl}
  defp pace(_), do: %{}
end
