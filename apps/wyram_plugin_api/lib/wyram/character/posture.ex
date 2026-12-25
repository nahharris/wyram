defmodule Wyram.Character.Posture do
  @moduledoc "Posture changes keep the feet in place and need room for the whole body to get taller."

  alias Wyram.Character.Contact

  @doc "The creature in another posture of its body, and the room it needs for that."
  def change(body, posture) do
    {height, eye} = Map.fetch!(body.body.postures, posture)
    wanted = %{body | posture: posture, height: height, eye_height: eye}
    {wanted, {body.position, {0.0, 0.0, 0.0}, body.radius, height}}
  end

  @doc "The creature that wants another posture if it has room, or as it is."
  def approve(body, wanted, result) do
    if wanted.height <= body.height or clear?(result), do: wanted, else: body
  end

  defp clear?(result), do: result |> Contact.new({0.0, 0.0, 0.0}) |> Contact.clear?()
end
