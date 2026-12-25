defmodule TestCreature.Glitch do
  @moduledoc "An ability with a bug: it rises when roll is pressed, and fails after 0.2 seconds."
  use Wyram.Ability, settings: [bug: {:raise, {:one_of, [:raise, :nonsense, :check]}}]

  @impl true
  def check(%{bug: :check}), do: raise("slipped during validation")
  def check(_), do: :ok

  @impl true
  def update(turn) do
    if turn.input.rolling and turn.creature.grounded,
      do: Turn.start(turn, :rise),
      else: turn
  end

  @impl true
  def move(turn) do
    cond do
      not Turn.acting?(turn) -> turn
      turn.action.elapsed < 0.2 -> Turn.move(turn, velocity: {0.0, 3.0, 0.0}, gravity: 0.0)
      turn.settings.bug == :raise -> raise "slipped"
      true -> Turn.move(turn, velocity: "upward")
    end
  end
end
