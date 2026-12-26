defmodule Wyram.Character.Survival do
  @moduledoc "One survival update per settled simulation step."
  alias Wyram.Ability.Land
  alias Wyram.Character.{Needs, State}

  def advance(%{play_mode: :creative} = body), do: body

  def advance(body) do
    body |> resolve(Land.harm(body)) |> Needs.advance()
  end

  defp resolve(body, harm) when harm > 0 do
    body = %{body | harm_sequence: body.sequence}
    health = body.survival.health - harm
    if health <= 0, do: return_to_start(body), else: put_in(body.survival.health, health)
  end

  defp resolve(body, _), do: Needs.recover(body)

  defp return_to_start(body) do
    {height, eye} = body.body.postures.stand
    fresh = State.teleport(body, body.start, {body.yaw, body.pitch}, body.epoch)

    %{
      fresh
      | sequence: body.sequence,
        input_sequence: body.input_sequence,
        posture: :stand,
        last_posture: :stand,
        height: height,
        eye_height: eye,
        survival: %{body.survival | health: 1.0}
    }
  end
end
