defmodule Wyram.Ability.Jump do
  @moduledoc """
  A jump from the ground, once per press.

  `height` is how high a full jump goes, in blocks. Letting go on the way up makes it lower, and a
  short press gives a hop. `hop` is the height of the hop as a part of `height`.

  A press up to `late` seconds after going off an edge still counts, and so does one up to `early`
  seconds before landing. A jump or the action of another ability in the air ends both.

  The takeoff speed follows from the height and the gravity of the body, so a body without gravity
  can't jump. The `max_speed` of the body limits it.
  """
  use Wyram.Ability,
    settings: [
      height: {1.6, {:number, 0.01, 50.0}},
      hop: {0.7, {:number, 0.1, 1.0}},
      late: {0.1, {:number, 0.0, 0.5}},
      early: {0.1, {:number, 0.0, 0.5}}
    ],
    # `from` is the height a jump started at, for as long as it rises. `cut` is true from the
    # moment the player let go. `late` is how long a press still counts without ground, and `early`
    # how long the last press still waits for ground.
    state: %{held: false, launch: false, from: nil, cut: false, late: 0.0, early: 0.0}

  @takeoff 0.08
  # The most that letting go adds to gravity, as a factor. More than this feels like a ceiling.
  @brake 4.0
  # Less time than this is only a rounding error.
  @moment 1.0e-9

  @impl true
  def update(%{state: state, input: input, creature: creature} = turn) do
    pressed = input.jump and not state.held
    launch = launch?(turn, pressed) and creature.body.gravity > 0
    from = if rising?(turn), do: state.from
    cut = from != nil and (state.cut or not input.jump_held)
    late = if creature.grounded, do: state.late, else: max(0.0, state.late - turn.dt)
    state = %{state | held: input.jump, launch: launch, from: from, cut: cut, late: late}
    %{turn | state: %{state | early: if(launch, do: 0.0, else: early(turn, pressed))}}
  end

  defp launch?(%{input: %{cancel_actions: true}}, _pressed), do: false

  defp launch?(%{creature: %{grounded: true}} = turn, pressed),
    do: pressed or (turn.action == nil and turn.state.early > @moment)

  defp launch?(turn, pressed), do: pressed and late?(turn)

  defp early(%{action: nil, input: %{cancel_actions: false}} = turn, pressed),
    do: if(pressed, do: turn.settings.early, else: max(0.0, turn.state.early - turn.dt))

  defp early(_turn, _pressed), do: 0.0

  defp late?(%{action: action, state: state, creature: %{velocity: {_, up, _}}}),
    do: action == nil and up <= 0 and state.late > @moment

  defp rising?(%{action: action, creature: %{grounded: grounded, velocity: {_, up, _}}}),
    do: action == nil and not grounded and up > 0

  @impl true
  def move(%{state: %{launch: true} = state, creature: creature} = turn) do
    {x, _, z} = turn.motion.velocity
    {_, y, _} = creature.position
    speed = takeoff(creature.body.gravity, turn.settings.height)

    Turn.move(%{turn | state: %{state | from: y, cut: not turn.input.jump_held, late: 0.0}},
      velocity: {x, speed, z},
      cue: {:takeoff, @takeoff}
    )
  end

  def move(%{state: %{cut: true, from: from}, motion: motion, settings: settings} = turn) do
    {_, up, _} = motion.velocity
    {_, y, _} = turn.creature.position
    rest = settings.height * settings.hop - (y - from)
    Turn.move(turn, gravity: brake(motion.gravity, up, rest, turn.dt))
  end

  def move(turn), do: turn

  # The speed that leads up to a height.
  defp takeoff(gravity, height), do: :math.sqrt(2 * gravity * height)

  # The gravity that ends the way up after `rest` more blocks, without turning it into a fall.
  defp brake(gravity, up, rest, dt) do
    wanted = if rest > 0, do: up * up / (2 * rest), else: @brake * gravity
    wanted |> min(@brake * gravity) |> min(up / dt) |> max(gravity)
  end

  # An edge counts for whoever was on the ground there, but not after an action in the air.
  @impl true
  def settle(%{contact: %{grounded: true}} = turn),
    do: put_in(turn.state.late, turn.settings.late)

  def settle(%{action: nil} = turn), do: turn
  def settle(turn), do: put_in(turn.state.late, 0.0)
end
