defmodule Wyram.Character.Settings do
  @moduledoc """
  Rules for the settings of bodies and abilities, with errors that name the setting.

  A rule is one of `{:number, min, max}`, `{:integer, min, max}`, `:boolean`, `{:one_of, values}`,
  `{:some, names, rules}` or `{:ability, module}`. Both limits are included. The fourth one is a map with
  some of the names. Under each is a map with some of the settings that have `rules`, a keyword list. The
  last one is nil or the settings of that ability, for an ability that uses another one.
  """

  @type rule ::
          {:number, number(), number()}
          | {:integer, integer(), integer()}
          | :boolean
          | {:one_of, [term()]}
          | {:some, [atom()], [{atom(), rule()}]}
          | {:ability, module()}

  @doc "Fill in defaults, and reject settings the module doesn't have."
  @spec build!(module(), map()) :: struct()
  def build!(module, fields) do
    known = module.__struct__() |> Map.from_struct() |> Map.keys()

    case Map.keys(fields) -- known do
      [] ->
        struct!(module, fields)

      unknown ->
        raise ArgumentError,
              "#{inspect(module)} has no setting #{Enum.map_join(unknown, ", ", &inspect/1)}; " <>
                "it has #{Enum.map_join(Enum.sort(known), ", ", &inspect/1)}"
    end
  end

  @doc "Check settings against their rules. `others` are fields that the caller checks."
  @spec check(struct(), [{atom(), {term(), rule()}}], [atom()]) :: :ok | {:error, String.t()}
  def check(%module{} = settings, rules, others \\ []) do
    names = [:__struct__ | Keyword.keys(rules)] ++ others

    if Enum.sort(Map.keys(settings)) == Enum.sort(names) do
      Enum.find_value(rules, :ok, &broken(module, Map.fetch!(settings, elem(&1, 0)), &1))
    else
      {:error, "#{inspect(module)}: its settings don't match this version of the module"}
    end
  end

  defp broken(module, value, {name, {_default, rule}}) do
    if not valid?(value, rule),
      do: {:error, "#{inspect(module)}: #{name} must be #{describe(rule)}, got #{inspect(value)}"}
  end

  defp valid?(value, {:number, min, max}),
    do: is_number(value) and value >= min and value <= max

  defp valid?(value, {:integer, min, max}),
    do: is_integer(value) and value >= min and value <= max

  defp valid?(value, :boolean), do: is_boolean(value)
  defp valid?(value, {:one_of, values}), do: value in values

  defp valid?(nil, {:ability, _}), do: true

  defp valid?(value, {:ability, module}),
    do: is_struct(value, module) and Wyram.Ability.validate(value) == :ok

  defp valid?(value, {:some, names, rules}) do
    is_map(value) and
      Enum.all?(value, fn {name, fields} ->
        name in names and is_map(fields) and not is_struct(fields) and
          Enum.all?(fields, fn {field, value} ->
            rule = is_atom(field) && rules[field]
            rule && valid?(value, rule)
          end)
      end)
  end

  defp describe({:number, min, max}), do: "a number from #{min} to #{max}"
  defp describe({:integer, min, max}), do: "a whole number from #{min} to #{max}"
  defp describe(:boolean), do: "true or false"
  defp describe({:one_of, values}), do: "one of #{list(values)}"

  defp describe({:ability, module}), do: "nil or valid settings of #{inspect(module)}"

  defp describe({:some, names, rules}) do
    rules = Enum.map_join(rules, "; ", fn {name, rule} -> "#{name}: #{describe(rule)}" end)
    "a map with some of #{list(names)}, and for each a map with some of these settings (#{rules})"
  end

  defp list(values), do: Enum.map_join(values, ", ", &inspect/1)
end
