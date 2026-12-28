defmodule Wyram.Character.Catalog do
  @moduledoc "Validate bounded original rigs, poses and character definitions in compiled game configuration."
  alias Wyram.Character.{Definition, Model, Pose}

  @max_poses 1024

  def validate(models, definitions, poses \\ []) do
    valid =
      bounded?(models) and bounded?(definitions) and
        is_list(poses) and length(poses) <= @max_poses and
        Enum.all?(models, &(Model.validate(&1) == :ok)) and
        Enum.all?(definitions, &Definition.valid?/1) and
        Enum.all?(poses, &(Pose.validate(&1) == :ok))

    if valid and bindings?(models, definitions, poses),
      do: :ok,
      else: {:error, :invalid_character_catalog}
  end

  defp bounded?(list), do: is_list(list) and length(list) in 1..16

  defp bindings?(models, definitions, poses) do
    model_ids = Enum.map(models, & &1.id)
    ids = Enum.map(definitions, & &1.id)
    pose_ids = Enum.map(poses, & &1.id)

    unique?(model_ids) and unique?(ids) and unique?(pose_ids) and
      "player" in ids and Enum.all?(definitions, &(&1.model in model_ids)) and
      Enum.all?(definitions, fn definition ->
        Enum.all?(pose_ids(definition), &(&1 in pose_ids))
      end)
  end

  @doc false
  # The poses that a creature shows, also with the style of its hands and of its weapon.
  def pose_ids(definition) do
    styles = [definition.style, definition.weapon && definition.weapon.style]

    Enum.flat_map([definition | Enum.reject(styles, &is_nil/1)], &Map.values(&1.poses))
  end

  defp unique?(ids), do: length(Enum.uniq(ids)) == length(ids)
end
