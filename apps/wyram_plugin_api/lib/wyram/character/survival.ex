defmodule Wyram.Character.Survival do
  @moduledoc "One survival update per settled simulation step."
  alias Wyram.Ability.Land
  alias Wyram.Character.State

  def advance(%{play_mode: :creative} = body), do: body

  def advance(body) do
    resolve(body, Land.harm(body) + lava_harm(body.contact))
  end

  # Charge only the settled contact. A stored burn would outlive a retreat.
  defp lava_harm(%{immersion: %{liquid: "wyram:lava", part: part}}),
    do: part * State.tick_ms() / 3_000

  defp lava_harm(_), do: 0.0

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
        survival: %{body.survival | health: 1.0}
    }
  end
end
