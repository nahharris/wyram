defmodule Wyram.Ability.Hook do
  @moduledoc """
  A grappling hook on a rope. A new `hook_request` in the input shoots it, and the next one lets it go.

  The hook flies from the eyes along the look, in a straight line at `speed` blocks per second. It
  holds on to the first solid block it meets within `range` blocks of the eyes, unless the block
  refuses hooks; see `Wyram.Capability.Surface`. The rope passes through terrain.

  The hook alone does nothing to the creature, which walks, jumps and climbs as before, and it is not an
  action. The rope follows it up to a length of `range` blocks, measured from the chest. Then it holds
  the creature back, whatever that does, but never pulls it. A hook lets go when its block breaks or
  becomes another one, and when the terrain there isn't loaded.

  ## For presentation

  It shows `:rope` with these fields:

  - `state` is `:ready` without a hook in the air, and then `:flying` or `:attached`.
  - `range`, while it is ready, is how far a hook would go.
  - `hook` is where the tip of the hook is, and `way` the direction in which it flew there.
  - `speed`, while it flies, is in blocks per second.
  - `length`, while it is attached, is how much rope the creature has.

  A shot asks for the pose `:shoot`. List the ability early, right after `Wyram.Ability.Fly`
  and `Wyram.Ability.Bounce`, so that others don't hide that pose.
  """
  # The rope must hold during a roll or a climb too.
  use Wyram.Ability,
    guard: true,
    settings: [
      range: {32.0, {:number, 1.0, 48.0}},
      speed: {60.0, {:number, 1.0, 400.0}}
    ],
    # `rope` is nil, or a map with the `state` and the fields that are shown. An attached one also has
    # the `cell` and the `block` that it holds on to.
    state: %{request: 0, rope: nil}

  # How long the pose of a shot takes, in seconds.
  @shot 0.35
  # Where the rope ends on the creature, as a part of its standing height.
  @chest 0.7
  # Less than any length that matters, for sums that should be exact.
  @near 1.0e-6

  @impl true
  def queries(turn) do
    case rope(turn) do
      nil -> %{}
      %{state: :attached, cell: cell} -> %{anchor: Query.block(turn, cell)}
      %{state: :flying} = rope -> %{flight: Query.ray(turn, flight(turn, rope), from: rope.hook)}
    end
  end

  @impl true
  def update(%{input: input, state: state} = turn) do
    rope = turn |> rope() |> follow(turn)
    state = %{request: max(state.request, input.hook_request), rope: rope}
    turn = if shoots?(turn), do: Turn.pose(turn, :shoot, seconds: @shot), else: turn
    show(%{turn | state: state})
  end

  # The rope as the presses of this step leave it. Each press shoots or lets go, so of several in one
  # step only the last one matters.
  defp rope(%{state: %{rope: rope}} = turn) do
    cond do
      presses(turn) == 0 -> rope
      shoots?(turn) -> %{state: :flying, hook: eyes(turn), way: look(turn.input)}
      true -> nil
    end
  end

  defp shoots?(%{state: %{rope: rope}, input: input, creature: creature} = turn) do
    presses = presses(turn)
    out = if rope, do: 1, else: 0

    presses > 0 and rem(presses + out, 2) == 1 and not input.cancel_actions and
      not creature.unavailable
  end

  defp presses(turn), do: max(0, turn.input.hook_request - turn.state.request)

  # How far the hook flies in this step. It never gets further from the eyes than the range.
  defp flight(%{settings: settings, dt: dt} = turn, rope) do
    room = settings.range - distance(rope.hook, eyes(turn))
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
          cell: ray.cell,
          block: ray.touch.block
        }

      ray.touch != nil or distance(ray.position, eyes(turn)) > settings.range - @near ->
        nil

      true ->
        %{rope | hook: ray.position}
    end
  end

  @impl true
  def arrive(%{state: %{rope: %{state: :attached} = rope}, creature: creature} = turn) do
    center = center(rope, creature)
    # A creature that is further away already may stay there.
    tight = distance(creature.position, center)
    length = if tight > rope.length + @near, do: tight, else: rope.length

    if distance(turn.arrival.position, center) <= length + @near,
      do: turn,
      else: hold(turn, center, length)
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

  # The engine keeps the speed that gravity gives in the second half of a step. A creature that hangs on
  # the rope doesn't have it.
  @impl true
  def settle(%{state: %{rope: %{state: :attached} = rope}, creature: creature} = turn) do
    {x, y, z} = turn.motion.velocity
    hangs = distance(creature.position, center(rope, creature)) > rope.length - 2 * @near

    if hangs and y < 0 and not creature.grounded,
      do: Turn.move(turn, velocity: {x, min(0.0, y + creature.body.gravity * turn.dt / 2), z}),
      else: turn
  end

  def settle(turn), do: turn

  defp between?(value, a, b), do: value >= min(a, b) - @near and value <= max(a, b) + @near

  defp show(%{state: %{rope: nil}, settings: settings} = turn),
    do: Turn.show(turn, :rope, state: :ready, range: settings.range)

  defp show(%{state: %{rope: %{state: :flying} = rope}, settings: settings} = turn),
    do: Turn.show(turn, :rope, Map.put(rope, :speed, settings.speed))

  defp show(%{state: %{rope: rope}} = turn),
    do: Turn.show(turn, :rope, Map.take(rope, [:state, :hook, :way, :length]))

  defp eyes(%{creature: %{position: {x, y, z}, eye_height: eyes}}), do: {x, y + eyes, z}

  defp look(%{yaw: yaw, pitch: pitch}) do
    level = :math.cos(pitch)
    {:math.sin(yaw) * level, :math.sin(pitch), -:math.cos(yaw) * level}
  end

  defp scale({x, y, z}, by), do: {x * by, y * by, z * by}

  defp distance({x, y, z}, {a, b, c}),
    do: :math.sqrt((x - a) * (x - a) + (y - b) * (y - b) + (z - c) * (z - c))
end
