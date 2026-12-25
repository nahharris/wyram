defmodule Wyram.Ability.Bounce do
  @moduledoc """
  Being thrown back by a side of a block that has bounciness, such as the top of a trampoline.

  A side gives back the part of the impact speed that its bounciness says, straight away from it.
  Floors, walls and ceilings all do. The speed along the side stays, so a creature that flies over
  bouncy ground keeps going. Every bounce is lower than the one before. One that would be slower
  than `least` doesn't happen, so the creature comes to rest and can stand and walk there.

  Pressing jump at the contact adds `boost` to a bounce off a floor or a wall. The press counts up to
  `early` seconds before the contact and `late` seconds after it, and leads to the same height either
  way. It takes a new press in the air: one on the ground is a jump. Boosts lift a creature to
  `highest` and no further. A faster impact than that still gives back a little less than it brought.
  A wall never throws up, so two bouncy walls are no way to climb.

  Sneaking at the contact cancels the bounce. Then it is an ordinary landing or an ordinary wall.

  Speeds are in blocks per second and times in seconds. The limits of the body count here too.

  ## With other abilities

  The motion gets the cue `:bounce`, so `Wyram.Ability.Land` leaves the landing alone. List this
  ability before `Land` and `Walk`. It also ends the action of an ability listed later, so a roll
  into a bouncy wall comes back. List it after the ones that should go on, like `Wyram.Ability.Fly`.
  """
  use Wyram.Ability,
    before: [Wyram.Ability.Hook, Wyram.Ability.Land, Wyram.Ability.Walk],
    settings: [
      least: {4.0, {:number, 0.01, 100.0}},
      boost: {7.0, {:number, 0.0, 100.0}},
      highest: {20.0, {:number, 0.01, 100.0}},
      late: {0.1, {:number, 0.0, 0.5}},
      early: {0.1, {:number, 0.0, 0.5}}
    ],
    # `from` is the height and the speed upward before the step. `early` is how long the last press
    # of jump waits for a contact. `last` is the bounce that a press can still boost, for `late`
    # seconds, and `push` says that one does so in this step.
    state: %{from: {0.0, 0.0}, held: false, early: 0.0, last: nil, late: 0.0, push: false}

  # The part of its impact that a boosted bounce above `highest` gives back.
  @kept 0.95
  # How long the bounce shows.
  @shown 0.2
  # Less time than this is only a rounding error.
  @moment 1.0e-9

  @impl true
  def update(%{creature: creature, input: input} = turn) do
    %{state: state} = turn = Turn.stop(turn)
    {_, y, _} = creature.position
    {_, up, _} = creature.velocity
    pressed = input.jump and not state.held and not creature.grounded

    # Another action ends the chance to boost the last bounce.
    late = if turn.action == nil, do: state.late, else: 0.0
    push = pressed and late > @moment and leaves?(state.last, creature)
    late = if push, do: 0.0, else: max(0.0, late - turn.dt)
    early = if pressed, do: turn.settings.early, else: max(0.0, state.early - turn.dt)
    early = if push, do: 0.0, else: early
    state = %{state | from: {y, up}, held: input.jump, push: push, early: early, late: late}
    %{turn | state: state}
  end

  # Whether the creature still moves the way the bounce sent it.
  defp leaves?(%{axis: axis, away: away}, %{velocity: velocity}),
    do: elem(velocity, axis) * away > 0

  @impl true
  def move(%{state: %{push: true, last: last}, motion: %{velocity: velocity}} = turn) do
    now = abs(elem(velocity, last.axis))

    speed =
      if last.axis == 1,
        # Gravity took some already. This leads to the same height as a boost at the contact.
        do: :math.sqrt(now * now + last.boosted * last.boosted - last.plain * last.plain),
        else: now + last.boosted - last.plain

    Turn.move(turn, velocity: put_elem(velocity, last.axis, speed * last.away))
  end

  def move(turn), do: turn

  @impl true
  def settle(%{input: %{sneaking: true}} = turn), do: turn

  def settle(turn) do
    case bounces(turn) do
      [] -> turn
      bounces -> bounce(turn, bounces)
    end
  end

  defp bounce(turn, bounces) do
    first = bounces |> Enum.filter(& &1.boosted) |> Enum.max_by(&rank/1, fn -> nil end)
    boosts = first != nil and turn.state.early > @moment
    late = if first == nil or boosts, do: 0.0, else: turn.settings.late
    early = if boosts, do: 0.0, else: turn.state.early

    velocity =
      Enum.reduce(bounces, turn.motion.velocity, fn bounce, velocity ->
        speed = if boosts and bounce == first, do: bounce.boosted, else: bounce.plain
        put_elem(velocity, bounce.axis, speed * bounce.away)
      end)

    turn = %{turn | state: %{turn.state | last: first, late: late, early: early}}
    turn = if turn.action == nil, do: turn, else: Turn.start(turn, :bounce)
    Turn.move(turn, velocity: velocity, cue: {:bounce, @shown})
  end

  # A jump pushes off the floor, or else off the wall that was hit harder.
  defp rank(%{axis: 1}), do: {1, 0.0}
  defp rank(%{plain: plain}), do: {0, plain}

  # What each side that was hit does. `away` is the way it throws, and `boosted` is nil where a jump
  # doesn't help.
  defp bounces(%{contact: %{touched: touched, impact: impact}, settings: settings} = turn) do
    for axis <- 0..2,
        %{bounciness: bounciness} when bounciness > 0 <- [elem(touched, axis)],
        speed = speed(axis, impact, turn),
        plain = min(speed * bounciness, turn.creature.body.max_speed),
        plain >= settings.least do
      away = if elem(impact, axis) > 0, do: -1, else: 1
      boosted = if axis != 1 or away == 1, do: boosted(plain, speed, turn)
      %{axis: axis, away: away, plain: plain, boosted: boosted}
    end
  end

  defp boosted(plain, impact, %{settings: settings, creature: %{body: body}}) do
    most = settings.highest |> max(impact * @kept) |> min(body.max_speed)
    (plain + settings.boost) |> min(most) |> max(plain)
  end

  # How fast the creature hit the side. The impact of a fall is the speed at the end of the step,
  # which is more than it had at the ground. Bounces would then depend on where in a step they come,
  # and might never end.
  defp speed(1, {_, impact, _}, %{contact: contact, state: %{from: {from, up}}} = turn)
       when impact < 0 do
    {_, y, _} = contact.position
    min(-impact, :math.sqrt(up * up + 2 * turn.creature.body.gravity * max(0.0, from - y)))
  end

  defp speed(axis, impact, _turn), do: abs(elem(impact, axis))
end
