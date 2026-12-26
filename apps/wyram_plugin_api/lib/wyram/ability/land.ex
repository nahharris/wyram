defmodule Wyram.Ability.Land do
  @moduledoc """
  Heavy and rolling landings after a long fall.

  Only the speed of the impact counts, in blocks per second, so it works with every gravity. A
  creature with the standard body hits the ground at 20.8 after 6 blocks, and at 40 after 22 or more.

  - Below `heavy` nothing happens. `Wyram.Ability.Walk` shows such a light landing.
  - From `heavy` on, a landing costs speed. The creature keeps the part `kept` of its speed at
    `heavy`, evenly less for harder impacts, and `kept_least` from `hardest` on. It costs nothing
    else: the creature can run, jump, roll or slide in the very next step.
  - A roll pressed up to `early` seconds before such an impact turns it into a rolling landing.
    That keeps all the speed for `duration` seconds and at least `rolling_speed`. It goes where the
    creature flew, or where it wants to go or looks if it fell straight down. A new press of jump
    leaps out of it.

  A jump pressed early also leaps off a heavy landing, and a held slide goes on after one. Both
  start with the speed that is left. Only a roll saves it.

  In Survival a downward landing costs a linear fraction of full health between
  `safe_speed` and `lethal_speed`. Only a rolling landing subtracts `roll_relief`
  from that speed. A button press alone grants no relief.

  ## Poses

  `:heavy_landing` shows for `heavy_duration` seconds, or shorter when the creature goes on. The
  names for a roll say which way it goes, as the creature sees it: `:rolling_landing` forward,
  `:rolling_landing_back`, `:rolling_landing_left` and `:rolling_landing_right`.

  ## Taking a landing over

  An ability listed earlier can have a landing for itself, such as a bounce or a dive into water.
  It gives the motion a cue or a speed up or down in `settle/1`, or starts an action there. Then
  this ability leaves the landing alone.

  List it after `Wyram.Ability.Jump`, so that a jump can leap off a landing at once, and before
  the abilities that walk.
  """
  use Wyram.Ability,
    after: [Wyram.Ability.Jump],
    before: [Wyram.Ability.Walk],
    settings: [
      safe_speed: {27.0, {:number, 0.0, 100.0}},
      lethal_speed: {40.0, {:number, 0.01, 100.0}},
      roll_relief: {8.0, {:number, 0.0, 100.0}},
      heavy: {20.5, {:number, 0.01, 100.0}},
      hardest: {40.0, {:number, 0.01, 100.0}},
      kept: {0.6, {:number, 0.0, 1.0}},
      kept_least: {0.2, {:number, 0.0, 1.0}},
      heavy_duration: {0.5, {:number, 0.1, 3.0}},
      early: {0.2, {:number, 0.0, 0.5}},
      duration: {0.4, {:number, 0.1, 3.0}},
      rolling_speed: {5.0, {:number, 0.01, 100.0}}
    ],
    # `rolling` and `jumping` say whether the button is held, `early` how long the last press of
    # roll still counts. `velocity` is that of a rolling landing, and `begun` says whether its
    # action has started. `heavy` is how long the pose of a heavy landing lasts already.
    state: %{rolling: false, jumping: false, early: 0.0, velocity: nil, begun: false, heavy: nil}

  alias Wyram.Ability.{Side, Vector}

  # How long a heavy landing shows when the creature goes on, in seconds. Longer than this the
  # legs would visibly drag.
  @going 0.2
  # Slower than this a creature falls straight down.
  @straight 1.0
  # Less time than this is only a rounding error.
  @moment 1.0e-9
  @rolls %{
    forward: :rolling_landing,
    back: :rolling_landing_back,
    left: :rolling_landing_left,
    right: :rolling_landing_right
  }

  @impl true
  def check(%{safe_speed: safe, lethal_speed: lethal}) when safe >= lethal,
    do: {:error, "lethal_speed must exceed safe_speed"}

  def check(%{hardest: hardest, heavy: heavy}) when hardest <= heavy,
    do: {:error, "hardest must be more than heavy (#{heavy}), got #{hardest}"}

  def check(%{kept: kept, kept_least: least}) when least > kept,
    do: {:error, "kept_least must be at most kept (#{kept}), got #{least}"}

  def check(_), do: :ok

  @impl true
  def update(%{state: state, input: input} = turn) do
    pressed = input.rolling and not state.rolling and not turn.creature.grounded
    early = if pressed, do: turn.settings.early, else: max(0.0, state.early - turn.dt)
    leaps = input.jump and not state.jumping
    state = %{state | rolling: input.rolling, jumping: input.jump, early: early}
    turn = %{turn | state: state}

    cond do
      not Turn.acting?(turn) -> turn
      leaps -> Turn.stop(turn)
      true -> Turn.posture(turn, :prone)
    end
  end

  # The roll begins in the step after the landing. A jump that leaves the ground there still does.
  @impl true
  def move(%{state: %{velocity: nil}} = turn), do: turn

  def move(%{state: %{velocity: {x, z}}, motion: %{velocity: {_, up, _}}} = turn) do
    cond do
      Turn.acting?(turn) -> Turn.move(turn, velocity: {x, up, z}, mode: :roll)
      up > 0 or turn.state.begun or turn.input.cancel_actions -> turn
      true -> turn |> roll() |> Turn.move(velocity: {x, up, z}, mode: :roll)
    end
  end

  defp roll(%{state: %{velocity: velocity}} = turn) do
    side = Side.of(velocity, turn.input.yaw)

    %{turn | state: %{turn.state | begun: true}}
    |> Turn.start(:roll, duration: turn.settings.duration, local_direction: side)
  end

  # Over an edge the roll is over at once, which leaves a late jump possible.
  @impl true
  def arrive(%{arrival: %{grounded: true}} = turn), do: turn
  def arrive(turn), do: Turn.stop(turn)

  @impl true
  def settle(%{contact: %{landed: true}} = turn), do: turn |> clear() |> land()

  def settle(%{state: %{velocity: {_, _}}} = turn),
    do: if(Turn.acting?(turn) and rolls_on?(turn), do: turn, else: turn |> clear() |> Turn.stop())

  def settle(%{state: %{heavy: nil}} = turn), do: turn

  def settle(%{state: %{heavy: heavy} = state, input: input} = turn) do
    heavy = heavy + turn.dt
    goes = input.forward != 0 or input.right != 0

    longest =
      if goes, do: min(@going, turn.settings.heavy_duration), else: turn.settings.heavy_duration

    shows = turn.contact.grounded and turn.action == nil and not input.cancel_actions

    if shows and heavy < longest - @moment,
      do: %{turn | state: %{state | heavy: heavy}},
      else: clear(turn)
  end

  defp rolls_on?(%{contact: %{blocked: {hit_x, _, hit_z}, grounded: grounded}} = turn),
    do:
      grounded and not hit_x and not hit_z and
        turn.action.elapsed < turn.settings.duration - @moment

  # Forgets a landing and what it shows.
  defp clear(%{state: %{velocity: nil, heavy: nil}} = turn), do: turn
  defp clear(turn), do: Turn.pose(%{turn | state: %{turn.state | velocity: nil, heavy: nil}}, nil)

  @doc "Fraction of full health lost on this landing. A roll is decided before its action starts."
  def harm(%{contact: %{landed: true, impact: {_, y, _}}, abilities: abilities}) when y < 0 do
    case Enum.find(abilities, &(&1.ability == __MODULE__)) do
      nil ->
        0.0

      %{settings: s, state: state} ->
        relief = if state.velocity != nil and not state.begun, do: s.roll_relief, else: 0.0
        min(1.0, max(0.0, (-y - relief - s.safe_speed) / (s.lethal_speed - s.safe_speed)))
    end
  end

  def harm(_), do: 0.0

  defp land(%{contact: %{impact: {_, fall, _}}, settings: settings} = turn) do
    cond do
      -fall < settings.heavy or taken?(turn) or turn.input.cancel_actions -> turn
      turn.state.early > @moment -> land_rolling(turn)
      true -> land_heavily(turn, -fall)
    end
  end

  # An ability listed earlier has this landing.
  defp taken?(%{action: action, motion: %{cue: cue, velocity: {_, up, _}}}),
    do: action != nil or cue != nil or up != 0

  defp land_rolling(%{settings: settings, input: input} = turn) do
    {x, _, z} = turn.motion.velocity
    velocity = way({x, z}, :math.sqrt(x * x + z * z), settings.rolling_speed, input)

    %{turn | state: %{turn.state | velocity: velocity, begun: false, early: 0.0}}
    |> Turn.pose(@rolls[Side.of(velocity, input.yaw)], seconds: settings.duration)
  end

  defp way({x, z}, speed, least, _input) when speed >= @straight do
    faster = max(1.0, least / speed)
    {x * faster, z * faster}
  end

  defp way(_velocity, _speed, least, %{forward: forward, right: right, yaw: yaw}) do
    pushed = :math.sqrt(forward * forward + right * right)
    {forward, right} = if pushed == 0, do: {1, 0}, else: {forward / pushed, right / pushed}
    {x, z} = Vector.level(yaw, forward, right)
    {x * least, z * least}
  end

  defp land_heavily(%{settings: settings} = turn, impact) do
    {x, y, z} = turn.motion.velocity
    harder = min(1.0, (impact - settings.heavy) / (settings.hardest - settings.heavy))
    kept = settings.kept + (settings.kept_least - settings.kept) * harder

    %{turn | state: %{turn.state | heavy: 0.0}}
    |> Turn.move(velocity: {x * kept, y, z * kept}, cue: {:landing, @going})
    |> Turn.pose(:heavy_landing, seconds: settings.heavy_duration)
  end
end
