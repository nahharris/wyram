defmodule Wyram.Ability.Draw do
  @moduledoc """
  Draws while `kicking` in the input is held, and shoots on release: a bow, or an arm that winds up to throw.
  The legs stay free meanwhile.

  - `seconds` is how long a full draw takes. `least_speed` and `least_harm` are those of a shot without any
    draw, and `speed` and `harm` those of a full one, as in a `Wyram.Entity.Shot`. In between both grow
    evenly, so a longer draw never gives a worse shot.
  - `push` and `lift` are those of a full shot.
  - `cooldown` is the time between two shots, in seconds. A draw that begins earlier waits for it.
  - `quick_speed` and `quick_harm` are those of a shot without a draw on `punching`, with the same cooldown. A
    speed of 0 means that there is none.
  - `thrown` says that the weapon itself flies. The hand is then empty until the cooldown is over.
  - `run_speed` and `after_roll` tell the movements apart, as in `Wyram.Ability.Kick`.

  Letting go of the controls, as for a menu, or grabbing an edge drops the draw without a shot. A roll drops it
  too, and with the key still held a new one begins at its end.

  The movement changes only the pose. It names `:draw`, `:draw_run`, `:draw_air`, `:draw_slide`, `:draw_roll`
  and `:draw_rope` for a draw, and the same with `release` for the shot. Each has a mirrored one with `_left`
  at the end, for a main hand on the left. The same with `quick` are for a quick shot. They show also during the action of another ability.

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
      quick_speed: {0.0, {:number, 0.0, 100.0}},
      quick_harm: {0.1, {:number, 0.0, 10.0}},
      cooldown: {0.5, {:number, 0.02, 10.0}},
      thrown: {false, :boolean},
      run_speed: {7.0, {:number, 0.01, 100.0}},
      after_roll: {1.0, {:number, 0.0, 10.0}}
    ],
    # `drawn` is for how long it has been drawn, or nil. `waits` is a key during a roll or the cooldown, and
    # `away` says that the weapon flew. `tapped` is whether `punching` was down, and `taps` a click that waits.
    state: %{
      since: 60.0,
      rolled: 60.0,
      held: false,
      waits: false,
      drawn: nil,
      away: false,
      tapped: false,
      taps: false
    },
    # Whoever changes weapons waits out the cooldown, and a key that is down has to come up first.
    drawn: %{since: 0.0, held: true, tapped: true}

  @draws %{
    stand: {:draw, :draw_left},
    run: {:draw_run, :draw_run_left},
    air: {:draw_air, :draw_air_left},
    slide: {:draw_slide, :draw_slide_left},
    roll: {:draw_roll, :draw_roll_left},
    rope: {:draw_rope, :draw_rope_left}
  }
  @releases %{
    stand: {:release, :release_left, 0.5},
    run: {:release_run, :release_run_left, 0.5},
    air: {:release_air, :release_air_left, 0.5},
    slide: {:release_slide, :release_slide_left, 0.5},
    roll: {:release_roll, :release_roll_left, 0.5},
    rope: {:release_rope, :release_rope_left, 0.5}
  }

  @quicks %{
    stand: {:quick, :quick_left, 0.4},
    run: {:quick_run, :quick_run_left, 0.4},
    air: {:quick_air, :quick_air_left, 0.4},
    slide: {:quick_slide, :quick_slide_left, 0.4},
    roll: {:quick_roll, :quick_roll_left, 0.4},
    rope: {:quick_rope, :quick_rope_left, 0.4}
  }

  @impl true
  def check(settings) do
    cond do
      settings.least_speed > settings.speed or settings.least_harm > settings.harm ->
        {:error, "a full draw can't be slower or weaker than none"}

      settings.quick_speed > settings.speed or
          (settings.quick_speed > 0 and settings.quick_harm > settings.harm) ->
        {:error, "a quick shot can't be faster or stronger than a full draw"}

      true ->
        :ok
    end
  end

  @impl true
  def update(turn) do
    {%{state: state} = turn, pressed} = noted(turn)

    cond do
      Blow.rolls?(turn) -> drop(turn, wants?(turn, pressed))
      not Blow.free?(turn) -> put_in(drop(turn, false).state.taps, false)
      state.drawn != nil -> go_on(turn)
      pressed -> begin(turn)
      state.taps -> quick(turn)
      true -> turn
    end
    |> publish()
  end

  # The time and the keys of this step, and whether a draw is wanted.
  defp noted(%{state: state, input: input} = turn) do
    pressed = (input.kicking and not state.held) or state.waits
    taps = (input.punching and not state.tapped) or state.taps

    state = %{
      state
      | since: min(state.since + turn.dt, 60.0),
        rolled: Blow.rolled(turn, state.rolled),
        held: input.kicking,
        waits: false,
        tapped: input.punching,
        taps: taps and turn.settings.quick_speed > 0
    }

    {%{turn | state: state}, pressed}
  end

  defp wants?(turn, pressed), do: turn.input.kicking and (pressed or turn.state.drawn != nil)

  defp begin(%{state: state, settings: settings} = turn) do
    if state.since < settings.cooldown,
      do: put_in(turn.state.waits, turn.input.kicking),
      else: pull(turn, 0.0)
  end

  # A click before the end of the cooldown shoots at that end.
  defp quick(%{state: state, settings: settings} = turn) do
    if state.since < settings.cooldown,
      do: turn,
      else: shoot(turn, @quicks, {settings.quick_speed, settings.quick_harm, 0.3})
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
    speed = grown(settings.least_speed, settings.speed, part)
    shoot(turn, @releases, {speed, grown(settings.least_harm, settings.harm, part), part})
  end

  defp shoot(%{state: state, settings: settings} = turn, poses, {speed, harm, part}) do
    {right, left, seconds} = poses[movement(turn)]

    %{turn | state: %{state | since: 0.0, drawn: nil, taps: false, away: settings.thrown}}
    |> Turn.shoot(%Shot{
      speed: speed,
      harm: harm,
      push: settings.push * part,
      lift: settings.lift * part
    })
    |> Turn.pose(side(turn, right, left), seconds: seconds)
  end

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
