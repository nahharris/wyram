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

  ## Through mud and thickets

  Ground with a `slowing` and blocks with one that the creature passes through take that part of its
  speed, also of the `pace` below. See `Wyram.Capability.Surface`. Both together take more than each
  alone. Extra speed fades as usual, and an action like a slide keeps its own speed.

  ## Pace and landing

  When an earlier ability sets the motion's `pace`, that replaces both speeds. On the ground it also
  limits the speed kept from before, as soon as that is down to `walk_speed`. With less than full
  grip it only brakes that speed. In the air it adds no speed and takes none away.
  `landing_duration` is how long the landing shows, in seconds.

  ## Skidding

  A creature that brakes hard at a run shows a pose for the way it slides, as it sees it itself:
  `:skid` forward, `:skid_back`, `:skid_left` or `:skid_right`. It has to be faster than halfway
  from walking to running, and to brake for a moment, so a short tap shows nothing. This changes
  nothing about how it moves.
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
    ],
    # `skid` is the side a skid goes to. `time` is how long it lasts, or before that, how long the
    # creature has been braking hard.
    state: %{skid: nil, time: 0.0}

  import Kernel, except: [length: 1]
  alias Wyram.Ability.{Side, Vector}
  alias Wyram.Character.Touch

  # How much deep, thick liquid holds back walking. Water up to the chest takes about a quarter.
  @wading 0.5
  # Speeds closer than this count as the same.
  @same 1.0e-6

  # How much of its braking a creature uses in a skid, from 0 to 1.
  @hard 0.5
  # How long it brakes like that before the skid shows, in seconds.
  @skid_after 0.06
  # How long a skid shows at least: when the creature goes on, and when it comes to a stop.
  @skid_moving 0.16
  @skid_stopping 0.34
  # The speed at which a skid is over.
  @skid_end 1.0
  @skids %{forward: :skid, back: :skid_back, left: :skid_left, right: :skid_right}

  @impl true
  def check(%{run_speed: run, walk_speed: walk}) when run < walk,
    do: {:error, "run_speed must be at least walk_speed (#{walk}), got #{run}"}

  def check(_), do: :ok

  @impl true
  def move(%{motion: motion, input: input, settings: settings} = turn) do
    own = if input.running, do: settings.run_speed, else: settings.walk_speed
    own = own * wading(turn.contact) * passing(turn.contact)
    {vx, y, vz} = motion.velocity
    pace = motion.pace && motion.pace * passing(turn.contact)
    {x, z} = steer({vx, vz}, length({vx, vz}), own, pace, turn)
    mode = motion.mode || if(input.running, do: :run, else: :walk)
    Turn.move(turn, velocity: {x, y, z}, mode: mode)
  end

  @impl true
  def settle(%{contact: %{landed: true}} = turn),
    do: turn |> stand() |> Turn.move(cue: {:landing, turn.settings.landing_duration})

  def settle(%{action: nil, creature: %{grounded: true, posture: :stand}} = turn),
    do: if(turn.input.cancel_actions, do: stand(turn), else: skid(turn))

  def settle(turn), do: stand(turn)

  defp stand(turn), do: %{turn | state: %{skid: nil, time: 0.0}}

  defp skid(%{state: %{time: time} = state} = turn) do
    {x, _, z} = turn.motion.velocity
    {wish, wanted} = wish(turn.input, 1.0)
    later = %{turn | state: %{state | time: time + turn.dt}}

    if brakes?(turn, {x, z}, wish),
      do: brake(later, {x, z}),
      else: ease(later, if(wanted == 0, do: @skid_stopping, else: @skid_moving))
  end

  defp brakes?(%{state: state, settings: settings}, velocity, wish) do
    speed = length(velocity)

    speed > least(state.skid, state.time, settings) and
      resistance(elem(facing(velocity, wish, speed), 0), settings) >= @hard
  end

  defp brake(%{state: %{skid: nil, time: time}} = turn, _velocity)
       when time <= @skid_after + @same,
       do: turn

  defp brake(%{state: %{skid: skid, time: time}} = turn, velocity) do
    side = Side.of(velocity, turn.input.yaw, skid)
    show(%{turn | state: %{skid: side, time: if(skid, do: time, else: 0.0)}})
  end

  # A skid that began shows for a moment, so that it never flickers.
  defp ease(%{state: %{skid: skid, time: time}} = turn, lasts)
       when skid != nil and time < lasts - @same,
       do: show(turn)

  defp ease(turn, _lasts), do: stand(turn)

  # How fast a creature has to be to brake into a skid, to go on braking, and to go on skidding.
  defp least(nil, time, settings) when time > 0, do: settings.walk_speed
  defp least(nil, _time, settings), do: (settings.walk_speed + settings.run_speed) / 2
  defp least(_skid, _time, _settings), do: @skid_end

  defp show(turn), do: Turn.pose(turn, @skids[turn.state.skid])

  # The part of its speed that a creature reaches in a liquid.
  defp wading(%{immersion: %{thickness: thickness, part: part}}),
    do: 1 / (1 + @wading * thickness * part)

  defp wading(_contact), do: 1.0

  # The part of its speed that a creature keeps on this ground and in what it passes through.
  defp passing(nil), do: 1.0
  defp passing(contact), do: (1.0 - Contact.ground(contact).slowing) * (1.0 - contact.slowing)

  # `now` is the speed of the velocity, `own` the speed of the gait, and `pace` what replaces that.
  defp steer(_velocity, _now, _own, _pace, %{input: %{cancel_actions: true}}), do: {0.0, 0.0}

  defp steer(velocity, now, own, pace, %{creature: %{grounded: true}} = turn) do
    %{settings: %{walk_speed: walk} = settings} = turn
    {wish, wanted} = wish(turn.input, pace || own)

    # Everything the ground does to the speed is a rate over this `dt`, so less grip slows it all.
    grip = Touch.grip(Contact.ground(turn.contact))
    dt = turn.dt * grip

    if now > walk + @same or (now >= walk - @same and wanted > walk),
      do: carry(velocity, now, wish, wanted, settings, dt),
      else:
        velocity |> pace(now, wish, min(wanted, walk), settings, dt) |> limit(grip == 1.0 && pace)
  end

  defp steer(velocity, now, _own, _pace, %{settings: %{run_speed: run} = settings} = turn)
       when now > run + @same do
    {wish, _} = wish(turn.input, run)
    veer(velocity, wish, facing(velocity, wish, now), settings.air_acceleration * turn.dt / now)
  end

  defp steer(velocity, now, own, pace, %{settings: settings} = turn) do
    {wish, wanted} = wish(turn.input, if(pace, do: min(own, max(pace, now)), else: own))
    approach(velocity, scale(wish, wanted), settings.air_acceleration * turn.dt)
  end

  # Where the input points, as a direction, and how fast it wants to go there.
  defp wish(%{forward: forward, right: right, yaw: yaw}, speed) do
    pushed = length({forward, right})

    if pushed == 0,
      do: {{0.0, 0.0}, 0.0},
      else: {yaw |> Vector.level(forward, right) |> scale(1 / pushed), min(1.0, pushed) * speed}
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
