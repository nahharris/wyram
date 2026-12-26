defmodule Wyram.Character.Breath do
  @moduledoc false
  alias Wyram.Ability.Swim
  alias Wyram.Character.{Contact, State}

  @still {0.0, 0.0, 0.0}

  # Body depth averages across the shoreline. Sample just the cell holding
  # the eyes after all movement corrections, including its actual flow level.
  def submerged(moves, collision) do
    eyes =
      for {id, %{play_mode: :survival} = body, _, _, contact} <- moves,
          not contact.unavailable and contact.immersion != nil do
        {x, y, z} = contact.position
        eye = y + body.eye_height
        cell = {floor(x) + 0.5, floor(eye) * 1.0, floor(z) + 0.5}
        {id, eye - floor(eye), {cell, @still, 0.2, 1.0}}
      end

    with {:ok, results} <- collision.(Enum.map(eyes, &elem(&1, 2))) do
      samples =
        Map.new(Enum.zip(eyes, results), fn {{id, level, _}, result} ->
          {id, underwater?(Contact.new(result, @still), level)}
        end)

      {:ok, samples}
    end
  end

  defp underwater?(%{unavailable: true}, _), do: :unknown
  defp underwater?(%{immersion: nil}, _), do: false
  defp underwater?(%{immersion: %{depth: depth}}, level), do: depth > level + 1.0e-9

  # Terrain can go missing between the movement and eye batches.
  def advance(body, _, :unknown), do: {body, 0.0}
  def advance(%{survival: %{breath: 1.0}} = body, _, false), do: {body, 0.0}

  def advance(body, input, submerged) do
    change = rate(body.action, input, submerged) * State.tick_ms()
    harm = if submerged and body.survival.breath == 0, do: State.tick_ms() / 10_000, else: 0.0
    left = (body.survival.breath + change) |> max(0.0) |> min(1.0)
    {put_in(body.survival.breath, left), harm}
  end

  defp rate(_, _, false), do: 1 / 4_000

  defp rate(%{kind: :swim, phase: phase}, %{running: true} = input, true),
    do: if(Swim.stroking?(input, phase), do: -1 / 10_000, else: -1 / 20_000)

  defp rate(_, _, true), do: -1 / 20_000
end
