defmodule Wyram.Ability.Kick do
  @moduledoc """
  A heavy strike with a foot. It charges while `kicking` in the input is held and lands on release. The
  legs stay free meanwhile.

  - `reach`, `width`, `kind`, `harm`, `push` and `lift` are those of a `Wyram.Character.Strike` at full
    charge.
  - Without any charge `least` is left of that. It grows evenly for `charge` seconds.
  - A kick within `cooldown` seconds of the last one is weaker, down to `weakest`.

  Letting go of the controls, as for a menu, or grabbing an edge drops the charge without a kick. A charge
  picks its side when it begins, the one of the main hand about two times in three. The side changes
  nothing about the strike.

  It names the poses `:kick_charge`, `:kick_charge_left`, `:kick` and `:kick_left`, and shows them also
  during the action of another ability.
  """
  alias Wyram.Character.{Hit, Strike}

  use Wyram.Ability,
    gesture: true,
    settings: [
      reach: {2.0, {:number, 0.1, 6.0}},
      width: {0.25, {:number, 0.0, 2.0}},
      kind: {:blunt, {:one_of, Hit.kinds()}},
      harm: {0.2, {:number, 0.0, 10.0}},
      push: {9.0, {:number, 0.0, 100.0}},
      lift: {4.0, {:number, -100.0, 100.0}},
      least: {0.4, {:number, 0.0, 1.0}},
      charge: {0.8, {:number, 0.02, 10.0}},
      cooldown: {0.6, {:number, 0.02, 10.0}},
      weakest: {0.2, {:number, 0.0, 1.0}}
    ],
    # `charged` is nil without a charge. A key that was held through something else has to come up first.
    state: %{since: 60.0, held: false, side: :right, charged: nil}

  alias Wyram.Ability.Blow

  @impl true
  def update(%{state: state, input: input} = turn) do
    pressed = input.kicking and not state.held
    since = min(state.since + turn.dt, 60.0)
    turn = %{turn | state: %{state | since: since, held: input.kicking}}

    cond do
      not Blow.free?(turn) -> put_in(turn.state.charged, nil)
      pressed -> wind_up(%{turn | state: %{turn.state | charged: 0.0, side: Blow.pick(turn)}})
      state.charged == nil -> turn
      input.kicking -> wind_up(put_in(turn.state.charged, longer(turn)))
      true -> kick(turn)
    end
  end

  defp longer(turn), do: min(turn.state.charged + turn.dt, turn.settings.charge)

  defp wind_up(%{state: state} = turn),
    do: Turn.pose(turn, side(state, :kick_charge, :kick_charge_left), part: part(turn))

  defp part(turn), do: turn.state.charged / turn.settings.charge

  defp kick(%{state: state, settings: settings} = turn) do
    charge = settings.least + (1.0 - settings.least) * part(turn)
    rested = Strike.strength(state.since, settings.cooldown, settings.weakest)

    %{turn | state: %{state | since: 0.0, charged: nil}}
    |> Blow.strike(charge * rested)
    |> Turn.pose(side(state, :kick, :kick_left), seconds: 0.55)
  end

  defp side(%{side: :right}, right, _left), do: right
  defp side(%{side: :left}, _right, left), do: left
end
