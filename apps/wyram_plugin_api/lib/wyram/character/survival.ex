defmodule Wyram.Character.Survival do
  @moduledoc "One survival update per settled simulation step."
  alias Wyram.Ability.Land
  alias Wyram.Character.{Breath, Contact, Hit, Needs, State}

  # `hits` are those that the abilities of the creature left of what it took in this step.
  def advance(%{play_mode: :creative} = body, _, _, _hits), do: body

  def advance(body, input, submerged, hits) do
    {body, drowning} = Breath.advance(body, input, submerged)
    harm = Land.harm(body) + burn_harm(body) + drowning + Hit.harm(hits)
    body |> resolve(harm) |> Needs.advance()
  end

  # Charge only the settled contact. A stored burn would outlive a retreat.
  defp burn_harm(%{liquids: %{burn: id}, contact: %{immersion: %{liquid: id, part: part}}})
       when is_binary(id),
       do: part * State.tick_ms() / 3_000

  defp burn_harm(_), do: 0.0

  defp resolve(body, harm) when harm > 0 do
    body = %{body | harm_sequence: body.sequence}

    case left(body.survival.health, harm) do
      nil -> %{body | respawn: 0}
      health -> put_in(body.survival.health, health)
    end
  end

  defp resolve(body, _), do: Needs.recover(body)

  @doc false
  # The health that is left after this harm, or nil when it takes all of it.
  # `verification/lean/Harm.lean` proves it as it stands.
  def left(health, harm) do
    rest = health - harm
    if rest > 0, do: rest, else: nil
  end

  # Check a bounded column per tick. A blocked or flooded start can change
  # while the player is away. Missing terrain never authorizes a return.
  def respawn(%{respawn: nil} = body, _), do: body

  def respawn(%{start: {x, y, z}, respawn: offset} = body, collision) do
    {height, _} = body.body.postures.stand

    queries =
      for n <- offset..(offset + 15),
          y + n <= 1.0e6,
          do: {{x, y + n, z}, {0.0, 0.0, 0.0}, body.radius, height}

    with {:ok, results} <- collision.(queries),
         contacts = Enum.map(results, &Contact.new(&1, {0.0, 0.0, 0.0})),
         nil <- Enum.find(contacts, &dry_room?/1) do
      next = if queries == [] or Enum.any?(contacts, & &1.unavailable), do: 0, else: offset + 16
      %{body | respawn: next, unavailable: true}
    else
      %Contact{position: position} -> return_to_start(body, position)
      {:error, _} -> %{body | unavailable: true}
    end
  end

  defp dry_room?(contact), do: Contact.clear?(contact) and is_nil(contact.immersion)

  defp return_to_start(body, position) do
    {height, eye} = body.body.postures.stand
    fresh = State.teleport(body, position, {body.yaw, body.pitch}, body.epoch + 1)

    %{
      fresh
      | sequence: body.sequence,
        respawn: nil,
        posture: :stand,
        last_posture: :stand,
        height: height,
        eye_height: eye,
        survival: %{body.survival | health: 1.0, breath: 1.0}
    }
  end
end
