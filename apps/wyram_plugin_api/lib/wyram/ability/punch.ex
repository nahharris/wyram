defmodule Wyram.Ability.Punch do
  @moduledoc """
  A light strike with a fist. Each press of `punching` in the input strikes in the same step.

  - `reach`, `width`, `kind`, `harm`, `push` and `lift` are those of a `Wyram.Character.Strike`.
  - A punch within `cooldown` seconds of the last one is weaker, down to `weakest` as a part of its
    strength.
  - After a punch that landed, the next one within `chain` seconds comes from the other arm. Any other
    comes from the main hand. The arm changes nothing about the strike.

  It names the poses `:punch` and `:punch_left`, and shows them also during the action of another ability,
  such as a swing.
  """
  alias Wyram.Character.{Hit, Strike}

  use Wyram.Ability,
    gesture: true,
    settings: [
      reach: {1.75, {:number, 0.1, 6.0}},
      width: {0.2, {:number, 0.0, 2.0}},
      kind: {:blunt, {:one_of, Hit.kinds()}},
      harm: {0.05, {:number, 0.0, 10.0}},
      push: {2.5, {:number, 0.0, 100.0}},
      lift: {1.0, {:number, -100.0, 100.0}},
      cooldown: {0.25, {:number, 0.02, 10.0}},
      weakest: {0.2, {:number, 0.0, 1.0}},
      chain: {1.0, {:number, 0.0, 10.0}}
    ],
    # `since` is how long ago the last punch was, and `held` whether the key was down in the last step.
    state: %{since: 60.0, held: false, side: nil, landed: false}

  alias Wyram.Ability.Blow

  @impl true
  def update(%{state: state, input: input} = turn) do
    pressed = input.punching and not state.held

    state = %{
      state
      | since: min(state.since + turn.dt, 60.0),
        held: input.punching,
        landed: state.landed or Turn.landed(turn) > 0
    }

    if pressed, do: punch(%{turn | state: state}), else: %{turn | state: state}
  end

  defp punch(%{state: state, settings: settings} = turn) do
    if Blow.free?(turn) do
      chained = state.landed and state.since <= settings.chain
      side = if chained, do: Blow.other(state.side), else: Blow.main(turn)

      %{turn | state: %{state | since: 0.0, side: side, landed: false}}
      |> Blow.strike(Strike.strength(state.since, settings.cooldown, settings.weakest))
      |> Turn.pose(if(side == :left, do: :punch_left, else: :punch), seconds: 0.36)
    else
      turn
    end
  end
end
