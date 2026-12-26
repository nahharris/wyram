defmodule Wyram.Ability.Fly do
  @moduledoc """
  Flying in all directions. A new `flight_request` in the input starts it, and the next one or coming
  down on the ground ends it.

  Jumping rises and sneaking descends. `speed` is in blocks per second and `acceleration` in blocks
  per second squared. Holding Run scales both by `run_multiplier` (default 1). The extra braking
  lasts until the creature is back at cruising speed.
  A landing keeps at most `landing_speed`, and `landing_duration` is how long it
  shows, in seconds. List it first, because flying replaces every other way to move.
  """
  use Wyram.Ability,
    before: [
      Wyram.Ability.Bounce,
      Wyram.Ability.Hook,
      Wyram.Ability.Roll,
      Wyram.Ability.WallSlide,
      Wyram.Ability.Hang,
      Wyram.Ability.Scramble,
      Wyram.Ability.Swim,
      Wyram.Ability.Jump,
      Wyram.Ability.Land,
      Wyram.Ability.Crawl,
      Wyram.Ability.Sneak,
      Wyram.Ability.Walk,
      Wyram.Ability.Slide
    ],
    settings: [
      speed: {12.0, {:number, 0.01, 100.0}},
      run_multiplier: {1.0, {:number, 1.0, 10.0}},
      acceleration: {40.0, {:number, 0.01, 100.0}},
      landing_speed: {5.0, {:number, 0.01, 100.0}},
      landing_duration: {0.08, {:number, 0.01, 0.25}}
    ],
    # `flying` outlives the action, which ends when the player lets go of the controls or terrain
    # is missing. A creature in the air should not drop then.
    state: %{request: 0, flying: false, lift: nil}

  alias Wyram.Ability.Vector

  @lift 2.0
  @floor 0.001

  @doc "End flight and consume outstanding toggles, even between two simulation steps."
  def revoke(creature, request) do
    abilities =
      Enum.map(creature.abilities, fn
        %{ability: __MODULE__} = entry ->
          %{entry | state: %{request: request, flying: false, lift: nil}}

        entry ->
          entry
      end)

    action = unless match?(%{owner: __MODULE__}, creature.action), do: creature.action
    mode = if creature.mode == :fly, do: :walk, else: creature.mode
    %{creature | abilities: abilities, action: action, mode: mode}
  end

  @impl true
  def update(%{creature: %{play_mode: :survival}} = turn) do
    %{turn | state: %{request: turn.input.flight_request, flying: false, lift: nil}}
  end

  def update(%{state: state, input: input, creature: creature} = turn) do
    # Two requests in one step cancel each other out, as they would one after the other.
    fresh = rem(max(0, input.flight_request - state.request), 2) == 1
    state = %{state | request: max(state.request, input.flight_request), lift: nil}

    cond do
      state.flying and fresh ->
        Turn.stop(%{turn | state: %{state | flying: false}})

      state.flying ->
        fly(%{turn | state: state})

      fresh and not input.cancel_actions and not creature.unavailable ->
        lift = if creature.grounded, do: min(@lift, turn.settings.speed), else: 0.0
        fly(%{turn | state: %{state | flying: true, lift: lift}})

      true ->
        %{turn | state: state}
    end
  end

  defp fly(turn), do: if(Turn.acting?(turn), do: turn, else: Turn.start(turn, :fly))

  @impl true
  def move(%{state: %{flying: true}} = turn) do
    # A liquid doesn't slow it.
    {x, y, z} = turn.creature.velocity
    velocity = steer(turn, {x, turn.state.lift || y, z})
    Turn.move(turn, velocity: velocity, gravity: 0.0, mode: :fly, cue: {:air, 0.0})
  end

  def move(turn), do: turn

  defp steer(%{input: %{cancel_actions: true}}, _velocity), do: {0.0, 0.0, 0.0}

  defp steer(%{input: input, settings: settings} = turn, velocity) do
    direction = direction(input)
    strength = Vector.size(direction)
    # With no direction, faster braking would cancel the initial lift in one step.
    boosting = input.running and strength > 0.0
    speed = if boosting, do: settings.speed * settings.run_multiplier, else: settings.speed

    # Keep the same time to reach full speed and brake promptly when Run is released.
    acceleration =
      if boosting or Vector.size(velocity) > settings.speed,
        do: settings.acceleration * settings.run_multiplier,
        else: settings.acceleration

    target = Vector.scale(direction, speed / max(1.0, strength))
    change = Vector.sub(target, velocity)
    amount = min(1.0, acceleration * turn.dt / max(1.0e-9, Vector.size(change)))
    Vector.add(velocity, Vector.scale(change, amount))
  end

  defp direction(%{yaw: yaw, forward: forward, right: right} = input) do
    up = if(input.jump_held, do: 1.0, else: 0.0) - if(input.sneaking, do: 1.0, else: 0.0)

    {x, z} = Vector.level(yaw, forward, right)
    {x, up, z}
  end

  # A creature that hovers right above the ground lands too, or one that has no room to rise.
  @impl true
  def arrival_queries(%{creature: %{velocity: {_, y, _}}, arrival: arrival} = turn) do
    if Turn.acting?(turn) and (y <= 0 or elem(arrival.blocked, 1)) and not arrival.grounded,
      do: %{floor: Query.sweep(turn, {0.0, -@floor, 0.0}, from: arrival.position)},
      else: %{}
  end

  @impl true
  def arrive(%{answers: %{floor: %{grounded: true}}, creature: creature, dt: dt} = turn) do
    {x, _, z} = creature.position
    {vx, _, vz} = creature.velocity
    {_, y, _} = turn.arrival.position
    Turn.redirect(turn, {x + vx * dt, y - @floor, z + vz * dt})
  end

  def arrive(turn), do: turn

  @impl true
  def settle(%{contact: %{grounded: true}, state: %{flying: true}} = turn) do
    {x, _, z} = turn.motion.velocity
    kept = min(1.0, turn.settings.landing_speed / max(1.0e-9, Vector.size({x, 0.0, z})))

    %{turn | state: %{turn.state | flying: false}}
    |> Turn.move(
      velocity: {x * kept, 0.0, z * kept},
      cue: {:landing, turn.settings.landing_duration},
      mode: :walk
    )
    |> Turn.stop()
  end

  def settle(turn), do: turn
end
