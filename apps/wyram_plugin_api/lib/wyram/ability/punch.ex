defmodule Wyram.Ability.Punch do
  @moduledoc """
  A light strike. Each press of `punching` in the input strikes in the same step. A press during a roll
  waits for its end.

  - `reach`, `width`, `aim`, `kind`, `harm`, `push` and `lift` are those of a `Wyram.Character.Strike`, for
    a creature that stands.
  - `moves` has what differs for other movements; see `Wyram.Ability.Blow`. `run_speed` is how fast a
    creature runs, in blocks per second, and `after_roll` for how many seconds it still comes out of a roll.
  - A strike within `cooldown` seconds of the last one is weaker, down to `weakest` as a part of its
    strength.
  - After a punch that landed, the next one within `chain` seconds comes from the other arm. Any other
    comes from the main hand. Strikes out of other movements pick their side at random, that of the main
    hand about two times in three. The side changes nothing about the strike.

  It names these poses, and shows them also during the action of another ability. Each has a mirrored one
  with `_left` at the end: `:punch`, `:shoulder` while running, `:air_kick`, `:leg_sweep` in a slide,
  `:uppercut` out of a roll and `:rope_kick`.
  """
  alias Wyram.Ability.Blow
  alias Wyram.Character.Strike

  use Wyram.Ability,
    gesture: true,
    settings: [
      reach: {1.75, Blow.shape()[:reach]},
      width: {0.2, Blow.shape()[:width]},
      aim: {:look, Blow.shape()[:aim]},
      kind: {:blunt, Blow.shape()[:kind]},
      harm: {0.05, Blow.shape()[:harm]},
      push: {2.5, Blow.shape()[:push]},
      lift: {1.0, Blow.shape()[:lift]},
      moves:
        {%{
           run: %{reach: 1.5, width: 0.35, push: 6.0, lift: 1.5},
           air: %{reach: 2.0, width: 0.25, harm: 0.06, push: 4.0, lift: 0.5},
           slide: %{reach: 2.0, width: 0.5, aim: :low, harm: 0.04, push: 1.5, lift: 5.0},
           roll: %{reach: 1.6, width: 0.25, harm: 0.08, push: 1.0, lift: 7.0},
           rope: %{reach: 2.0, width: 0.25, harm: 0.06, push: 5.0}
         }, Blow.moves()},
      run_speed: {7.0, {:number, 0.01, 100.0}},
      after_roll: {0.4, {:number, 0.0, 10.0}},
      cooldown: {0.25, {:number, 0.02, 10.0}},
      weakest: {0.2, {:number, 0.0, 1.0}},
      chain: {1.0, {:number, 0.0, 10.0}}
    ],
    # `since` is how long ago the last strike was, `rolled` how long ago the last roll, and `held` whether
    # the key was down in the last step. `side` is the arm of the last strike if that was a punch. `waits`
    # is a press during a roll.
    state: %{since: 60.0, rolled: 60.0, held: false, waits: false, side: nil, landed: false}

  @poses %{
    stand: {:punch, :punch_left, 0.36},
    run: {:shoulder, :shoulder_left, 0.42},
    air: {:air_kick, :air_kick_left, 0.4},
    slide: {:leg_sweep, :leg_sweep_left, 0.45},
    roll: {:uppercut, :uppercut_left, 0.45},
    rope: {:rope_kick, :rope_kick_left, 0.4}
  }

  @impl true
  def update(%{state: state, input: input} = turn) do
    pressed = (input.punching and not state.held) or state.waits

    state = %{
      state
      | since: min(state.since + turn.dt, 60.0),
        rolled: Blow.rolled(turn, state.rolled),
        held: input.punching,
        waits: pressed and Blow.rolls?(turn),
        landed: state.landed or Turn.landed(turn) > 0
    }

    turn = %{turn | state: state}
    if pressed and Blow.free?(turn), do: strike(turn), else: turn
  end

  defp strike(%{state: state, settings: settings} = turn) do
    movement = Blow.movement(turn, state.rolled)
    side = side(turn, movement)
    {right, left, seconds} = @poses[movement]
    punched = if movement == :stand, do: side

    %{turn | state: %{state | since: 0.0, side: punched, landed: false}}
    |> Blow.strike(movement, Strike.strength(state.since, settings.cooldown, settings.weakest))
    |> Turn.pose(if(side == :left, do: left, else: right), seconds: seconds)
  end

  defp side(%{state: state, settings: settings} = turn, :stand) do
    chained = state.side != nil and state.landed and state.since <= settings.chain
    if chained, do: Blow.other(state.side), else: Blow.main(turn)
  end

  defp side(turn, _movement), do: Blow.pick(turn)
end
