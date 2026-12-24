defmodule Wyram.Ability.Walk do
  @moduledoc """
  Walking and running on the ground, and steering in the air.

  Speeds are in blocks per second and accelerations in blocks per second squared.

  ## On the ground

  Up to `walk_speed` a creature is precise: `ground_acceleration` and `ground_deceleration` start
  and stop it almost at once, also at the start of a run. Above that it carries weight:

  - Running gains speed with `run_acceleration` up to `run_speed`.
  - Letting go, pulling back or sneaking slows it down with `run_deceleration`.
  - Speed above `run_speed`, from a fall or a slide, is extra. While the creature keeps going the
    same way it loses that with `extra_deceleration`.
  - `turn_acceleration` turns it. The faster it is, the wider the curve. While its direction is more
    than `sharp_turn` degrees away from where it wants to go, it also brakes, a little at first and
    fully from 90 degrees on.

  All of this needs grip. On a slippery side of a block, like the top of ice, a creature keeps that
  part of these rates that `Wyram.Character.Touch.grip/1` says: at a slipperiness of 0.8 everything
  takes five times as long.

  ## In the air

  `air_acceleration` steers. It can cut an ordinary jump short, but it only turns a creature that is
  faster than `run_speed` and never slows it down.

  ## In a liquid

  The deeper a creature stands in a liquid and the thicker that is, the slower it walks. The liquid
  also takes speed away, so running hardly helps there.

  ## Pace and landing

  When an earlier ability sets the motion's `pace`, that replaces both speeds. On the ground it also
  limits the speed kept from before, as soon as that is down to `walk_speed`. With less than full
  grip it only brakes that speed. In the air it adds no speed and takes none away.
  `landing_duration` is how long the landing shows, in seconds.
  """
  use Wyram.Ability,
    settings: [
      walk_speed: {5.0, {:number, 0.01, 100.0}},
      run_speed: {9.0, {:number, 0.01, 100.0}},
      ground_acceleration: {40.0, {:number, 0.01, 100.0}},
      ground_deceleration: {55.0, {:number, 0.01, 100.0}},
      run_acceleration: {8.5, {:number, 0.01, 100.0}},
      run_deceleration: {25.0, {:number, 0.01, 100.0}},
      extra_deceleration: {8.0, {:number, 0.01, 100.0}},
      turn_acceleration: {40.0, {:number, 0.01, 100.0}},
      sharp_turn: {30.0, {:number, 0.0, 89.0}},
      air_acceleration: {12.0, {:number, 0.01, 100.0}},
      landing_duration: {0.08, {:number, 0.01, 0.25}}
    ]

  alias Wyram.Character.Touch
  import Kernel, except: [length: 1]

  # How much deep, thick liquid holds back walking. Water up to the chest takes about a quarter.
  @wading 0.5
  # Speeds closer than this count as the same.
  @same 1.0e-6

  @impl true
  def check(%{run_speed: run, walk_speed: walk}) when run < walk,
    do: {:error, "run_speed must be at least walk_speed (#{walk}), got #{run}"}

  def check(_), do: :ok

  @impl true
  def move(%{motion: motion, input: input, settings: settings} = turn) do
    own = if input.running, do: settings.run_speed, else: settings.walk_speed
    own = own * wading(turn.contact)
    {vx, y, vz} = motion.velocity
    {x, z} = steer({vx, vz}, length({vx, vz}), own, turn)
    mode = motion.mode || if(input.running, do: :run, else: :walk)
    Turn.move(turn, velocity: {x, y, z}, mode: mode)
  end

  @impl true
  def settle(%{contact: %{landed: true}} = turn),
    do: Turn.move(turn, cue: {:landing, turn.settings.landing_duration})

  def settle(turn), do: turn

  # The part of its speed that a creature reaches in a liquid.
  defp wading(%{immersion: %{thickness: thickness, part: part}}),
    do: 1 / (1 + @wading * thickness * part)

  defp wading(_contact), do: 1.0

  # `now` is the speed of the velocity, and `own` the speed of the gait.
  defp steer(_velocity, _now, _own, %{input: %{cancel_actions: true}}), do: {0.0, 0.0}

  defp steer(velocity, now, own, %{creature: %{grounded: true}} = turn) do
    %{settings: %{walk_speed: walk} = settings, motion: %{pace: pace}} = turn
    {wish, wanted} = wish(turn.input, pace || own)

    # Everything the ground does to the speed is a rate over this `dt`, so less grip slows it all.
    grip = Touch.grip(Contact.ground(turn.contact))
    dt = turn.dt * grip

    if now > walk + @same or (now >= walk - @same and wanted > walk),
      do: carry(velocity, now, wish, wanted, settings, dt),
      else:
        velocity |> pace(now, wish, min(wanted, walk), settings, dt) |> limit(grip == 1.0 && pace)
  end

  defp steer(velocity, now, _own, %{settings: %{run_speed: run} = settings} = turn)
       when now > run + @same do
    {wish, _} = wish(turn.input, run)
    veer(velocity, wish, facing(velocity, wish, now), settings.air_acceleration * turn.dt / now)
  end

  defp steer(velocity, now, own, %{settings: settings, motion: %{pace: pace}} = turn) do
    {wish, wanted} = wish(turn.input, if(pace, do: min(own, max(pace, now)), else: own))
    approach(velocity, scale(wish, wanted), settings.air_acceleration * turn.dt)
  end

  # Where the input points, as a direction, and how fast it wants to go there.
  defp wish(%{forward: forward, right: right, yaw: yaw}, speed) do
    pushed = length({forward, right})
    {sin, cos} = {:math.sin(yaw), :math.cos(yaw)}

    if pushed == 0,
      do: {{0.0, 0.0}, 0.0},
      else:
        {scale({sin * forward + cos * right, sin * right - cos * forward}, 1 / pushed),
         min(1.0, pushed) * speed}
  end

  # Up to walking speed: straight to what the creature wants.
  defp pace(velocity, now, wish, wanted, settings, dt) do
    slows = wanted < now - @same
    rate = if slows, do: settings.ground_deceleration, else: settings.ground_acceleration
    approach(velocity, scale(wish, wanted), rate * dt)
  end

  # Above walking speed: direction and speed change on their own.
  defp carry(velocity, now, wish, wanted, settings, dt) do
    {ahead, _} = facing = facing(velocity, wish, now)
    speed = speed(now, wanted, resistance(ahead, settings), settings, dt)
    velocity |> veer(wish, facing, settings.turn_acceleration * dt / now) |> scale(speed / now)
  end

  defp speed(now, wanted, resistance, %{run_speed: run, walk_speed: walk} = settings, dt) do
    cond do
      resistance > 0 -> max(0.0, now - braking(now, resistance, settings) * dt)
      now < wanted -> min(wanted, now + settings.run_acceleration * dt)
      now > run and wanted >= walk -> max(run, now - settings.extra_deceleration * dt)
      true -> max(wanted, now - settings.run_deceleration * dt)
    end
  end

  # Braking a little never keeps more extra speed than not braking at all.
  defp braking(now, resistance, settings) do
    braking = resistance * settings.run_deceleration
    if now > settings.run_speed, do: max(braking, settings.extra_deceleration), else: braking
  end

  # How much of its braking a creature uses: nothing up to a sharp turn, and all of it from a
  # quarter turn on or without a wish.
  defp resistance(ahead, settings) do
    free = :math.cos(settings.sharp_turn * :math.pi() / 180)
    min(1.0, max(0.0, (free - ahead) / free))
  end

  # The cosine and the sine of the angle from the velocity to the wish. Both are 0 without a wish.
  defp facing({x, z}, {to_x, to_z}, now),
    do: {(x * to_x + z * to_z) / now, (x * to_z - z * to_x) / now}

  # Turns the velocity toward the wish by at most `most`, in radians, and keeps the speed. A wish
  # that points straight back turns nothing.
  defp veer({x, z} = velocity, wish, {ahead, side}, most) do
    angle = :math.atan2(side, ahead)
    most = if ahead > 0, do: most, else: most * abs(side)

    if ahead > 0 and abs(angle) <= most do
      scale(wish, length(velocity))
    else
      angle = angle |> max(-most) |> min(most)
      {sin, cos} = {:math.sin(angle), :math.cos(angle)}
      {x * cos - z * sin, x * sin + z * cos}
    end
  end

  defp approach({x, z}, {to_x, to_z}, most) do
    change = {to_x - x, to_z - z}
    {dx, dz} = scale(change, min(1.0, most / max(1.0e-9, length(change))))
    {x + dx, z + dz}
  end

  defp limit(velocity, none) when none in [nil, false], do: velocity
  defp limit(velocity, pace), do: scale(velocity, min(1.0, pace / max(1.0e-9, length(velocity))))

  defp length({x, z}), do: :math.sqrt(x * x + z * z)
  defp scale({x, z}, by), do: {x * by, z * by}
end
