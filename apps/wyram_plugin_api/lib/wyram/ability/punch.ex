defmodule Wyram.Ability.Punch do
  @moduledoc """
  A light strike. Each press of `punching` in the input strikes in the same step. A press during a roll
  waits for its end.

  - `reach`, `width`, `arc`, `aim`, `kind`, `harm`, `push` and `lift` are those of a `Wyram.Character.Strike`, for
    a creature that stands.
  - `moves` has what differs for other movements; see `Wyram.Ability.Blow`. `run_speed` is how fast a
    creature runs, in blocks per second, and `after_roll` for how many seconds it still comes out of a roll.
  - A strike within `cooldown` seconds of the last one is weaker, down to `weakest` as a part of its
    strength.
  - `miss` is for how many seconds a strike that lands on nobody leaves the creature open. Until then this
    ability and `Wyram.Ability.Kick` strike at their weakest and don't recover; see `Wyram.Character.Strike`.
  - After a punch that landed, the next one within `chain` seconds comes from the other arm. Any other
    comes from the main hand. Strikes out of other movements pick their side at random, that of the main
    hand about two times in three. The side changes nothing about the strike.
  - `hand` is `:main` for something held in the main hand. All its strikes then come from there, and after
    one that landed the next swings back the other way.
  - `weight` is how many times as long the poses of its strikes last as those of a fist. A strike still lands
    at once, whatever it weighs. A press of `kicking` ends its pose early, so that a charge shows at once.

  It names these poses, and shows them also during the action of another ability. Each has a mirrored one
  with `_left` at the end: `:punch`, `:shoulder` while running, `:air_kick`, `:leg_sweep` in a slide,
  `:uppercut` out of a roll, `:crawl_punch` while crawling and `:rope_kick`. A strike that swings back is a `:punch_back`.
  """
  alias Wyram.Ability.Blow

  use Wyram.Ability,
    gesture: true,
    settings: [
      reach: {1.75, Blow.shape()[:reach]},
      width: {0.2, Blow.shape()[:width]},
      arc: {0.0, Blow.shape()[:arc]},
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
           crawl: %{reach: 1.6, harm: 0.04, push: 2.0, lift: 0.5},
           roll: %{reach: 1.6, width: 0.25, harm: 0.08, push: 1.0, lift: 7.0},
           rope: %{reach: 2.0, width: 0.25, harm: 0.06, push: 5.0}
         }, Blow.moves(miss: Blow.seconds())},
      run_speed: {7.0, {:number, 0.01, 100.0}},
      after_roll: {0.4, {:number, 0.0, 10.0}},
      cooldown: {0.25, {:number, 0.02, 10.0}},
      weakest: {0.2, {:number, 0.0, 1.0}},
      chain: {1.0, {:number, 0.0, 10.0}},
      miss: {0.0, Blow.seconds()},
      hand: {:either, Blow.hand()},
      weight: {1.0, Blow.weight()}
    ],
    # `since` is how long ago the last strike was, `rolled` how long ago the last roll, and `held` whether
    # the key was down in the last step. `side` is the arm of the last strike if that was a punch. `waits`
    # is a press during a roll, and `back` says that the last strike swung back. `kicking` is that
    # key in the last step.
    state: %{
      since: 60.0,
      rolled: 60.0,
      held: false,
      waits: false,
      side: nil,
      back: false,
      landed: false,
      kicking: false
    },
    # Whoever changes weapons waits out the cooldown, and a key that is down has to come up first.
    drawn: %{since: 0.0, held: true}

  @poses %{
    stand: {:punch, :punch_left, 0.36},
    run: {:shoulder, :shoulder_left, 0.42},
    air: {:air_kick, :air_kick_left, 0.4},
    slide: {:leg_sweep, :leg_sweep_left, 0.45},
    crawl: {:crawl_punch, :crawl_punch_left, 0.4},
    roll: {:uppercut, :uppercut_left, 0.45},
    rope: {:rope_kick, :rope_kick_left, 0.4}
  }

  @backs %{punch: :punch_back, punch_left: :punch_back_left}

  @impl true
  def update(%{state: state, input: input} = turn) do
    pressed = (input.punching and not state.held) or state.waits

    state = %{
      state
      | since: Blow.rest(turn, state.since),
        rolled: Blow.rolled(turn, state.rolled),
        held: input.punching,
        waits: pressed and Blow.rolls?(turn),
        landed: state.landed or Turn.landed(turn) > 0,
        kicking: input.kicking
    }

    next = %{turn | state: state}
    if pressed and Blow.free?(next), do: strike(next), else: make_way(next, turn.state.kicking)
  end

  # A charge that begins shows at once, instead of the end of the last strike.
  defp make_way(%{input: %{kicking: true}} = turn, false), do: Turn.pose(turn, nil)
  defp make_way(turn, _kicked), do: turn

  defp strike(%{state: state} = turn) do
    movement = Blow.movement(turn, state.rolled)
    {side, back} = side(turn, movement)
    {right, left, seconds} = @poses[movement]
    pose = if side == :left, do: left, else: right
    punched = if movement == :stand, do: side

    %{turn | state: %{state | since: 0.0, side: punched, back: back, landed: false}}
    |> Blow.strike(movement, Blow.strength(turn, state.since))
    |> Turn.pose(if(back, do: @backs[pose], else: pose), seconds: seconds * turn.settings.weight)
  end

  # The side that strikes, and whether it swings back.
  defp side(%{state: state, settings: settings} = turn, :stand) do
    chained = state.side != nil and state.landed and state.since <= settings.chain

    cond do
      settings.hand == :main -> {Blow.main(turn), chained and not state.back}
      chained -> {Blow.other(state.side), false}
      true -> {Blow.main(turn), false}
    end
  end

  defp side(%{settings: %{hand: :main}} = turn, _movement), do: {Blow.main(turn), false}
  defp side(turn, _movement), do: {Blow.pick(turn), false}
end
