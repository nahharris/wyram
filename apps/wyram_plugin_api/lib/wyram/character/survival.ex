defmodule Wyram.Character.Survival do
  @moduledoc "One survival update per settled simulation step."
  alias Wyram.Ability.Land
  alias Wyram.Character.{Breath, State}

  def advance(%{play_mode: :creative} = body, _, _), do: body

  def advance(body, input, submerged) do
    {body, drowning} = Breath.advance(body, input, submerged)
    resolve(body, Land.harm(body) + drowning)
  end

  defp resolve(body, harm) when harm > 0 do
    body = %{body | harm_sequence: body.sequence}
    health = body.survival.health - harm
    if health <= 0, do: return_to_start(body), else: put_in(body.survival.health, health)
  end

  # No wall clock or fractional timer to carry across Creative or a restart.
  defp resolve(%{survival: %{health: health}} = body, _) when health < 1.0,
    do: put_in(body.survival.health, min(1.0, health + State.tick_ms() / 80_000))

  defp resolve(body, _), do: body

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
        survival: %{body.survival | health: 1.0, breath: 1.0}
    }
  end
end
