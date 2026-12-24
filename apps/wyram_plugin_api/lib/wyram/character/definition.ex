defmodule Wyram.Character.Definition do
  @moduledoc """
  Which creature a character is, how it looks and where it starts.

  A creature is a `body` with `abilities`, in the order in which they run. A flat `profile` is the
  older way to say the same.

  `poses` says which `Wyram.Character.Pose` a name stands for when an ability of this creature asks
  for it with `Wyram.Character.Turn.pose/3`. A name that is missing shows a standard pose.
  """
  alias Wyram.Ability
  alias Wyram.Character.{Body, Profile}

  @max_abilities 16
  @max_poses 64

  defstruct id: "player",
            model: "default",
            profile: nil,
            body: nil,
            abilities: [],
            poses: %{},
            position: {0.5, 71.38, 0.5},
            yaw: 0.0,
            pitch: -0.15

  @type t :: %__MODULE__{
          id: String.t(),
          model: String.t(),
          profile: Profile.t() | nil,
          body: Body.t() | nil,
          abilities: [Ability.settings()],
          poses: %{String.t() => String.t()},
          position: {number(), number(), number()},
          yaw: number(),
          pitch: number()
        }
  def player(profile, model \\ "default"), do: %__MODULE__{profile: profile, model: model}

  @spec valid?(term()) :: boolean()
  def valid?(definition), do: validate(definition) == :ok

  @doc "Check a definition. Errors name the ability or the part of the body that is wrong."
  @spec validate(term()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{} = d) do
    cond do
      not (label?(d.id) and label?(d.model) and position?(d.position) and
             is_number(d.yaw) and abs(d.yaw) <= 1000 and is_number(d.pitch) and
               abs(d.pitch) <= 1.55) ->
        {:error, "invalid character id, model or starting place"}

      not poses?(d.poses) ->
        {:error, "poses must be at most #{@max_poses} names of poses"}

      true ->
        validate_creature(d)
    end
  end

  def validate(_), do: {:error, "invalid character definition"}

  defp validate_creature(%{profile: nil, body: body, abilities: abilities}) do
    with :ok <- Body.validate(body), do: validate_abilities(abilities)
  end

  defp validate_creature(%{profile: profile, body: nil, abilities: []}) do
    with {:error, _} <- Profile.validate(profile), do: {:error, "invalid character profile"}
  end

  defp validate_creature(_), do: {:error, "a character has a profile or a body, not both"}

  defp validate_abilities(abilities)
       when is_list(abilities) and length(abilities) <= @max_abilities do
    with nil <- Enum.find_value(abilities, &ability_error/1) do
      modules = Enum.map(abilities, & &1.__struct__)

      case modules -- Enum.uniq(modules) do
        [] -> :ok
        [module | _] -> {:error, "#{inspect(module)} is listed more than once"}
      end
    end
  end

  defp validate_abilities(_),
    do: {:error, "abilities must be a list of at most #{@max_abilities} abilities"}

  defp ability_error(ability) do
    with :ok <- Ability.validate(ability), do: nil
  end

  defp poses?(poses) when is_map(poses) and map_size(poses) <= @max_poses,
    do: Enum.all?(poses, fn {name, id} -> label?(name) and label?(id) end)

  defp poses?(_), do: false

  defp label?(v), do: is_binary(v) and byte_size(v) in 1..64 and String.valid?(v)
  defp position?({x, y, z}), do: Enum.all?([x, y, z], &(is_number(&1) and abs(&1) <= 1_000_000))
  defp position?(_), do: false
end
