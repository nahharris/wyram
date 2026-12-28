defmodule TestPlayground.Sparrer do
  @moduledoc """
  A partner for a fight. It presses the same keys as a player would, so its harm and its shield follow the
  same rules. It turns to the nearest player within `sight` blocks by at most `turn` radians in a second.

  - With `blocks` it holds the gadget in its first slot up while it sees somebody.
  - With `strikes` it strikes whoever is within `reach` blocks: a light strike, then a heavy one that it
    charges for `charge` seconds, and so on, each `rest` seconds after the one before. It drops a charge when
    the player goes out of reach.
  """
  use Wyram.Ability,
    settings: [
      sight: {8.0, {:number, 1.0, 24.0}},
      turn: {5.0, {:number, 0.1, 20.0}},
      blocks: {false, :boolean},
      strikes: {false, :boolean},
      reach: {2.4, {:number, 0.5, 24.0}},
      charge: {1.0, {:number, 0.1, 10.0}},
      rest: {1.4, {:number, 0.1, 60.0}}
    ],
    state: %{waits: 0.2, charged: 0.0, heavy: false}

  alias Wyram.Ability.Vector

  @impl true
  def decide(%{settings: settings, creature: %{position: position}} = turn) do
    near = &(Vector.size(Vector.sub(&1.position, position)) <= settings.sight)
    seen = Enum.find(turn.others, &(&1.played and near.(&1)))
    turn = look(turn, seen)
    turn = put_in(turn.input.gadget_1, settings.blocks and seen != nil)
    if settings.strikes, do: strike(turn, seen), else: turn
  end

  defp look(turn, nil), do: turn

  defp look(%{input: input, creature: creature} = turn, seen) do
    {x, y, z} = Vector.sub(seen.position, creature.position)
    {yaw, pitch} = Vector.facing({x, y + seen.height * 0.6 - creature.eye_height, z})
    most = turn.settings.turn * turn.dt
    off = turned(yaw - input.yaw)
    yaw = turned(input.yaw + max(-most, min(off, most)))
    %{turn | input: %{input | yaw: yaw, pitch: max(-1.5, min(pitch, 1.5))}}
  end

  defp strike(%{state: state, settings: settings, dt: dt, input: input} = turn, seen) do
    near =
      seen && Vector.size(Vector.sub(seen.position, turn.creature.position)) <= settings.reach

    waits = max(state.waits - dt, 0.0)

    {keys, state} =
      cond do
        not (near || false) ->
          {[cancel_actions: state.charged > 0], %{state | waits: waits, charged: 0.0}}

        waits > 0 ->
          {[], %{state | waits: waits}}

        not state.heavy ->
          {[punching: true], %{state | waits: settings.rest, heavy: true}}

        state.charged < settings.charge ->
          {[kicking: true], %{state | waits: 0.0, charged: state.charged + dt}}

        # The key comes up, which strikes.
        true ->
          {[], %{waits: settings.rest, charged: 0.0, heavy: false}}
      end

    %{turn | input: struct!(input, keys), state: state}
  end

  # The same angle between half a turn to the left and to the right.
  defp turned(angle), do: angle - 2 * :math.pi() * round(angle / (2 * :math.pi()))
end
