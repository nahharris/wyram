defmodule Wyram.Character.Needs do
  @moduledoc "Shared running and recovery gate, evaluated at the start of the active tick."
  alias Wyram.Character.State

  def tired?(%{play_mode: :creative}), do: false
  def tired?(body), do: body.survival.thirst < 1 / 3

  def advance(body) do
    {x, _, z} = body.velocity
    effort = if body.mode == :run and x * x + z * z > 0, do: 1.5, else: 1.0
    cost = effort * State.tick_ms() / 1_440_000
    update_in(body.survival.thirst, &max(0.0, &1 - cost))
  end

  def recover(body) do
    %{health: health, thirst: thirst} = body.survival
    change = State.tick_ms() / 80_000

    cond do
      thirst == 0 and health > 0.25 -> put_in(body.survival.health, max(0.25, health - change))
      tired?(body) or health >= 1.0 -> body
      true -> put_in(body.survival.health, min(1.0, health + change))
    end
  end
end
