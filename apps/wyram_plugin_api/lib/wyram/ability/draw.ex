defmodule Wyram.Ability.Draw do
  @moduledoc """
  Draws while `kicking` in the input is held, and shoots on release: a bow, or an arm that winds up to throw.
  It aims meanwhile, so it only walks slowly.

  - `seconds` is how long a full draw takes. `least_speed` and `least_harm` are those of a shot without any
    draw, and `speed` and `harm` those of a full one, as in a `Wyram.Entity.Shot`. In between both grow
    evenly, so a longer draw never gives a worse shot.
  - `push` and `lift` are those of a full shot.
  - `pace` is how fast the creature walks while it draws, in blocks per second. Whoever sneaks isn't slowed
    further. It counts on the ground only, as in `Wyram.Ability.Walk`.
  - `cooldown` is the time between two shots, in seconds. A draw that begins earlier waits for it.
  - `thrown` says that the weapon itself flies. The hand is then empty until the cooldown is over.
  - `swing` is for how many seconds the arm comes forward before the shot leaves it, for a throw. It is shorter
    than the `cooldown`. The key came up already, so the shot leaves whatever the creature does meanwhile,
    along its look at that moment.
  - `run_speed` and `after_roll` tell the movements apart, as in `Wyram.Ability.Kick`.

  Letting go of the controls, as for a menu, or grabbing an edge drops the draw without a shot. A roll drops it
  too, and with the key still held a new one begins at its end.

  The movement changes only the pose. It names `:draw`, `:draw_run`, `:draw_air`, `:draw_slide`, `:draw_crawl`,
  `:draw_roll` and `:draw_rope` for a draw, and the same with `release` for the shot. Each has a mirrored one with `_left`
  at the end, for a main hand on the left. They show also during the action of another ability.

  It shows `:draw` with `part`, how much of a full draw that is, `away`, whether the hand is empty, and `pulls`,
  whether the other hand is at the string of the weapon.
  """
  alias Wyram.Ability.Blow
  alias Wyram.Entity.Shot

  use Wyram.Ability,
    gesture: true,
    settings: [
      seconds: {1.0, {:number, 0.02, 10.0}},
      least_speed: {10.0, {:number, 1.0, 100.0}},
      speed: {30.0, {:number, 1.0, 100.0}},
      least_harm: {0.1, {:number, 0.0, 10.0}},
      harm: {0.3, {:number, 0.0, 10.0}},
      push: {3.0, {:number, 0.0, 100.0}},
      lift: {0.0, {:number, -100.0, 100.0}},
      pace: {2.0, {:number, 0.01, 100.0}},
      cooldown: {0.5, {:number, 0.02, 10.0}},
      thrown: {false, :boolean},
      swing: {0.0, {:number, 0.0, 1.0}},
      run_speed: {7.0, {:number, 0.01, 100.0}},
      after_roll: {1.0, {:number, 0.0, 10.0}}
    ],
    # `drawn` is for how long it has been drawn, or nil. `waits` is a key during a roll or the cooldown, and
    # `away` says that the weapon flew.
    # `leaves` is the shot that the arm still swings with and for how long, or nil.
    state: %{
      since: 60.0,
      rolled: 60.0,
      held: false,
      waits: false,
      drawn: nil,
      away: false,
      leaves: nil
    },
    # Whoever changes weapons waits out the cooldown, and a key that is down has to come up first.
    drawn: %{since: 0.0, held: true}

  @draws %{
    stand: {:draw, :draw_left},
    run: {:draw_run, :draw_run_left},
    air: {:draw_air, :draw_air_left},
    slide: {:draw_slide, :draw_slide_left},
    crawl: {:draw_crawl, :draw_crawl_left},
    roll: {:draw_roll, :draw_roll_left},
    rope: {:draw_rope, :draw_rope_left}
  }
  @releases %{
    stand: {:release, :release_left, 0.5},
    run: {:release_run, :release_run_left, 0.5},
    air: {:release_air, :release_air_left, 0.5},
    slide: {:release_slide, :release_slide_left, 0.5},
    crawl: {:release_crawl, :release_crawl_left, 0.5},
    roll: {:release_roll, :release_roll_left, 0.5},
    rope: {:release_rope, :release_rope_left, 0.5}
  }

  # Less time than this is only a rounding error.
  @moment 1.0e-9

  @impl true
  def check(settings) do
    cond do
      settings.least_speed > settings.speed or settings.least_harm > settings.harm ->
        {:error, "a full draw can't be slower or weaker than none"}

      settings.swing >= settings.cooldown ->
        {:error, "the swing of a throw is shorter than its cooldown"}

      true ->
        :ok
    end
  end

  @impl true
  def update(%{state: state, input: input} = turn) do
    pressed = (input.kicking and not state.held) or state.waits

    state = %{
      state
      | since: min(state.since + turn.dt, 60.0),
        rolled: Blow.rolled(turn, state.rolled),
        held: input.kicking,
        waits: false
    }

    turn = leave(%{turn | state: state})

    cond do
      Blow.rolls?(turn) -> drop(turn, wants?(turn, pressed))
      not Blow.free?(turn) -> drop(turn, false)
      state.drawn != nil -> go_on(turn)
      pressed -> begin(turn)
      true -> turn
    end
    |> publish()
  end

  @impl true
  def move(%{state: %{drawn: nil}} = turn), do: turn
  def move(turn), do: Blow.aim(turn)

  defp wants?(turn, pressed), do: turn.input.kicking and (pressed or turn.state.drawn != nil)

  defp begin(%{state: state, settings: settings} = turn) do
    if state.since < settings.cooldown,
      do: put_in(turn.state.waits, turn.input.kicking),
      else: pull(turn, 0.0)
  end

  defp drop(turn, waits), do: %{turn | state: %{turn.state | drawn: nil, waits: waits}}

  defp go_on(%{input: %{kicking: true}} = turn),
    do: pull(turn, min(turn.state.drawn + turn.dt, turn.settings.seconds))

  defp go_on(turn), do: release(turn)

  defp pull(turn, drawn) do
    {right, left} = @draws[movement(turn)]

    put_in(turn.state.drawn, drawn)
    |> Turn.pose(side(turn, right, left), part: drawn / turn.settings.seconds)
  end

  defp release(%{state: state, settings: settings} = turn) do
    part = state.drawn / settings.seconds
    {right, left, seconds} = @releases[movement(turn)]

    shot = %Shot{
      speed: grown(settings.least_speed, settings.speed, part),
      harm: grown(settings.least_harm, settings.harm, part),
      push: settings.push * part,
      lift: settings.lift * part
    }

    state = %{state | since: 0.0, drawn: nil, leaves: {shot, settings.swing}}

    shoot(%{turn | state: state})
    |> Turn.pose(side(turn, right, left), seconds: seconds)
  end

  defp leave(%{state: %{leaves: nil}} = turn), do: turn

  defp leave(%{state: %{leaves: {shot, left}}} = turn),
    do: shoot(put_in(turn.state.leaves, {shot, left - turn.dt}))

  # The shot leaves once the arm has come forward.
  defp shoot(%{state: %{leaves: {_, left}}} = turn) when left > @moment, do: turn

  defp shoot(%{state: %{leaves: {shot, _}} = state, settings: settings} = turn),
    do: Turn.shoot(%{turn | state: %{state | leaves: nil, away: settings.thrown}}, shot)

  @doc false
  # What a part of a draw gives. `verification/lean/Flights.lean` proves it.
  def grown(least, most, part), do: least + (most - least) * part

  defp publish(%{state: %{drawn: nil} = state, settings: settings} = turn) do
    if state.away and state.since < settings.cooldown,
      do: Turn.show(turn, :draw, part: 0.0, away: true, pulls: false),
      else: Turn.hide(turn)
  end

  defp publish(%{settings: settings} = turn) do
    part = turn.state.drawn / settings.seconds
    Turn.show(turn, :draw, part: part, away: false, pulls: not settings.thrown)
  end

  defp movement(turn), do: Blow.moving(turn, turn.state.rolled)
  defp side(turn, right, left), do: if(Blow.main(turn) == :left, do: left, else: right)
end
