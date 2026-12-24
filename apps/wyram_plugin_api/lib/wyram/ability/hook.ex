defmodule Wyram.Ability.Hook do
  @moduledoc """
  A grappling hook on a rope. A new `hook_request` in the input shoots it.

  The hook flies from the eyes along the look, in a straight line at `speed` blocks per second. It
  holds on to the first solid block it meets within `range` blocks of the eyes, unless the block
  refuses hooks; see `Wyram.Capability.Surface`. The rope passes through terrain.

  While a hook is out, in the air or on a block, the next `hook_request` lets it go. It also shoots the
  next one in the same step if the look meets something that would hold. So one press goes from surface
  to surface. A creature never has two hooks.

  Holding the key, which `hook` in the input says, for `hold` seconds lets go of whatever is out then.
  This is only for a press that found a rope on a block. So a long press never drops a first shot.

  On the ground the hook does nothing to the creature, which walks, climbs and swims as before. The
  rope follows it up to a length of `range` blocks, measured from the chest. Then it holds the creature
  back, whatever that does, but never pulls it. A hook lets go when its block breaks or becomes another
  one, and when the terrain there isn't loaded.

  ## Swinging

  When the creature leaves the ground, by a jump or over an edge, the rope locks at the length it has
  then. The swing begins as soon as that is tight. It turns the fall into speed sideways and makes no
  speed from nothing; see `Wyram.Ability.Rope`.

  - Moving pumps: it speeds the swing up by `pump` blocks per second squared, or slows it down by
    `brake` when it goes against it. So holding one direction is enough. Pumping alone never brings a
    creature above `pump_speed` at the lowest point of its rope.
  - Sneaking lets out rope, `let_out` blocks per second up to `range`.
  - The next `hook_request` lets go, and the creature flies on with its speed, also while the next hook
    is on its way. A new press of jump lets go too, and adds `kick` blocks per second upward.
  - Within `late` seconds after leaving the ground a press of jump is still a jump. Give this the same
    value as the `late` of `Wyram.Ability.Jump`.
  - `turned` is the part of a fall that a rope turns sideways when it gets tight, and `drag` the part
    of its speed that a swing loses in a second.

  On the ground, and during the action of another ability, the rope follows again.

  ## With other abilities

  The swing is an action, because nothing else may steer the creature meanwhile. It lasts only from
  `move/1` to the end of the step. So in between any ability can start its own action, as in a fall: grab
  an edge, scramble up a wall or swim. The rope itself is no action and holds during all of them.

  ## For presentation

  It shows `:rope` with these fields:

  - `state` is `:ready` without a hook in the air, and then `:flying` or `:attached`.
  - `range` is how far a hook would go.
  - `hook` is where the tip of the hook is, and `way` the direction in which it flew there.
  - `speed`, while it flies, is in blocks per second.
  - `length`, while it is attached, is how much rope the creature has.

  A shot asks for the pose `:shoot`, and a swing for `:swing`. Its part says where the hook is, seen the
  way the creature looks: 0 behind it, a half above it and 1 ahead of it. During a swing the mode is
  `:swing`. List the ability early, right
  after `Wyram.Ability.Fly` and `Wyram.Ability.Bounce`, so that others don't hide its poses, and before
  `Wyram.Ability.Jump`.
  """
  # The rope must hold during a roll or a climb too.
  use Wyram.Ability,
    guard: true,
    settings: [
      range: {32.0, {:number, 1.0, 48.0}},
      speed: {60.0, {:number, 1.0, 400.0}},
      let_out: {6.0, {:number, 0.0, 100.0}},
      pump: {12.0, {:number, 0.0, 100.0}},
      brake: {4.0, {:number, 0.0, 100.0}},
      pump_speed: {20.0, {:number, 0.0, 100.0}},
      turned: {0.8, {:number, 0.0, 1.0}},
      drag: {0.15, {:number, 0.0, 10.0}},
      kick: {6.0, {:number, 0.0, 100.0}},
      late: {0.1, {:number, 0.0, 0.5}},
      hold: {0.25, {:number, 0.02, 5.0}}
    ],
    # `rope` is nil, or a map with the `state` and the fields that are shown. An attached one also has
    # the `cell` and the `block` that it holds on to, and says whether its length is `locked`.
    # `holding` is how long the press of the hook's key that found a rope on a block has been held, or
    # nil. `held` tells a new press of jump from a held one, and `press` whose this one is. `air` is how
    # long the creature has been in the air on its own, and `swings` whether the rope has carried it
    # since. `swing` is what the rope does in this step, as `{rope, swing}`.
    state: %{
      request: 0,
      holding: nil,
      rope: nil,
      held: false,
      press: nil,
      air: 0.0,
      swings: false,
      swing: nil
    }

  alias Wyram.Ability.Rope

  # One question about terrain goes this far, in blocks.
  @piece 8.0
  # How long the pose of a shot takes, in seconds.
  @shot 0.35
  # How long letting go with a kick shows.
  @takeoff 0.08
  # Where the rope ends on the creature, as a part of its standing height.
  @chest 0.7
  # Less than any length that matters, for sums that should be exact.
  @near 1.0e-6
  # Less time than this is only a rounding error.
  @moment 1.0e-9

  @impl true
  def queries(%{state: %{rope: rope}, input: input} = turn) do
    case {presses(turn), rope} do
      {0, nil} -> %{}
      {0, %{state: :attached, cell: cell}} -> %{anchor: Query.block(turn, cell)}
      {0, rope} -> fly(turn, rope)
      _ when input.cancel_actions -> %{}
      # A first shot flies whatever is ahead.
      {1, nil} -> fly(turn, shot(turn))
      _ -> Map.merge(fly(turn, shot(turn)), aim(turn))
    end
  end

  defp fly(turn, rope), do: %{flight: Query.ray(turn, flight(turn, rope), from: rope.hook)}

  # What the look meets within the range. One question goes only so far, so these go on from each other.
  defp aim(%{settings: %{range: range}} = turn) do
    way = look(turn.input)
    pieces = ceil(range / @piece)
    by = scale(way, range / pieces)

    for piece <- 0..(pieces - 1), into: %{} do
      from = add(eyes(turn), scale(way, range * piece / pieces))
      {{:aim, piece}, Query.ray(turn, by, from: from)}
    end
  end

  # Whether a hook that is shot now would hold.
  defp holds?(answers, piece \\ 0) do
    case answers do
      %{{:aim, ^piece} => %{unavailable: false, touch: nil}} -> holds?(answers, piece + 1)
      %{{:aim, ^piece} => %{unavailable: false, touch: touch}} -> touch.hooks
      _ -> false
    end
  end

  @impl true
  def update(turn) do
    shoots = shoots?(turn)
    turn = if shoots, do: Turn.pose(turn, :shoot, seconds: @shot), else: turn
    free = free?(turn)
    holding = holding(turn)
    rope = if not lets_go?(holding, turn.settings.hold), do: rope(turn, shoots, free)
    carry(turn, rope, free, holding)
  end

  # Whether the rope still carries the creature, and what a press of jump means then.
  defp carry(%{input: input, state: state} = turn, rope, free, holding) do
    air = if free, do: state.air + turn.dt, else: 0.0
    swings = state.swings and free and match?(%{state: :attached}, rope)
    press = if pressed?(turn), do: press(swings, air, turn.settings.late)

    state = %{
      request: max(state.request, input.hook_request),
      holding: if(rope, do: holding),
      rope: if(press == :release, do: nil, else: rope),
      held: input.jump,
      press: press,
      air: air,
      swings: swings and press == nil,
      swing: nil
    }

    release(show(%{turn | state: state}))
  end

  # The action keeps this press from the abilities that would jump with it.
  defp release(%{state: %{press: :release}} = turn), do: Turn.start(turn, :release)
  defp release(turn), do: turn

  defp pressed?(%{input: input, state: state}),
    do: input.jump and not state.held and not input.cancel_actions

  @doc false
  # Whose press of jump this is. It lets go of a rope that carries the creature. Just after it left the
  # ground the press still is a late jump.
  @spec press(boolean(), number(), number()) :: :release | :jump
  def press(swings, air, late),
    do: if(swings and air > late - @moment, do: :release, else: :jump)

  # Whether only the air and the rope move the creature.
  defp free?(%{creature: creature, action: action}),
    do: not creature.grounded and not creature.unavailable and action == nil

  # The rope as the presses of this step and the terrain leave it. Any press ends the old one.
  defp rope(%{state: %{rope: rope}} = turn, shoots, free) do
    rope =
      cond do
        presses(turn) == 0 -> rope
        shoots -> shot(turn)
        true -> nil
      end

    rope |> follow(turn) |> measure(turn, free)
  end

  defp shot(turn), do: %{state: :flying, hook: eyes(turn), way: look(turn.input)}

  defp shoots?(%{state: %{rope: rope}, input: input, creature: creature} = turn) do
    shoots?(presses(turn), rope != nil, holds?(turn.answers)) and not input.cancel_actions and
      not creature.unavailable
  end

  defp presses(turn), do: presses(turn.input.hook_request, turn.state.request)

  @doc false
  # How many presses are new. The client counts them all, so none is lost between two steps.
  @spec presses(non_neg_integer(), non_neg_integer()) :: non_neg_integer()
  def presses(count, seen), do: max(count - seen, 0)

  @doc false
  # Whether a hook flies after this many presses in one step. `out` says whether one was out before, and
  # `holds` whether a new one would hold. Then each press shoots. Otherwise a press with a hook out lets
  # go and the next one shoots, so they take turns.
  @spec shoots?(non_neg_integer(), boolean(), boolean()) :: boolean()
  def shoots?(0, _out, _holds), do: false
  def shoots?(_presses, _out, true), do: true
  def shoots?(presses, out, false), do: rem(presses, 2) == if(out, do: 0, else: 1)

  # How long the key has been held since a press that found a rope on a block.
  defp holding(%{state: state, input: input} = turn) do
    attached = match?(%{state: :attached}, state.rope)
    if input.hook, do: holding(presses(turn), attached, state.holding, turn.dt)
  end

  @doc false
  @spec holding(non_neg_integer(), boolean(), number() | nil, number()) :: number() | nil
  def holding(0, _attached, nil, _dt), do: nil
  def holding(0, _attached, held, dt), do: held + dt
  def holding(1, true, _held, _dt), do: 0.0
  # Of several presses the last one found a hook in the air, or none.
  def holding(_presses, _attached, _held, _dt), do: nil

  @doc false
  @spec lets_go?(number() | nil, number()) :: boolean()
  def lets_go?(nil, _hold), do: false
  def lets_go?(held, hold), do: held > hold - @moment

  # How far the hook flies in this step. It never gets further from the eyes than the range.
  defp flight(%{settings: settings, dt: dt} = turn, rope) do
    room = settings.range - Rope.distance(rope.hook, eyes(turn))
    scale(rope.way, max(0.0, min(settings.speed * dt, room)))
  end

  defp follow(nil, _turn), do: nil

  defp follow(%{state: :attached, block: block} = rope, %{answers: %{anchor: anchor}}),
    do: if(anchor.touch != nil and anchor.touch.block == block, do: rope)

  defp follow(%{state: :flying} = rope, %{answers: %{flight: ray}, settings: settings} = turn) do
    cond do
      ray.unavailable ->
        nil

      ray.touch != nil and ray.touch.hooks ->
        %{
          state: :attached,
          hook: ray.position,
          way: rope.way,
          length: settings.range,
          locked: false,
          least: 0.0,
          rate: 0.0,
          cell: ray.cell,
          block: ray.touch.block
        }

      ray.touch != nil or Rope.distance(ray.position, eyes(turn)) > settings.range - @near ->
        nil

      true ->
        %{rope | hook: ray.position}
    end
  end

  # How much rope there is. All of it while the creature stands or something else moves it. In the air
  # the rope keeps the length it had at first, and only `rate/1` changes that. Within this step it goes
  # from `least` to `length`, and `rate` is how fast that is.
  defp measure(%{state: :attached} = rope, %{settings: settings} = turn, free) do
    cond do
      not free ->
        %{rope | length: settings.range, locked: false}

      not rope.locked ->
        length = Rope.distance(turn.creature.position, center(rope, turn.creature))
        %{rope | length: length, least: length, rate: 0.0, locked: true}

      true ->
        length = Rope.pay(rope.length, rate(turn) * turn.dt, settings.range)
        # At the end of the rope there is no more of it to let out.
        rate = (length - rope.length) / turn.dt
        %{rope | length: length, least: min(rope.length, length), rate: rate}
    end
  end

  defp measure(rope, _turn, _free), do: rope

  # How fast the player lets out rope, in blocks per second.
  defp rate(%{input: %{sneaking: true}, settings: settings}), do: settings.let_out
  defp rate(_turn), do: 0.0

  @impl true
  def move(%{state: %{press: :release}, settings: settings, motion: motion} = turn) do
    {x, y, z} = motion.velocity
    Turn.move(turn, velocity: {x, y + settings.kick, z}, cue: {:takeoff, @takeoff})
  end

  # Whoever jumps now does that first.
  def move(%{state: %{rope: %{locked: true} = rope, press: nil}} = turn),
    do: swing(turn, line(rope, turn))

  def move(turn), do: turn

  # The swing begins when the rope gets tight. After that the creature is on it until something else
  # moves it or it lands, also where the rope gets slack for a moment.
  defp swing(%{creature: %{position: {x, y, z} = from}, dt: dt} = turn, rope) do
    swing = Rope.swing(rope, from, pump(turn, rope))

    if turn.state.swings or swing.held do
      {to_x, to_y, to_z} = swing.place

      %{turn | state: %{turn.state | swings: true, swing: {rope, swing}}}
      |> Turn.start(:swing)
      |> Turn.move(
        velocity: {(to_x - x) / dt, (to_y - y) / dt, (to_z - z) / dt},
        gravity: 0.0,
        mode: :swing
      )
    else
      turn
    end
  end

  # The velocity with what the player and the drag do to it in this step.
  defp pump(%{creature: %{position: from}, settings: settings, dt: dt} = turn, rope) do
    velocity = scale(turn.motion.velocity, 1 - settings.drag * dt)
    wish = Rope.along(rope, from, wish(turn.input))
    speed = :math.sqrt(dot(velocity, velocity))
    # How much of the wish goes against the swing, in the direction of the velocity.
    against = if speed > @near, do: max(0.0, -dot(wish, velocity) / speed), else: 0.0
    softer = against * max(0.0, settings.pump - settings.brake) / max(speed, @near)

    push = add(scale(wish, settings.pump * dt), scale(velocity, softer * dt))
    Rope.pump(velocity, push, Rope.most(rope, from, settings.pump_speed))
  end

  # Where the movement keys point, at most 1 long.
  defp wish(%{forward: forward, right: right, yaw: yaw}) do
    {sin, cos} = {:math.sin(yaw), :math.cos(yaw)}
    {x, z} = {sin * forward + cos * right, sin * right - cos * forward}
    scale({x, 0.0, z}, 1 / max(1.0, :math.sqrt(x * x + z * z)))
  end

  defp line(rope, %{settings: settings} = turn) do
    %Rope{
      center: center(rope, turn.creature),
      length: rope.length,
      rate: rope.rate,
      turned: settings.turned,
      gravity: turn.motion.gravity,
      dt: turn.dt
    }
  end

  @impl true
  def arrive(%{state: %{rope: %{state: :attached} = rope}, creature: creature} = turn) do
    center = center(rope, creature)
    # A creature that is further away already may stay there.
    tight = Rope.distance(creature.position, center)
    length = if Rope.reaches?(rope.length, tight), do: rope.length, else: tight

    cond do
      not Rope.reaches?(length, Rope.distance(turn.arrival.position, center)) ->
        hold(turn, center, length)

      # On the ground the swing is over, and the creature lands as from any fall.
      turn.arrival.grounded ->
        Turn.stop(turn)

      true ->
        turn
    end
  end

  def arrive(turn), do: turn

  # The rope is too short for the place. The creature falls or rises only as far as it lets it. Or
  # it goes along the circle that the rope leaves at its height, which gets smaller as it flies up and
  # never moves a creature that falls.
  defp hold(%{creature: %{position: {_, from, _}}, arrival: arrival} = turn, {x, y, z}, length) do
    {to_x, to_y, to_z} = arrival.position
    {east, south} = {to_x - x, to_z - z}
    aside = :math.sqrt(east * east + south * south)
    height = if aside <= length, do: :math.sqrt(length * length - aside * aside)
    reached = height && to_y |> max(y - height) |> min(y + height)
    level = to_y |> max(from) |> min(max(from, y + length))
    circle = :math.sqrt(max(0.0, length * length - (level - y) * (level - y)))

    cond do
      reached && between?(reached, from, to_y) ->
        Turn.redirect(turn, {to_x, reached, to_z})

      circle > 0.0 ->
        part = min(1.0, circle / max(aside, @near))
        Turn.redirect(turn, {x + east * part, level, z + south * part})

      true ->
        Turn.stay(turn)
    end
  end

  # Where the feet would be if the chest were at the hook.
  defp center(%{hook: {x, y, z}}, creature),
    do: {x, y - @chest * elem(creature.body.postures.stand, 0), z}

  # The action is over after every step. So an edge, a wall or water can take the creature in the next
  # one, and if nothing does, the rope has it again.
  @impl true
  def settle(%{state: %{swing: {rope, swing}}, contact: contact, motion: motion} = turn) do
    turn = put_in(turn.state.rope, taken(turn.state.rope, contact.position, rope.center))

    if Turn.acting?(turn) do
      velocity = Rope.kept(rope, swing, contact.position, motion.velocity)
      part = part(rope.center, contact.position, rope.length, turn.input.yaw)
      turn |> Turn.move(velocity: velocity) |> Turn.stop() |> Turn.pose(:swing, part: part)
    else
      turn
    end
  end

  def settle(turn), do: Turn.stop(turn)

  # How far the hook is ahead of the creature the way it looks: 0 behind it, a half above it, 1 ahead.
  defp part({x, _, z}, {from_x, _, from_z}, length, yaw) do
    ahead = :math.sin(yaw) * (x - from_x) - :math.cos(yaw) * (z - from_z)
    (0.5 + ahead / max(length, @near) / 2) |> max(0.0) |> min(1.0)
  end

  # The creature got only as much more rope as it took. Otherwise it would fall into the rest.
  defp taken(rope, place, center) do
    far = Rope.distance(place, center)
    %{rope | length: far |> max(rope.least) |> min(rope.length)}
  end

  defp between?(value, a, b), do: value >= min(a, b) - @near and value <= max(a, b) + @near

  defp show(%{state: %{rope: nil}, settings: settings} = turn),
    do: Turn.show(turn, :rope, state: :ready, range: settings.range)

  defp show(%{state: %{rope: %{state: :flying} = rope}, settings: settings} = turn),
    do: Turn.show(turn, :rope, Map.merge(rope, %{speed: settings.speed, range: settings.range}))

  defp show(%{state: %{rope: rope}, settings: settings} = turn) do
    shown = Map.take(rope, [:state, :hook, :way, :length])
    Turn.show(turn, :rope, Map.put(shown, :range, settings.range))
  end

  defp eyes(%{creature: %{position: {x, y, z}, eye_height: eyes}}), do: {x, y + eyes, z}

  defp look(%{yaw: yaw, pitch: pitch}) do
    level = :math.cos(pitch)
    {:math.sin(yaw) * level, :math.sin(pitch), -:math.cos(yaw) * level}
  end

  defp scale({x, y, z}, by), do: {x * by, y * by, z * by}
  defp add({x, y, z}, {a, b, c}), do: {x + a, y + b, z + c}
  defp dot({x, y, z}, {a, b, c}), do: x * a + y * b + z * c
end
