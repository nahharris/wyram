defmodule Wyram.Ability.Kick do
  @moduledoc """
  A heavy strike. It charges while `kicking` in the input is held and lands on release. The legs stay free
  meanwhile.

  - `reach`, `width`, `arc`, `aim`, `kind`, `harm`, `push` and `lift` are those of a `Wyram.Character.Strike` at
    full charge, for a creature that stands. `leap` is the speed up that a creature on the ground gets with
    it, in blocks per second.
  - `moves` has what differs for other movements; see `Wyram.Ability.Blow`. The movement at the release
    decides. `run_speed` is how fast a creature runs, in blocks per second, and `after_roll` for how many
    seconds it still comes out of a roll.
  - Without any charge `least` is left of that. It grows evenly for `charge` seconds. A full charge knocks
    open a block that it meets, for `opens` seconds or for as long as that block says, whichever is longer; see
    `Wyram.Ability.Block`.
  - A kick within `cooldown` seconds of the last one is weaker, down to `weakest`.
  - `miss` is for how many seconds a strike that lands on nobody leaves the creature open. Until then this
    ability and `Wyram.Ability.Punch` strike at their weakest and don't recover; see `Wyram.Character.Strike`.
  - `hand` is `:main` for something held in the main hand, which then strikes always.
  - `weight` is how many times as long the poses of its strikes last as those of a foot. A strike still lands
    at once, whatever it weighs.

  A strike in the air with the aim `:down` is a stomp. It goes on until it lands on someone or the creature
  isn't in the air anymore.

  Letting go of the controls, as for a menu, or grabbing an edge drops the charge without a kick. A roll
  drops it too, and with the key still held a new one begins at its end. A charge picks its side when it
  begins, the one of the main hand about two times in three. The side changes nothing about the strike.

  It names these poses, and shows them also during the action of another ability. Each has a mirrored one
  with `_left` at the end, for a strike from the left side:

  | Movement | Charge | Kick |
  | --- | --- | --- |
  | standing | `:kick_charge` | `:kick` |
  | running | `:flying_kick_charge` | `:flying_kick` |
  | in the air | `:stomp_charge` | `:stomp` |
  | sliding | `:two_foot_kick_charge` | `:two_foot_kick` |
  | crawling | `:crawl_kick_charge` | `:crawl_kick` |
  | out of a roll | `:rising_kick_charge` | `:rising_kick` |
  | on a rope | `:swing_kick_charge` | `:swing_kick` |
  """
  alias Wyram.Ability.Blow

  use Wyram.Ability,
    gesture: true,
    settings: [
      reach: {2.0, Blow.shape()[:reach]},
      width: {0.25, Blow.shape()[:width]},
      arc: {0.0, Blow.shape()[:arc]},
      aim: {:look, Blow.shape()[:aim]},
      kind: {:blunt, Blow.shape()[:kind]},
      harm: {0.2, Blow.shape()[:harm]},
      push: {9.0, Blow.shape()[:push]},
      lift: {4.0, Blow.shape()[:lift]},
      leap: {0.0, {:number, 0.0, 100.0}},
      moves:
        {%{
           run: %{reach: 2.4, width: 0.3, harm: 0.22, push: 11.0, lift: 3.0, leap: 5.0},
           air: %{reach: 1.1, width: 0.3, aim: :down, harm: 0.25, push: 3.0, lift: 0.0},
           slide: %{reach: 2.3, width: 0.35, push: 12.0, lift: 5.0},
           crawl: %{reach: 1.7, harm: 0.16, push: 7.0, lift: 5.0},
           roll: %{width: 0.3, harm: 0.22, push: 4.0, lift: 9.0},
           rope: %{reach: 2.4, width: 0.4, push: 13.0}
         }, Blow.moves(leap: {:number, 0.0, 100.0}, miss: Blow.seconds(), opens: Blow.seconds())},
      run_speed: {7.0, {:number, 0.01, 100.0}},
      after_roll: {1.0, {:number, 0.0, 10.0}},
      least: {0.4, {:number, 0.0, 1.0}},
      charge: {0.8, {:number, 0.02, 10.0}},
      cooldown: {0.6, {:number, 0.02, 10.0}},
      weakest: {0.2, {:number, 0.0, 1.0}},
      miss: {0.0, Blow.seconds()},
      opens: {0.0, Blow.seconds()},
      hand: {:either, Blow.hand()},
      weight: {1.0, Blow.weight()}
    ],
    # `charged` is nil without a charge. A key that was held through something else than a roll has to come
    # up first. `waits` is a key during a roll. `stomp` is the strength of a stomp that hasn't landed yet,
    # and `leap` the speed up for this step. `full` says that the last strike had a full charge.
    state: %{
      since: 60.0,
      rolled: 60.0,
      held: false,
      waits: false,
      side: :right,
      charged: nil,
      stomp: nil,
      leap: nil,
      full: false
    },
    # Whoever changes weapons waits out the cooldown, and a key that is down has to come up first.
    drawn: %{since: 0.0, held: true}

  # Less time than this is only a rounding error.
  @moment 1.0e-9

  @charges %{
    stand: {:kick_charge, :kick_charge_left},
    run: {:flying_kick_charge, :flying_kick_charge_left},
    air: {:stomp_charge, :stomp_charge_left},
    slide: {:two_foot_kick_charge, :two_foot_kick_charge_left},
    crawl: {:crawl_kick_charge, :crawl_kick_charge_left},
    roll: {:rising_kick_charge, :rising_kick_charge_left},
    rope: {:swing_kick_charge, :swing_kick_charge_left}
  }
  @kicks %{
    stand: {:kick, :kick_left, 0.55},
    run: {:flying_kick, :flying_kick_left, 0.6},
    air: {:stomp, :stomp_left, 0.35},
    slide: {:two_foot_kick, :two_foot_kick_left, 0.55},
    crawl: {:crawl_kick, :crawl_kick_left, 0.55},
    roll: {:rising_kick, :rising_kick_left, 0.6},
    rope: {:swing_kick, :swing_kick_left, 0.6}
  }

  @impl true
  def update(%{state: state, input: input} = turn) do
    state = %{
      state
      | since: Blow.rest(turn, state.since),
        rolled: Blow.rolled(turn, state.rolled),
        held: input.kicking,
        waits: false,
        leap: nil
    }

    pressed = (input.kicking and not turn.state.held) or turn.state.waits
    turn = %{turn | state: state}

    cond do
      Blow.rolls?(turn) -> drop(turn, pressed or state.charged != nil)
      not Blow.free?(turn) -> drop(turn, false)
      pressed -> begin(turn, Blow.movement(turn, state.rolled))
      true -> go_on(turn, Blow.movement(turn, state.rolled))
    end
  end

  defp go_on(%{state: %{stomp: stomp}} = turn, movement) when stomp != nil,
    do: stomp(turn, movement)

  defp go_on(%{state: %{charged: nil}} = turn, _movement), do: turn

  defp go_on(%{input: %{kicking: true}} = turn, movement),
    do: wind_up(put_in(turn.state.charged, longer(turn)), movement)

  defp go_on(turn, movement), do: kick(turn, movement)

  defp drop(turn, waits),
    do: %{turn | state: %{turn.state | charged: nil, stomp: nil, waits: waits}}

  defp begin(turn, movement) do
    side = if turn.settings.hand == :main, do: Blow.main(turn), else: Blow.pick(turn)
    state = %{turn.state | charged: 0.0, side: side, stomp: nil}
    wind_up(%{turn | state: state}, movement)
  end

  defp longer(turn), do: min(turn.state.charged + turn.dt, turn.settings.charge)

  defp wind_up(turn, movement) do
    {right, left} = @charges[movement]
    Turn.pose(turn, side(turn, right, left), part: part(turn))
  end

  defp part(turn), do: turn.state.charged / turn.settings.charge

  defp kick(%{state: state, settings: settings} = turn, movement) do
    charge = settings.least + (1.0 - settings.least) * part(turn)
    strength = charge * Blow.strength(turn, state.since)
    full = state.charged >= settings.charge - @moment
    turn = %{turn | state: %{state | since: 0.0, charged: nil, full: full}}
    shape = Blow.settings(turn, movement)

    if movement == :air and shape.aim == :down do
      stomp(put_in(turn.state.stomp, strength), movement)
    else
      {right, left, seconds} = @kicks[movement]
      leap = if turn.creature.grounded and shape.leap > 0, do: shape.leap

      put_in(turn.state.leap, leap)
      |> Blow.strike(movement, strength, full)
      |> Turn.pose(side(turn, right, left), seconds: seconds * settings.weight)
    end
  end

  # It lands once, in the first step that it touches anyone.
  defp stomp(turn, movement) do
    if movement == :air and not stomped?(turn),
      do:
        turn
        |> Blow.strike(:air, turn.state.stomp, turn.state.full)
        |> Turn.pose(side(turn, :stomp, :stomp_left)),
      else: put_in(turn.state.stomp, nil)
  end

  # Whether the stomp of the step before landed. In its first step that one was no stomp.
  defp stomped?(turn), do: turn.state.since > 0 and Turn.landed(turn) > 0

  defp side(%{state: %{side: :left}}, _right, left), do: left
  defp side(_turn, right, _left), do: right

  # A creature that jumps anyway goes higher than this.
  @impl true
  def move(%{state: %{leap: nil}} = turn), do: turn

  def move(%{state: %{leap: leap}, motion: %{velocity: {x, up, z}}} = turn),
    do: Turn.move(turn, velocity: {x, max(up, leap), z})
end
