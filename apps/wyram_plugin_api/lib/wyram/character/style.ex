defmodule Wyram.Character.Style do
  @moduledoc """
  A way to fight: the abilities that a creature has only with a certain weapon, or with empty hands.

  - `abilities` run before all others of the creature, so that their poses show during any action.
    `Wyram.Ability.Punch` gives the light strike and `Wyram.Ability.Kick` the heavy one, and a plugin can
    bring its own.
  - `poses` says which `Wyram.Character.Pose` a name stands for with this style. It comes before the `poses`
    of the creature.

  A `Wyram.Character.Weapon` has one, and the `style` of a `Wyram.Character.Definition` is that of its empty
  hands.
  """
  alias Wyram.Ability

  @max_abilities 4
  @max_poses 64

  defstruct id: nil, abilities: [], poses: %{}

  @type t :: %__MODULE__{
          id: String.t(),
          abilities: [Ability.settings()],
          poses: %{String.t() => String.t()}
        }

  @doc "Check a style. Errors name the ability that is wrong."
  @spec validate(term()) :: :ok | {:error, String.t()}
  def validate(%__MODULE__{abilities: abilities} = style) do
    cond do
      not label?(style.id) ->
        {:error, "invalid style id"}

      not (is_list(abilities) and length(abilities) <= @max_abilities) ->
        {:error, "the abilities of a style must be a list of at most #{@max_abilities} abilities"}

      not poses?(style.poses) ->
        {:error, "poses must be at most #{@max_poses} names of poses"}

      true ->
        validate_abilities(abilities)
    end
  end

  def validate(_), do: {:error, "invalid style"}

  @doc false
  # Whether a creature can have these abilities together.
  def validate_abilities(abilities) do
    with nil <- Enum.find_value(abilities, &ability_error/1) do
      modules = Enum.map(abilities, & &1.__struct__)

      case modules -- Enum.uniq(modules) do
        [] -> Ability.validate_together(abilities)
        [module | _] -> {:error, "#{inspect(module)} is listed more than once"}
      end
    end
  end

  defp ability_error(ability) do
    with :ok <- Ability.validate(ability), do: nil
  end

  @doc false
  def abilities(nil), do: []
  def abilities(%__MODULE__{abilities: abilities}), do: abilities

  @doc false
  def poses?(poses) when is_map(poses) and map_size(poses) <= @max_poses,
    do: Enum.all?(poses, fn {name, id} -> label?(name) and label?(id) end)

  def poses?(_), do: false

  defp label?(v), do: is_binary(v) and byte_size(v) in 1..64 and String.valid?(v)
end
