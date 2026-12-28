defmodule Wyram.Ability.Load do
  @moduledoc """
  Loads while `kicking` in the input is held, and shoots on `punching`: a crossbow. While it
  loads and as long as it is loaded, the creature aims and only walks slowly.

  - `seconds` is how long loading takes. Letting go of the key before that loads nothing. Once it is loaded it
    stays loaded in every movement until the shot, and each load gives one shot.
  - `speed`, `harm`, `push` and `lift` are those of a shot, as in a `Wyram.Entity.Shot`.
  - `pace` is how fast the creature walks meanwhile, in blocks per second. Whoever sneaks isn't slowed further.
    It counts on the ground only, as in `Wyram.Ability.Walk`.
  - `recover` is the time from a shot to the begin of the next load, in seconds. A key that is held waits for it.
  - `run_speed` and `after_roll` tell the movements apart, as in `Wyram.Ability.Kick`.

  Letting go of the controls, as for a menu, grabbing an edge or a roll drops an unfinished load. With the key
  still held a new one begins afterwards. A click during a roll shoots at its end. Whoever puts the weapon away
  has to load it again.

  `blow` is a `Wyram.Ability.Punch` for a click without a load, or nil for none. A click gives the shot or the
  blow, never both, and while it loads neither. The blow names its own poses.

  The movement changes only the pose. It names `:load`, `:load_run`, `:load_air`, `:load_slide`, `:load_crawl`,
  `:load_roll` and `:load_rope` for loading, and the same with `release` for the shot. A loaded weapon points
  ahead: that is `:aim`, also at a run, `:aim_air`, `:aim_slide`, `:aim_crawl`, `:aim_roll` and `:aim_rope`. Each has
  a mirrored one with `_left` at the end, for a main hand on the left. They show also during the action of another ability.

  It shows `:draw` with `part`, how much of the load is done, and `pulls`, whether the other hand is at the
  string of the weapon. A `part` of 1 without `pulls` is a loaded weapon.
  """
  alias Wyram.Ability.{Blow, Punch}
  alias Wyram.Entity.Shot

  use Wyram.Ability,
    gesture: true,
    settings: [
      seconds: {1.5, {:number, 0.02, 10.0}},
      speed: {60.0, {:number, 1.0, 100.0}},
      harm: {0.5, {:number, 0.0, 10.0}},
      push: {5.0, {:number, 0.0, 100.0}},
      lift: {0.0, {:number, -100.0, 100.0}},
      pace: {2.0, {:number, 0.01, 100.0}},
      recover: {0.4, {:number, 0.0, 10.0}},
      blow: {nil, {:ability, Punch}},
      run_speed: {7.0, {:number, 0.01, 100.0}},
      after_roll: {1.0, {:number, 0.0, 10.0}}
    ],
    # `loaded` is for how long it was loaded so far. `tapped` is whether `punching` was down, and `taps` a click
    # that waits for the end of a roll. `strikes` says that the key went down for a blow, and `blow` is the state
    # of that ability.
    state: %{
      since: 60.0,
      rolled: 60.0,
      loaded: 0.0,
      tapped: false,
      taps: false,
      strikes: false,
      blow: nil
    },
    # Whoever changes weapons first gets it up, and a key that is down has to come up before it shoots.
    drawn: %{since: 0.0, tapped: true}

  @loads %{
    stand: {:load, :load_left},
    run: {:load_run, :load_run_left},
    air: {:load_air, :load_air_left},
    slide: {:load_slide, :load_slide_left},
    crawl: {:load_crawl, :load_crawl_left},
    roll: {:load_roll, :load_roll_left},
    rope: {:load_rope, :load_rope_left}
  }
  @releases %{
    stand: {:release, :release_left},
    run: {:release_run, :release_run_left},
    air: {:release_air, :release_air_left},
    slide: {:release_slide, :release_slide_left},
    crawl: {:release_crawl, :release_crawl_left},
    roll: {:release_roll, :release_roll_left},
    rope: {:release_rope, :release_rope_left}
  }

  @aims %{
    stand: {:aim, :aim_left},
    run: {:aim, :aim_left},
    air: {:aim_air, :aim_air_left},
    slide: {:aim_slide, :aim_slide_left},
    crawl: {:aim_crawl, :aim_crawl_left},
    roll: {:aim_roll, :aim_roll_left},
    rope: {:aim_rope, :aim_rope_left}
  }

  @impl true
  def update(turn) do
    %{state: state, input: input, settings: settings} = turn = noted(turn)
    free = Blow.free?(turn)
    pulls = free and input.kicking and state.since >= settings.recover
    ready = state.loaded >= settings.seconds

    {loaded, shoots} =
      next(state.loaded, free and state.taps, pulls, turn.dt, settings.seconds)

    state = %{
      state
      | loaded: loaded,
        tapped: input.punching,
        strikes: input.punching and strikes?(state, ready or pulls),
        # A click counts now, or at the end of a roll.
        taps: state.taps and ready and Blow.rolls?(turn)
    }

    act(%{turn | state: state}, shoots, pulls and loaded < settings.seconds)
  end

  # What a click is for is decided when the key goes down, so a key that is held never gives the other one.
  defp strikes?(%{tapped: true, strikes: strikes}, _busy), do: strikes
  defp strikes?(_state, busy), do: not busy

  defp act(turn, true, pulls), do: turn |> shoot() |> publish(pulls)

  defp act(turn, false, true) do
    turn
    |> pose(@loads, part: turn.state.loaded / turn.settings.seconds)
    |> publish(true)
  end

  defp act(turn, false, false), do: turn |> aim() |> blow() |> publish(false)

  # Whoever rolls or holds on to an edge can't point it ahead.
  defp aim(%{state: state, settings: settings} = turn) do
    if state.loaded >= settings.seconds and Blow.free?(turn),
      do: pose(turn, @aims, []),
      else: turn
  end

  @impl true
  def move(%{state: %{loaded: loaded}} = turn) when loaded == 0, do: turn
  def move(turn), do: Blow.aim(turn)

  defp blow(%{settings: %{blow: nil}} = turn), do: turn

  defp blow(%{settings: %{blow: blow}, state: state, input: input} = turn) do
    mine = state.blow || Wyram.Ability.drawn_state(blow)
    input = %{input | punching: state.strikes}
    next = Punch.update(%{turn | settings: blow, state: mine, input: input})
    %{next | settings: turn.settings, input: turn.input, state: %{state | blow: next.state}}
  end

  defp noted(%{state: state, input: input} = turn) do
    state = %{
      state
      | since: min(state.since + turn.dt, 60.0),
        rolled: Blow.rolled(turn, state.rolled),
        taps: (input.punching and not state.tapped) or state.taps
    }

    %{turn | state: state}
  end

  @doc false
  # How long it is loaded after a step, and whether it shot. It is loaded at `seconds`.
  # `verification/lean/Loads.lean` proves this and `step/6`.
  @spec next(number(), boolean(), boolean(), number(), number()) :: {number(), boolean()}
  def next(loaded, clicks, pulls, dt, seconds),
    do: step(seconds <= loaded, clicks, pulls, loaded, dt, seconds)

  @doc false
  def step(true, true, _pulls, _loaded, _dt, _seconds), do: {0.0, true}
  def step(true, false, _pulls, loaded, _dt, _seconds), do: {loaded, false}
  def step(false, _clicks, true, loaded, dt, seconds), do: {min(loaded + dt, seconds), false}
  def step(false, _clicks, false, _loaded, _dt, _seconds), do: {0.0, false}

  defp shoot(%{settings: settings} = turn) do
    put_in(turn.state.since, 0.0)
    |> Turn.shoot(%Shot{
      speed: settings.speed,
      harm: settings.harm,
      push: settings.push,
      lift: settings.lift
    })
    |> pose(@releases, seconds: 0.5)
  end

  defp pose(turn, poses, options) do
    {right, left} = poses[Blow.moving(turn, turn.state.rolled)]
    Turn.pose(turn, if(Blow.main(turn) == :left, do: left, else: right), options)
  end

  defp publish(%{state: %{loaded: loaded}} = turn, _pulls) when loaded == 0, do: Turn.hide(turn)

  defp publish(%{state: %{loaded: loaded}, settings: settings} = turn, pulls),
    do: Turn.show(turn, :draw, part: loaded / settings.seconds, away: false, pulls: pulls)
end
