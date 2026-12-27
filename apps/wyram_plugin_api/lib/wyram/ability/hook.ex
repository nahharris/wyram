defmodule Wyram.Ability.Hook do
  @moduledoc """
  A grappling hook on a rope, worn as a gadget. One key shoots it, lets go of it and reels it in.

  The hook flies from the eyes along the look, in a straight line at `speed` blocks per second. It
  holds on to the first solid block it meets within `range` blocks of the eyes, unless the block
  refuses hooks; see `Wyram.Capability.Surface`. The rope passes through terrain. A creature never has two
  hooks.

  ## Its key

  `gadget_request` in the input counts the presses of its key, and `gadget` says whether that is down.

  - Without a hook out a press shoots at once, however long it gets.
  - With a hook out, in the air or on a block, a press that ends within `hold` seconds was a tap and lets go.
  - Any press that lasts longer reels in for as long as it is held; see below. If the hook is still on its
    way, that begins when it holds.

  A menu or a pause in packets ends a press that is still down. Then it neither lets go nor reels.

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
  - A tap lets go, and the creature flies on with its speed. A new press of jump lets go too, and adds `kick`
    blocks per second upward.
  - Within `late` seconds after leaving the ground a press of jump is still a jump. Give this the same
    value as the `late` of `Wyram.Ability.Jump`.
  - `turned` is the part of a fall that a rope turns sideways when it gets tight, and `drag` the part
    of its speed that a swing loses in a second.

  On the ground, and during the action of another ability, the rope follows again.

  ## Reeling

  Holding its key pulls the creature to the hook, `reel` blocks per second, from the ground as well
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

  - `state` is `:ready` without a hook in the air, and then `:flying` or `:attached`.
  - `range` is how far a hook would go.
  - `hook` is where the tip of the hook is, and `way` the direction in which it flew there.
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
      hold: {0.2, {:number, 0.02, 5.0}}
    ],
    # Presses from before it was put on aren't for it.
    drawn: %{request: nil},
    # `rope` is nil, or a map with the `state` and the fields that are shown. An attached one also has
    # the `cell` and the `block` that it holds on to, and says whether its length is `locked`. `wind` is
    # how fast the reel turns, and `pressed` whether it pulled the creature against terrain.
    # `key` belongs to a press of the hook's key that is still down: the `time` it has been held, whether it
    # `reels` by now, and whether it `lets_go` if it ends before that. `held` tells a new press of
    # jump from a held one, and `press` whose this one is. `air` is how long the creature has been in the
    # air on its own, and `swings` whether the rope has carried it since. `swing` is what the rope does in
    # this step, as `{rope, swing}`.
    state: %{
      request: 0,
      key: nil,
      rope: nil,
      held: false,
      press: nil,
      air: 0.0,
      swings: false,
      swing: nil
    }

  import Wyram.Ability.Vector, only: [add: 2, dot: 2, scale: 2, sub: 2]
  alias Wyram.Ability.{Rope, Vector}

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
    {rope, _key, _shot} = key(turn)
    follows(rope, turn)
  end

  # A connecting arm can retract without the block in the cell changing.
  # Look just inside the face from the hook toward the center of its cell.
  defp follows(%{state: :attached, connecting: true} = rope, turn) do
    {x, y, z} = rope.cell
    inward = sub({x + 0.5, y + 0.5, z + 0.5}, rope.hook)
    %{anchor: Query.ray(turn, scale(inward, @near), from: rope.hook)}
  end

  defp follows(%{state: :attached, cell: cell}, turn), do: %{anchor: Query.block(turn, cell)}
  defp follows(%{state: :flying} = rope, turn), do: fly(turn, rope)
  defp follows(nil, _turn), do: %{}

  defp fly(turn, rope), do: %{flight: Query.ray(turn, flight(turn, rope), from: rope.hook)}

  @impl true
  def update(turn) do
    {rope, key, shot} = key(turn)
    turn = put_in(turn.state.key, key)
    turn = if shot, do: Turn.pose(turn, :shoot, seconds: @shot), else: turn
    rope = follow(rope, turn)
    free = free?(turn, rope)
    carry(turn, measure(rope, turn, free), free)
  end

  # The hook after what its key does in this step, the press that is still down, and whether the hook is new.
  defp key(%{state: %{rope: rope, key: key}} = turn) do
    presses = presses(turn)

    cond do
      # The player has no say over the key now. A release then is none of theirs.
      turn.input.cancel_actions or turn.creature.unavailable -> {rope, nil, false}
      presses > 0 -> begun(turn, presses)
      key == nil -> {rope, nil, false}
      true -> goes_on(turn, key)
    end
  end

  defp begun(%{state: state, input: %{gadget: held}} = turn, presses) do
    rope = if not tapped?(state.key), do: state.rope
    key = if held, do: %{time: 0.0, reels: false, lets_go: false}

    case means(presses, rope != nil, held) do
      :shoot -> {shot(turn), key, true}
      # The tap before this press shot the hook that it holds on to.
      :grip when presses > 1 -> {shot(turn), %{key | lets_go: true}, true}
      :grip -> {rope, %{key | lets_go: true}, false}
      :let_go -> {nil, nil, false}
    end
  end

  # Another press shows that the one before has ended, even when no step saw its release.
  defp tapped?(nil), do: false
  defp tapped?(key), do: key.lets_go and not key.reels

  defp goes_on(%{state: %{rope: rope}, input: %{gadget: held}}, %{reels: true} = key),
    do: {rope, if(held, do: key), false}

  defp goes_on(%{state: %{rope: rope}, input: %{gadget: held}} = turn, key) do
    time = key.time + turn.dt

    case wait(held, time, turn.settings.hold) do
      :tap -> {if(not key.lets_go, do: rope), nil, false}
      :wait -> {rope, %{key | time: time}, false}
      :hold -> {rope, %{key | time: time, reels: true}, false}
    end
  end

  # Whether the rope still carries the creature, and what a press of jump means then.
  defp carry(%{input: input, state: state, creature: creature} = turn, rope, free) do
    air = air(turn, free)
    swings = state.swings and free and match?(%{state: :attached}, rope)

    press =
      if pressed?(turn), do: press(swings and not creature.grounded, air, turn.settings.late)

    state = %{
      request: input.gadget_request |> max(state.request || 0),
      key: state.key,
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
  defp pulls?(%{creature: creature, settings: settings} = turn, %{state: :attached} = rope) do
    reels?(turn) and
      Rope.distance(creature.position, center(rope, creature)) > settings.least + @near
  end

  defp pulls?(_turn, _rope), do: false

  defp reels?(%{input: input} = turn),
    do: reeling?(turn) and not input.sneaking and not input.cancel_actions

  defp reeling?(%{state: %{key: key}}), do: key != nil and key.reels

  # A hook that leaves the eyes along the look of the press.
  defp shot(turn), do: %{state: :flying, hook: eyes(turn), way: aimed(turn.input)}
  defp presses(turn), do: presses(turn.input.gadget_request, turn.state.request)

  @doc false
  # How many presses are new. The client counts them all, so none is lost between two steps. Without a count
  # from before none is.
  @spec presses(non_neg_integer(), non_neg_integer() | nil) :: non_neg_integer()
  def presses(_count, nil), do: 0
  def presses(count, seen), do: max(count - seen, 0)

  @doc false
  # Whether a hook is out after this many taps, when `out` says whether one was before. Each tap shoots one
  # or lets go of it.
  @spec out?(non_neg_integer(), boolean()) :: boolean()
  def out?(taps, out), do: if(rem(taps, 2) == 0, do: out, else: not out)

  @doc false
  # What the last of the new presses does in its step. The ones before it were taps. Without a hook out it
  # shoots. Otherwise it keeps hold of it while the key is `held`, because it may become a reel.
  @spec means(pos_integer(), boolean(), boolean()) :: :shoot | :grip | :let_go
  def means(presses, out, held) do
    cond do
      not out?(presses - 1, out) -> :shoot
      held -> :grip
      true -> :let_go
    end
  end

  @doc false
  # What a press has become after `time` seconds.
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
    from = if reels?(turn) or rope.wind > 0, do: min(from, far), else: from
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
  defp wind(%{settings: settings, dt: dt} = turn, before, length) do
    wanted = if reels?(turn), do: settings.reel, else: 0.0
    room = max(length - settings.least, 0.0)
    most = :math.sqrt(2 * settings.reel_acceleration * room)
    Rope.wind(before, wanted, settings.reel_acceleration * dt, most)
  end

  # How fast the player lets out rope, in blocks per second.
  defp let_out(%{input: %{sneaking: true}, settings: settings} = turn),
    do: if(reeling?(turn), do: 0.0, else: settings.let_out)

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
      pose = if reels?(turn) or turn.state.rope.wind > 0, do: :reel, else: :swing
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
  defp aimed(%{gadget_yaw: yaw, gadget_pitch: pitch} = input),
    do: Vector.look(yaw || input.yaw, pitch || input.pitch)
end
