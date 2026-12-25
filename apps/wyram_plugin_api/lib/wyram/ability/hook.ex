defmodule Wyram.Ability.Hook do
  @moduledoc """
  A grappling hook on a rope. A new `hook_request` in the input shoots it.

  The hook flies from the eyes along the look, in a straight line at `speed` blocks per second. It
  holds on to the first solid block it meets within `range` blocks of the eyes, unless the block
  refuses hooks; see `Wyram.Capability.Surface`. The rope passes through terrain.

  While a hook is out, in the air or on a block, the next `hook_request` lets go of it at once. What else
  the press does shows when the key is up again, which `hook` in the input says:

  - Within `hold` seconds it was a tap, and the next hook flies. It goes for the place that the look met at
    the press, from where the eyes are then. If the look met nothing that would hold, none flies.
  - After that it was a hold, and it throws nothing.

  Without a hook out a hold has no other meaning, so the press shoots at once. A creature never has two
  hooks. When the input is released meanwhile, as by a menu, nothing is thrown.

  On the ground the hook does nothing to the creature, which walks, climbs and swims as before. The
  rope follows it up to a length of `range` blocks, measured from the chest. Then it holds the creature
  back, whatever that does. Only reeling pulls it. A hook lets go when its block breaks or becomes
  another one, and when the terrain there isn't loaded.

  ## Swinging

  When the creature leaves the ground, by a jump or over an edge, the rope locks at the length it has
  then. The swing begins as soon as that is tight. It turns the fall into speed sideways and makes no
  speed from nothing; see `Wyram.Ability.Rope`.

  - Moving pumps: it speeds the swing up by `pump` blocks per second squared, or slows it down by
    `brake` when it goes against it. So holding one direction is enough. Pumping alone never brings a
    creature above `pump_speed` at the lowest point of its rope.
  - Sneaking lets out rope, `let_out` blocks per second up to `range`. The creature doesn't crouch then, also
    where the rope is slack. On the ground it sneaks as ever.
  - The next `hook_request` lets go, and the creature flies on with its speed, also while the next hook
    is on its way. A new press of jump lets go too, and adds `kick` blocks per second upward.
  - Within `late` seconds after leaving the ground a press of jump is still a jump. Give this the same
    value as the `late` of `Wyram.Ability.Jump`.
  - `turned` is the part of a fall that a rope turns sideways when it gets tight, and `drag` the part
    of its speed that a swing loses in a second.

  On the ground, and during the action of another ability, the rope follows again.

  ## Reeling

  `reeling` in the input pulls the creature to the hook, `reel` blocks per second, from the ground as well
  as during a swing. The rope is tight at once, however long it was before.

  - The reel gets faster and slower by `reel_acceleration`. So it also comes to a stop before the rope is
    `least` blocks long, and holds the creature there.
  - A shorter rope makes a swing faster, up to `spin` radians per second; see `Wyram.Ability.Rope`.
  - Letting go of the hook meanwhile keeps the speed, that of the reel too.
  - On terrain that is in the way the creature slides along, to where it is closest to the hook, and stops
    there.
  - Reeling and sneaking together cancel each other out: the rope keeps its length, and a creature on the
    ground stays there.
  - During the action of another ability it does nothing. So hands that found an edge keep it.

  ## With other abilities

  The swing is an action, because nothing else may steer the creature meanwhile. It lasts only from
  `move/1` to the end of the step. So in between any ability can start its own action, as in a fall: grab
  an edge, scramble up a wall or swim. The rope itself is no action and holds during all of them.

  ## For presentation

  It shows `:rope` with these fields:

  - `state` is `:ready` without a hook in the air, and then `:flying` or `:attached`. While the key is down
    and nobody knows yet whether that is a tap, it is `:waiting`.
  - `range` is how far a hook would go.
  - `hook` is where the tip of the hook is, and `way` the direction in which it flew there.
  - `place`, while it waits, is where the next hook would go. It is missing if none would hold.
  - `speed`, while it flies, is in blocks per second.
  - `length`, while it is attached, is how much rope the creature has.

  A shot asks for the pose `:shoot`, a swing for `:swing` and a reel for `:reel`. The part of the last two
  says where the hook is, seen the way the creature looks: 0 behind it, a half above it and 1 ahead of it.
  The mode is `:swing` during both, and the motion says that the creature is `carried`. List the
  ability early, right after `Wyram.Ability.Fly` and `Wyram.Ability.Bounce`, so that others don't hide
  its poses, and before `Wyram.Ability.Jump`.
  """
  # The rope must hold during a roll or a climb too.
  use Wyram.Ability,
    before: [Wyram.Ability.Jump, Wyram.Ability.Sneak],
    matches: [{Wyram.Ability.Jump, [:late]}],
    guard: true,
    settings: [
      range: {32.0, {:number, 1.0, 48.0}},
      speed: {60.0, {:number, 1.0, 400.0}},
      let_out: {6.0, {:number, 0.0, 100.0}},
      reel: {14.0, {:number, 0.0, 100.0}},
      reel_acceleration: {70.0, {:number, 1.0, 1000.0}},
      least: {0.3, {:number, 0.1, 48.0}},
      spin: {4.0, {:number, 0.0, 100.0}},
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
    # the `cell` and the `block` that it holds on to, and says whether its length is `locked`. `wind` is
    # how fast the reel turns, and `pressed` whether it pulled the creature against terrain.
    # `waiting` belongs to a press of the hook's key that let go of a hook and can still become a tap: the
    # `place` that the look met, or nil, and the `time` it has been held. `held` tells a new press of
    # jump from a held one, and `press` whose this one is. `air` is how long the creature has been in the
    # air on its own, and `swings` whether the rope has carried it since. `swing` is what the rope does in
    # this step, as `{rope, swing}`.
    state: %{
      request: 0,
      waiting: nil,
      rope: nil,
      held: false,
      press: nil,
      air: 0.0,
      swings: false,
      swing: nil
    }

  import Wyram.Ability.Vector, only: [add: 2, dot: 2, scale: 2, sub: 2]
  alias Wyram.Ability.{Rope, Vector}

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
  def queries(turn) do
    case {presses(turn), stopped?(turn)} do
      {0, _stopped} -> follows(turn)
      {_presses, true} -> %{}
      # A first shot flies whatever is ahead.
      {1, false} -> if out?(turn), do: aims(turn), else: fly(turn, shot(turn))
      {_presses, false} -> aims(turn)
    end
  end

  defp aims(turn), do: Map.merge(fly(turn, shot(turn)), aim(turn))

  # What the hook that is out needs to know, or the one that a tap throws now.
  # A connecting arm can retract without the block in the cell changing.
  # Look just inside the face from the hook toward the center of its cell.
  defp follows(%{state: %{rope: %{state: :attached, connecting: true} = rope}} = turn) do
    {x, y, z} = rope.cell
    inward = sub({x + 0.5, y + 0.5, z + 0.5}, rope.hook)
    %{anchor: Query.ray(turn, scale(inward, @near), from: rope.hook)}
  end

  defp follows(%{state: %{rope: %{state: :attached, cell: cell}}} = turn),
    do: %{anchor: Query.block(turn, cell)}

  defp follows(%{state: %{rope: nil}} = turn) do
    case key(turn) do
      {nil, _waiting} -> %{}
      {shot, _waiting} -> fly(turn, shot)
    end
  end

  defp follows(%{state: %{rope: rope}} = turn), do: fly(turn, rope)

  defp fly(turn, rope), do: %{flight: Query.ray(turn, flight(turn, rope), from: rope.hook)}

  # What the look meets within the range. One question goes only so far, so these go on from each other.
  defp aim(%{settings: %{range: range}} = turn) do
    way = aimed(turn.input)
    pieces = ceil(range / @piece)
    by = scale(way, range / pieces)

    for piece <- 0..(pieces - 1), into: %{} do
      from = add(eyes(turn), scale(way, range * piece / pieces))
      {{:aim, piece}, Query.ray(turn, by, from: from)}
    end
  end

  # The place where a hook that is shot now would hold, or nil.
  defp met(answers, piece \\ 0) do
    case answers do
      %{{:aim, ^piece} => %{unavailable: false, touch: nil}} -> met(answers, piece + 1)
      %{{:aim, ^piece} => %{unavailable: false, touch: %{hooks: true}} = ray} -> ray.position
      _ -> nil
    end
  end

  @impl true
  def update(turn) do
    {shot, waiting} = key(turn)
    turn = if shot, do: Turn.pose(turn, :shoot, seconds: @shot), else: turn
    # Any press ends the old rope.
    rope = follow(shot || if(presses(turn) == 0, do: turn.state.rope), turn)
    free = free?(turn, rope)
    carry(turn, measure(rope, turn, free), free, waiting)
  end

  # The hook that the key throws in this step, and the press that can still become a tap.
  defp key(turn) do
    presses = presses(turn)

    cond do
      stopped?(turn) -> {nil, nil}
      presses > 0 -> begun(turn, presses, met(turn.answers))
      true -> goes_on(turn)
    end
  end

  defp begun(turn, presses, place) do
    case means(presses, out?(turn), place != nil, turn.input.hook) do
      :shoot -> {shot(turn), nil}
      :wait -> {nil, %{place: place, time: 0.0}}
      :let_go -> {nil, nil}
    end
  end

  defp goes_on(%{state: %{waiting: nil}}), do: {nil, nil}

  defp goes_on(%{state: %{waiting: waiting}} = turn) do
    time = waiting.time + turn.dt

    case wait(turn.input.hook, time, turn.settings.hold) do
      :tap -> {shot(turn, waiting.place), nil}
      :wait -> {nil, %{waiting | time: time}}
      :hold -> {nil, nil}
    end
  end

  # Whether the player has no say over the key now. A release then is none of theirs.
  defp stopped?(turn), do: turn.input.cancel_actions or turn.creature.unavailable

  # Whether a hook is out, or would be if the key went up now.
  defp out?(%{state: %{rope: nil, waiting: nil}}), do: false
  defp out?(%{state: %{rope: nil, waiting: %{place: place}}}), do: place != nil
  defp out?(_turn), do: true

  # Whether the rope still carries the creature, and what a press of jump means then.
  defp carry(%{input: input, state: state, creature: creature} = turn, rope, free, waiting) do
    air = air(turn, free)
    swings = state.swings and free and match?(%{state: :attached}, rope)

    press =
      if pressed?(turn), do: press(swings and not creature.grounded, air, turn.settings.late)

    state = %{
      request: max(state.request, input.hook_request),
      waiting: waiting,
      rope: if(press == :release, do: nil, else: rope),
      held: input.jump,
      press: press,
      air: air,
      swings: swings and press == nil,
      swing: nil
    }

    %{turn | state: state} |> show() |> release() |> stand()
  end

  # In the air the key that sneaks belongs to the rope.
  defp stand(
         %{
           state: %{rope: %{locked: true}},
           creature: %{grounded: false},
           input: %{sneaking: true, crawling: false}
         } = turn
       ),
       do: Turn.posture(turn, :stand)

  defp stand(turn), do: turn

  # A reel that lifts a creature off the ground leaves no late jump. So a press of jump lets go at once.
  defp air(_turn, false), do: 0.0
  defp air(%{creature: %{grounded: true}, settings: settings}, true), do: settings.late
  defp air(%{state: state, dt: dt}, true), do: state.air + dt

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
  defp free?(%{creature: creature, action: action} = turn, rope) do
    not creature.unavailable and action == nil and
      (not creature.grounded or pulls?(turn, rope))
  end

  # Whether the player reels, and there is rope left for it.
  defp pulls?(%{input: input, creature: creature, settings: settings}, %{state: :attached} = rope) do
    reels?(input) and
      Rope.distance(creature.position, center(rope, creature)) > settings.least + @near
  end

  defp pulls?(_turn, _rope), do: false

  defp reels?(input), do: input.reeling and not input.sneaking and not input.cancel_actions

  # A hook that leaves the eyes along the look of the press, or toward a place.
  defp shot(turn), do: %{state: :flying, hook: eyes(turn), way: aimed(turn.input)}
  defp shot(_turn, nil), do: nil

  defp shot(turn, place) do
    eyes = eyes(turn)
    far = Rope.distance(eyes, place)
    shot = shot(turn)
    if far > @near, do: %{shot | way: scale(sub(place, eyes), 1 / far)}, else: shot
  end

  defp presses(turn), do: presses(turn.input.hook_request, turn.state.request)

  @doc false
  # How many presses are new. The client counts them all, so none is lost between two steps.
  @spec presses(non_neg_integer(), non_neg_integer()) :: non_neg_integer()
  def presses(count, seen), do: max(count - seen, 0)

  @doc false
  # Whether a hook is out after this many taps in one step. `out` says whether one was out before, and
  # `holds` whether a new one would hold. Then each tap shoots. Otherwise a tap with a hook out lets go
  # and the next one shoots, so they take turns.
  @spec out?(non_neg_integer(), boolean(), boolean()) :: boolean()
  def out?(0, out, _holds), do: out
  def out?(_taps, _out, true), do: true
  def out?(taps, out, false), do: rem(taps, 2) == if(out, do: 0, else: 1)

  @doc false
  # What the last of the new presses does in its step. The ones before it were taps. Without a hook out
  # it shoots. Otherwise it only lets go while the key is `held`, because it may become a hold.
  @spec means(pos_integer(), boolean(), boolean(), boolean()) :: :shoot | :wait | :let_go
  def means(presses, out, holds, held) do
    cond do
      not out?(presses - 1, out, holds) -> :shoot
      held -> :wait
      holds -> :shoot
      true -> :let_go
    end
  end

  @doc false
  # What a press that let go of a hook has become after `time` seconds.
  @spec wait(boolean(), number(), number()) :: :tap | :wait | :hold
  def wait(false, _time, _hold), do: :tap
  def wait(true, time, hold), do: if(time > hold - @moment, do: :hold, else: :wait)

  # How far the hook flies in this step. It never gets further from the eyes than the range.
  defp flight(%{settings: settings, dt: dt} = turn, rope) do
    room = settings.range - Rope.distance(rope.hook, eyes(turn))
    scale(rope.way, max(0.0, min(settings.speed * dt, room)))
  end

  defp follow(nil, _turn), do: nil

  defp follow(%{state: :attached, block: block} = rope, %{answers: %{anchor: anchor}}),
    do:
      if(
        anchor.touch != nil and anchor.cell == rope.cell and anchor.touch.block == block and
          (not rope.connecting or anchor.position == rope.hook),
        do: rope
      )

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
          most: settings.range,
          rate: 0.0,
          wind: 0.0,
          slower: 0.0,
          pressed: false,
          cell: ray.cell,
          connecting: ray.touch.connecting,
          block: ray.touch.block
        }

      ray.touch != nil or Rope.distance(ray.position, eyes(turn)) > settings.range - @near ->
        nil

      true ->
        %{rope | hook: ray.position}
    end
  end

  # How much rope there is. All of it while the creature stands or something else moves it. In the air
  # the rope keeps the length it had at first, and only the player changes that. The creature then has
  # between `least` and `most` of it at the end of this step, and `rate` is how fast it gets longer.
  defp measure(%{state: :attached} = rope, %{settings: settings}, false) do
    %{rope | length: settings.range, locked: false, wind: 0.0, pressed: false}
  end

  defp measure(%{state: :attached} = rope, %{settings: settings, dt: dt} = turn, true) do
    far = Rope.distance(turn.creature.position, center(rope, turn.creature))
    from = if rope.locked, do: rope.length, else: far
    # A reel takes in what is slack at once, also while it comes to a stop.
    from = if reels?(turn.input) or rope.wind > 0, do: min(from, far), else: from
    wind = wind(turn, rope.wind, from)

    length =
      if wind > 0,
        do: Rope.take(from, wind * dt, settings.least),
        else: Rope.pay(from, let_out(turn) * dt, settings.range)

    %{
      rope
      | length: length,
        least: min(from, length),
        most: max(from, length),
        # At the end of the rope there is no more of it to let out.
        rate: (length - from) / dt,
        wind: wind,
        slower: max(rope.wind - wind, 0.0),
        locked: true
    }
  end

  defp measure(rope, _turn, _free), do: rope

  # How fast the reel turns, in blocks per second. It can still stop before the rope is too short.
  defp wind(%{input: input, settings: settings, dt: dt}, before, length) do
    wanted = if reels?(input), do: settings.reel, else: 0.0
    room = max(length - settings.least, 0.0)
    most = :math.sqrt(2 * settings.reel_acceleration * room)
    Rope.wind(before, wanted, settings.reel_acceleration * dt, most)
  end

  # How fast the player lets out rope, in blocks per second.
  defp let_out(%{input: %{sneaking: true, reeling: false}, settings: settings}),
    do: settings.let_out

  defp let_out(_turn), do: 0.0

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
        mode: :swing,
        carried: true
      )
    else
      turn
    end
  end

  # What the last step left of the velocity. A reel that presses the creature against terrain moves it
  # only by its pull. Otherwise it would slide past the closest place, back, and past it again.
  defp velocity(%{motion: motion, creature: creature, state: %{rope: reeled}}, rope) do
    velocity =
      if reeled.pressed,
        do: Rope.toward(rope, creature.position, motion.velocity),
        else: motion.velocity

    if reeled.slower > 0,
      do: Rope.brake(rope, creature.position, velocity, reeled.slower),
      else: velocity
  end

  # The velocity with what the player and the drag do to it in this step.
  defp pump(%{creature: %{position: from}, settings: settings, dt: dt} = turn, rope) do
    velocity = turn |> velocity(rope) |> scale(1 - settings.drag * dt)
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
    {x, z} = Vector.level(yaw, forward, right)
    scale({x, 0.0, z}, 1 / max(1.0, :math.sqrt(x * x + z * z)))
  end

  defp line(rope, %{settings: settings} = turn) do
    %Rope{
      center: center(rope, turn.creature),
      length: rope.length,
      rate: rope.rate,
      turned: settings.turned,
      spin: settings.spin,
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

      # On the ground the swing is over, and the creature lands as from any fall. A reel drags it on.
      turn.arrival.grounded and not pulls?(turn, rope) ->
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
  def settle(%{state: %{rope: %{locked: true} = rope}, contact: contact} = turn) do
    turn = put_in(turn.state.rope, taken(rope, contact, center(rope, turn.creature)))
    turn |> show() |> swung()
  end

  def settle(turn), do: Turn.stop(turn)

  defp swung(%{state: %{swing: {rope, swing}}, contact: contact, motion: motion} = turn) do
    if Turn.acting?(turn) do
      velocity = Rope.kept(rope, swing, contact.position, motion.velocity)
      # A creature right below or beside its hook hangs upright, however short the rope is.
      far = max(rope.length, elem(turn.creature.body.postures.stand, 0))
      part = part(rope.center, contact.position, far, turn.input.yaw)
      pose = if reels?(turn.input) or turn.state.rope.wind > 0, do: :reel, else: :swing
      turn |> Turn.move(velocity: velocity) |> Turn.stop() |> Turn.pose(pose, part: part)
    else
      turn
    end
  end

  defp swung(turn), do: Turn.stop(turn)

  # How far the hook is ahead of the creature the way it looks: 0 behind it, a half above it, 1 ahead.
  defp part({x, _, z}, {from_x, _, from_z}, length, yaw) do
    {ahead, _} = Vector.split(yaw, {x - from_x, z - from_z})
    (0.5 + ahead / max(length, @near) / 2) |> max(0.0) |> min(1.0)
  end

  # The creature got only as much more rope as it took. Otherwise it would fall into the rest. And where
  # terrain stopped it, the reel took in only as much as it came closer.
  defp taken(rope, contact, center) do
    far = Rope.distance(contact.position, center)
    against = contact.blocked != {false, false, false} and far > rope.length + @near
    length = far |> max(rope.least) |> min(rope.most)
    %{rope | length: length, pressed: rope.wind > 0 and against}
  end

  defp between?(value, a, b), do: value >= min(a, b) - @near and value <= max(a, b) + @near

  defp show(%{state: %{waiting: %{place: place}}, settings: settings} = turn) do
    shown = if place, do: %{place: place}, else: %{}
    Turn.show(turn, :rope, Map.merge(shown, %{state: :waiting, range: settings.range}))
  end

  defp show(%{state: %{rope: nil}, settings: settings} = turn),
    do: Turn.show(turn, :rope, state: :ready, range: settings.range)

  defp show(%{state: %{rope: %{state: :flying} = rope}, settings: settings} = turn),
    do: Turn.show(turn, :rope, Map.merge(rope, %{speed: settings.speed, range: settings.range}))

  defp show(%{state: %{rope: rope}, settings: settings} = turn) do
    shown = Map.take(rope, [:state, :hook, :way, :length])
    Turn.show(turn, :rope, Map.put(shown, :range, settings.range))
  end

  defp eyes(%{creature: %{position: {x, y, z}, eye_height: eyes}}), do: {x, y + eyes, z}

  # The look can go on between the press and the step.
  defp aimed(%{hook_yaw: yaw, hook_pitch: pitch} = input),
    do: Vector.look(yaw || input.yaw, pitch || input.pitch)
end
