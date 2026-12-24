defmodule Wyram.Ability.Jump do
  @moduledoc """
  A jump from the ground, once per press.

  `speed` is the upward speed at takeoff, in blocks per second. `delay` is the crouch before
  takeoff, in seconds.
  """
  use Wyram.Ability,
    settings: [
      speed: {9.4, {:number, 0.01, 100.0}},
      delay: {0.04, {:number, 0.001, 0.15}}
    ],
    state: %{held: false, wait: nil, launch: false}

  @takeoff 0.08

  @impl true
  def update(%{state: state, input: input, creature: creature} = turn) do
    pressed = input.jump and not state.held
    wait = if creature.grounded and pressed, do: turn.settings.delay, else: state.wait

    {wait, launch} =
      cond do
        input.cancel_actions or not creature.grounded or wait == nil -> {nil, false}
        wait <= turn.dt + 1.0e-9 -> {nil, true}
        true -> {wait - turn.dt, false}
      end

    %{turn | state: %{held: input.jump, wait: wait, launch: launch}}
  end

  @impl true
  def move(%{state: %{launch: true}, motion: %{velocity: {x, _, z}}} = turn),
    do: Turn.move(turn, velocity: {x, turn.settings.speed, z}, cue: {:takeoff, @takeoff})

  def move(%{state: %{wait: nil}} = turn), do: turn
  def move(turn), do: Turn.move(turn, cue: {:jump_start, turn.settings.delay})
end
