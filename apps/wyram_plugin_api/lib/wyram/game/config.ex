defmodule Wyram.Game.Config do
  @moduledoc "Validated game setup data compiled into a plugin catalog."

  alias Wyram.Block.Ref
  alias Wyram.Character.{Catalog, Definition, Model, Pose}
  alias Wyram.Plugin.Kind
  alias Wyram.WorldGen.Config, as: WorldGenConfig

  @enforce_keys [:models, :characters]
  defstruct [
    :models,
    :characters,
    poses: [],
    palette: nil,
    worldgen: nil,
    spawn: :configured
  ]

  @type palette :: %{surface: Ref.t(), soil: Ref.t(), rock: Ref.t()}
  @type t :: %__MODULE__{
          palette: palette() | nil,
          models: [Model.t()],
          poses: [Pose.t()],
          characters: [Definition.t()],
          worldgen: WorldGenConfig.t() | nil,
          spawn: :configured | :surface
        }

  @fields [:palette, :models, :poses, :characters, :worldgen, :spawn]
  @bone_fields [:name, :parent, :role, :pivot, :boxes]
  @box_fields [:center, :size, :color]

  @spec new(map()) :: {:ok, t()} | {:error, atom()}
  def new(attrs) when is_map(attrs) do
    palette = Map.get(attrs, :palette)
    models = Map.get(attrs, :models, [Model.fallback()])
    poses = Map.get(attrs, :poses, [])

    with :ok <- known_fields(attrs),
         :ok <- valid_generation(palette, Map.get(attrs, :worldgen)),
         :ok <- valid_worldgen(Map.get(attrs, :worldgen)),
         :ok <- valid_spawn(Map.get(attrs, :spawn, :configured)),
         characters = Map.get_lazy(attrs, :characters, fn -> default_characters(models) end),
         :ok <- valid_catalog(models, characters, poses) do
      {:ok,
       %__MODULE__{
         palette: palette,
         models: models,
         poses: poses,
         characters: characters,
         worldgen: Map.get(attrs, :worldgen),
         spawn: Map.get(attrs, :spawn, :configured)
       }}
    end
  end

  def new(_), do: {:error, :invalid_game_config}

  @spec new!(map()) :: t()
  def new!(%{profile: _}), do: raise(ArgumentError, Kind.removed_profile())

  def new!(attrs) do
    case new(attrs) do
      {:ok, config} -> config
      {:error, reason} -> raise ArgumentError, "invalid game configuration: #{reason}"
    end
  end

  @spec validate(term()) :: :ok | {:error, atom()}
  def validate(%__MODULE__{} = config) do
    if complete_struct?(config, __MODULE__) do
      with {:ok, _config} <- new(Map.from_struct(config)), do: :ok
    else
      {:error, :invalid_game_config}
    end
  end

  def validate(_), do: {:error, :invalid_game_config}

  def references(config),
    do:
      palette_references(config.palette) ++
        worldgen_references(config.worldgen) ++
        Enum.flat_map(config.characters, &Definition.references/1)

  defp palette_references(nil), do: []
  defp palette_references(palette), do: Map.values(palette)
  defp worldgen_references(nil), do: []
  defp worldgen_references(value), do: WorldGenConfig.references(value)
  defp valid_spawn(policy) when policy in [:configured, :surface], do: :ok
  defp valid_spawn(_), do: {:error, :invalid_spawn_policy}
  defp valid_worldgen(nil), do: :ok
  defp valid_worldgen(value), do: WorldGenConfig.validate(value)

  defp valid_catalog(models, characters, poses) do
    if bounded_structs?(models, Model) and bounded_structs?(characters, Definition) and
         complete_structs?(poses, Pose) and
         Enum.all?(models, &complete_model_maps?/1),
       do: Catalog.validate(models, characters, poses),
       else: {:error, :invalid_character_catalog}
  end

  defp complete_model_maps?(%Model{bones: bones}) when is_list(bones) do
    Enum.all?(bones, fn bone ->
      with true <- exact_map_fields?(bone, @bone_fields),
           boxes when is_list(boxes) <- Map.get(bone, :boxes) do
        Enum.all?(boxes, &exact_map_fields?(&1, @box_fields))
      else
        _ -> false
      end
    end)
  end

  defp complete_model_maps?(_), do: false

  defp exact_map_fields?(value, fields) when is_map(value),
    do: Enum.sort(Map.keys(value)) == Enum.sort(fields)

  defp exact_map_fields?(_, _), do: false

  defp bounded_structs?(values, module) do
    complete_structs?(values, module) and length(values) in 1..16
  end

  defp complete_structs?(values, module),
    do: is_list(values) and Enum.all?(values, &complete_struct?(&1, module))

  defp complete_struct?(value, module) when is_map(value) do
    Map.get(value, :__struct__) == module and
      Enum.sort(Map.keys(value)) == Enum.sort(Map.keys(module.__struct__()))
  end

  defp complete_struct?(_, _), do: false

  defp known_fields(attrs) do
    if Enum.all?(Map.keys(attrs), &(&1 in @fields)),
      do: :ok,
      else: {:error, :unknown_game_field}
  end

  defp valid_generation(nil, nil), do: {:error, :missing_generation}
  defp valid_generation(palette, nil), do: valid_palette(palette)
  defp valid_generation(nil, _worldgen), do: :ok
  defp valid_generation(_palette, _worldgen), do: {:error, :ambiguous_generation}

  defp valid_palette(palette) when is_map(palette) do
    if Enum.sort(Map.keys(palette)) == Enum.sort([:surface, :soil, :rock]) and
         Enum.all?(Map.values(palette), &valid_ref?/1),
       do: :ok,
       else: {:error, :invalid_palette}
  end

  defp valid_palette(_), do: {:error, :invalid_palette}

  defp valid_ref?(%Ref{plugin_id: plugin_id, local_id: local_id} = ref) do
    Map.keys(ref) |> Enum.sort() == [:__struct__, :local_id, :plugin_id] and
      match?({:ok, _}, Ref.new(plugin_id, local_id))
  end

  defp valid_ref?(_), do: false

  defp default_characters([%Model{id: id} | _]), do: [Definition.player(id)]
  defp default_characters(_), do: []
end
