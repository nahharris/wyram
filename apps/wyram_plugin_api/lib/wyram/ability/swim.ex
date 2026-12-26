defmodule Wyram.Ability.Swim do
  @moduledoc """
  Swimming along the surface of a liquid, and diving under it.

  ## At the surface

  The controls work as in walking. The creature lies as deep in the liquid as `waterline` says, a
  part of its standing height, and bobs by `bob` blocks up and down when it rests. A creature whose eyes
  should stay dry needs a `waterline` below them. Holding jump lifts it a little higher, onto ground
  that is not far below the surface.

  Sneaking takes it under. So does moving while the look points down by more than `dive_angle` degrees.

  ## Under the surface

  The creature swims where it looks. Jumping goes up and sneaking goes down. It lies flat, in the posture
  `:prone` if its body has that, so a small creature fits through a gap of one block. While it swims it
  keeps its course. Without input its body does what its `buoyancy` says: it floats up, hovers or sinks. A creature that sinks or hovers
  also does so at the surface, unless it swims.

  ## Speed

  `speed` is the speed in water and `fast_speed` the one while the input asks for running, in blocks per
  second. A liquid that is twice as thick halves both. The speed changes as gradually as the
  liquid slows the creature down, and speed from before, like that of a fall, fades the same way.

  ## Falling in

  A liquid stops a fall only where it is deep enough. There is one rule: the speed that is left at the
  floor counts, as on land. So a creature that still comes down fast there has the landing that
  `Wyram.Ability.Land` gives it.

  ## Leaping out

  A creature that swims up fast enough leaps out of the liquid with the speed it has. `leap_speed` takes
  the place of `fast_speed` the more steeply it swims up, so running brings it higher. In a thick liquid
  it is too slow to leap. In the air it moves as after a jump: it can grab an edge, land or dive in
  again.

  ## Shallow liquid

  Swimming starts where the creature couldn't stand with its head well above the surface: a little deeper than
  `waterline`. It ends where the ground is close enough to stand again, a little less deep than that.

  ## In the list

  List it after abilities that should take over in a liquid, such as `Wyram.Ability.Hang`, and before
  `Wyram.Ability.Jump`.

  ## Poses

  At the surface it asks for `:swim` while the creature swims ahead and for `:tread` otherwise. Under
  it these are `:dive` along the look, `:rise` and `:sink` straight up and down, and `:hover`.

  In the air it asks for `:leap` after a leap, until the creature falls fast. The part goes with the
  direction of the flight: 0 straight up, 0.5 at the top and 1 on the way down. `:plunge` is for a
  creature that moves ahead and looks down by more than `dive_angle` while a liquid that is deep enough to
  dive is below it.
  """
  use Wyram.Ability,
    after: [Wyram.Ability.Hang],
    before: [Wyram.Ability.Jump],
    settings: [
      speed: {3.5, {:number, 0.01, 100.0}},
      fast_speed: {5.5, {:number, 0.01, 100.0}},
      leap_speed: {12.0, {:number, 0.01, 100.0}},
      waterline: {0.7, {:number, 0.1, 1.0}},
      dive_angle: {35.0, {:number, 0.0, 90.0}},
      bob: {0.04, {:number, 0.0, 0.5}}
    ],
    # `phase` outlives the action, which ends when the player lets go of the controls. `depth` is how
    # far the feet are below the surface. `time` drives the bobbing. `air` is what it does above the
    # surface: it leaps out or plunges in.
    state: %{phase: nil, depth: 0.0, time: 0.0, air: nil}

  alias Wyram.Ability.Vector
  alias Wyram.Character.Immersion

  # How far above its head a creature still notices the surface, and how far below its feet the
  # ground, in blocks.
  @above 0.5
  @below 0.35
  # Where swimming starts and ends, as parts of the way from the waterline to the top of the head.
  # The gap between them keeps a creature from changing back and forth at the border.
  @start 0.25
  @stop 0.12
  # How strongly a creature is drawn to its waterline and how much that is damped, per second. It is
  # drawn up with at most `@pull` blocks per second squared.
  @spring 5.0
  @damping 6.5
  @pull 14.0
  # How much higher it gets while jump is held, as a part of its height. It brings a creature of up to
  # 1.8 blocks onto ground one block below the surface.
  @kick 0.16
  # Seconds for bobbing up and down once, and the speed from which on it doesn't bob.
  @wave 2.6
  @calm 1.0
  # It leaps out when it is fast enough to rise by this part of its height without the liquid.
  @leap 0.25
  # The sine of the angle from which on it swims up with all its `leap_speed`.
  @steep 0.5
  # From this speed on, in blocks per second, it shows strokes.
  @stroke 0.6
  # So fast it still falls when it gets into the liquid.
  @plunge 2.0
  # How far below its feet a creature that dives through the air looks for water, in blocks.
  @notice 8.0
  # A speed sideways that tilts a leap as if it was at least this fast.
  @tilt 3.0
  @same 1.0e-6

  @impl true
  def check(%{speed: speed, fast_speed: fast}) when fast < speed,
    do: {:error, "fast_speed must be at least speed (#{speed}), got #{fast}"}

  def check(%{leap_speed: leap, fast_speed: fast}) when leap < fast,
    do: {:error, "leap_speed must be at least fast_speed (#{fast}), got #{leap}"}

  def check(_), do: :ok

  @impl true
  def queries(%{contact: %{immersion: %Immersion{}}, creature: creature} = turn) do
    {x, y, z} = creature.position

    %{
      here: Query.immersion(turn, posture: :stand),
      above: Query.immersion(turn, posture: :stand, from: {x, y + @above, z}),
      floor: Query.sweep(turn, {0.0, -@below, 0.0})
    }
  end

  # A creature that goes down head first in the air wants to know whether there is water.
  def queries(turn),
    do: if(plunges?(turn), do: %{below: Query.sweep(turn, {0.0, -@notice, 0.0})}, else: %{})

  defp plunges?(%{creature: %{grounded: grounded, velocity: {_, up, _}}, input: input} = turn),
    do:
      not grounded and turn.action == nil and up < @plunge and input.forward > 0 and
        not input.sneaking and down?(turn)

  @impl true
  def update(%{answers: %{here: %{unavailable: false}}} = turn) do
    # An earlier ability that acts moves the creature itself.
    phase = if turn.free, do: phase(turn, before(turn))
    time = if phase, do: turn.state.time + turn.dt, else: 0.0
    # What it did in the air goes on until it swims.
    air = if phase == nil and not turn.creature.grounded, do: turn.state.air
    act(%{turn | state: %{phase: phase, depth: depth(turn), time: time, air: air}}, phase)
  end

  def update(turn),
    do: act(%{turn | state: %{phase: nil, depth: 0.0, time: 0.0, air: air(turn)}}, nil)

  defp air(%{answers: %{below: %{immersion: %{part: 1.0}}}}), do: :plunge

  defp air(%{creature: %{grounded: false, velocity: {_, up, _}}, state: state} = turn)
       when up > -@plunge,
       do: if(before(turn) == :leap or state.air == :leap, do: :leap)

  defp air(_), do: nil

  defp act(turn, nil), do: Turn.stop(turn)

  defp act(turn, phase) do
    turn =
      if Turn.acting?(turn),
        do: %{turn | action: %{turn.action | phase: phase}},
        else: Turn.start(turn, :swim, phase: phase)

    if phase in [:dive, :leap], do: Turn.posture(turn, :prone), else: turn
  end

  # What the creature did in the last step, as long as no other ability took over since.
  defp before(turn),
    do: if(Turn.acting?(turn) or turn.action == nil, do: turn.state.phase)

  defp phase(turn, before) do
    leaps = leaps?(turn, before)

    cond do
      before != nil and leaps and out?(turn) -> :leap
      not swims?(turn, before) -> nil
      not leaps and surface?(turn, before) -> :surface
      true -> :dive
    end
  end

  # Whether the speed up carries it out of the liquid. A leap goes on until that speed is spent.
  defp leaps?(%{creature: %{velocity: {_, up, _}}}, :leap), do: up > 0

  defp leaps?(%{creature: %{velocity: {_, up, _}, body: body}} = turn, _before),
    do: up > 0 and up * up > 2 * body.gravity * height(turn) * @leap

  defp out?(turn), do: near?(turn) and Contact.clear?(turn.answers.here) and not down?(turn)

  # Whether the back of a creature that lies flat is at the surface.
  defp near?(turn), do: depth(turn) <= line(turn, @start)

  # All under a ceiling there is nothing to stand up for.
  defp swims?(%{answers: %{here: here}, contact: %{immersion: %{part: part}}} = turn, nil),
    do: depth(turn) > line(turn, @start) or (part == 1.0 and not Contact.clear?(here))

  defp swims?(%{answers: %{here: here}, contact: %{immersion: %{part: part}}} = turn, before) do
    stays = before == :dive and part == 1.0 and (down?(turn) or not Contact.clear?(here))
    stays or not stands?(turn)
  end

  # Whether there is ground close below on which the creature can stand with its head out.
  defp stands?(%{answers: %{floor: floor}, creature: %{position: {_, y, _}}} = turn) do
    {_, ground, _} = floor.position
    floor.grounded and depth(turn) + y - ground <= line(turn, @stop)
  end

  defp surface?(%{answers: %{here: here}} = turn, before) do
    near =
      if before == :dive,
        do: near?(turn),
        else: depth(turn) < height(turn) + @above - @same

    near and Contact.clear?(here) and not down?(turn) and held_up?(turn)
  end

  # Only a creature that floats stays at the surface without swimming.
  defp held_up?(%{input: input} = turn),
    do: lift(turn) > 1.0 + @same or input.jump_held or input.forward != 0 or input.right != 0

  # What the liquid carries of a creature that is all under.
  defp lift(%{contact: %{immersion: immersion}, creature: %{body: body}} = turn),
    do: Immersion.lift(%{immersion | depth: height(turn)}, body)

  # How far the feet are below the surface. It is at most the height and `@above`.
  defp depth(%{answers: %{here: here, above: above}} = turn) do
    depth = depth(here)

    if depth >= height(turn) - @same and above.immersion != nil,
      do: depth(above) + @above,
      else: depth
  end

  defp depth(%{immersion: nil}), do: 0.0
  defp depth(%{immersion: %{depth: depth}}), do: depth

  defp height(turn), do: elem(turn.creature.body.postures.stand, 0)

  defp line(%{settings: %{waterline: line}} = turn, part),
    do: height(turn) * (line + (1 - line) * part) - @same

  defp down?(%{settings: %{dive_angle: angle}} = turn) do
    {_, y, _} = aim(turn.input)
    turn.input.sneaking or y < -:math.sin(angle * :math.pi() / 180)
  end

  @impl true
  def move(%{state: %{phase: phase}} = turn) do
    if Turn.acting?(turn),
      do: turn |> show(phase) |> swim(phase),
      else: show(turn, turn.state.air)
  end

  defp show(turn, nil), do: turn

  # A leap goes over in an arc: the part is 0 straight up, a half when level and 1 straight down.
  defp show(%{creature: %{velocity: {x, y, z}}} = turn, :leap) do
    angle = :math.atan2(y, max(@tilt, :math.sqrt(x * x + z * z)))
    Turn.pose(turn, :leap, part: 0.5 - angle / :math.pi())
  end

  defp show(turn, :plunge), do: Turn.pose(turn, :plunge)
  defp show(turn, phase), do: Turn.pose(turn, pose(turn, phase))

  # A creature that glides ahead or swims that way makes strokes, but not one that a wall stops.
  defp pose(%{input: input, creature: %{velocity: {x, y, z}}}, phase) do
    pitch = if phase == :surface, do: 0.0, else: input.pitch
    {to_x, to_y, to_z} = aim(%{input | pitch: pitch, forward: 1.0, right: 0.0})
    ahead = x * to_x + y * to_y + z * to_z
    moving = :math.sqrt(x * x + y * y + z * z)
    strokes = if(input.forward > 0, do: moving, else: ahead) > @stroke

    case phase do
      # A fall goes on below the surface.
      :surface when y < -@plunge -> :sink
      :surface -> if strokes, do: :swim, else: :tread
      :dive -> if strokes, do: :dive, else: drift(y)
    end
  end

  defp drift(y) when y > @stroke, do: :rise
  defp drift(y) when y < -@stroke, do: :sink
  defp drift(_), do: :hover

  defp swim(%{input: input, contact: %{immersion: immersion}} = turn, phase) do
    {_, to_y, _} = to = direction(input, phase)
    speed = pace(turn, to_y) / immersion.thickness
    pushed = push(turn.motion.velocity, to, speed, Immersion.kept(immersion, turn.dt))

    case phase do
      :surface -> Turn.move(turn, velocity: float(pushed, turn), gravity: 0.0, mode: :swim)
      :dive -> Turn.move(turn, velocity: pushed, gravity: still(turn, to), mode: :dive)
      :leap -> Turn.move(turn, velocity: pushed, gravity: leave(turn), mode: :dive)
    end
  end

  # What swimming adds to the speed that the liquid leaves. Together they never pass the faster of the
  # speed before and `speed`.
  defp push({x, y, z}, {to_x, to_y, to_z}, speed, kept) do
    push = speed * (1 - kept)
    {x + to_x * push, y + to_y * push, z + to_z * push}
  end

  # The steeper it swims up in a hurry, the faster it gets.
  defp pace(%{settings: settings, input: %{running: true}}, up) do
    steep = up |> Kernel./(@steep) |> max(0.0) |> min(1.0)
    settings.fast_speed + (settings.leap_speed - settings.fast_speed) * steep
  end

  defp pace(%{settings: settings}, _up), do: settings.speed

  # The liquid carries what is still in it.
  defp leave(%{creature: %{body: body}, contact: %{immersion: %{part: part}}} = turn),
    do: body.gravity * (1 - min(1.0, lift(turn)) * part)

  # A creature that reaches the ground faster than it swims has fallen there. The liquid was not deep
  # enough to stop it, so this is a landing like any other.
  @impl true
  def settle(%{contact: %{landed: true, impact: {_, y, _}}, settings: settings} = turn),
    do: if(y < -settings.fast_speed, do: Turn.stop(turn), else: turn)

  def settle(turn), do: turn

  # The more a creature swims, the less it floats or sinks, so that it gets where it looks.
  defp still(turn, {x, y, z}) do
    effort = min(1.0, :math.sqrt(x * x + y * y + z * z))
    turn.creature.body.gravity * (1 - lift(turn)) * (1 - effort)
  end

  # Draws the creature to its waterline.
  defp float({x, y, z}, %{state: state, settings: settings} = turn) do
    rest = max(0.0, 1 - :math.sqrt(x * x + z * z) / @calm)
    wave = settings.bob * rest * :math.sin(2 * :math.pi() * state.time / @wave)
    kick = if turn.input.jump_held, do: @kick, else: 0.0
    line = height(turn) * (settings.waterline - kick) + wave
    pull = @spring * @spring * (state.depth - line)
    pull = pull |> min(@pull) |> max(-turn.creature.body.gravity)
    {x, y + (pull - @damping * y) * turn.dt, z}
  end

  # Where the input points, at most 1 long.
  defp direction(input, :surface), do: aim(%{input | pitch: 0.0}) |> shorten()

  defp direction(input, _phase) do
    {x, y, z} = aim(input)
    up = if(input.jump_held, do: 1.0, else: 0.0) - if(input.sneaking, do: 1.0, else: 0.0)
    shorten({x, y + up, z})
  end

  @doc false
  def stroking?(input, phase), do: direction(input, phase) != {0.0, 0.0, 0.0}

  # Where the movement keys point along the look.
  defp aim(%{yaw: yaw, pitch: pitch, forward: forward, right: right}),
    do: yaw |> Vector.aim(pitch, forward, right) |> shorten()

  defp shorten({x, y, z}) do
    length = max(1.0, :math.sqrt(x * x + y * y + z * z))
    {x / length, y / length, z / length}
  end
end
