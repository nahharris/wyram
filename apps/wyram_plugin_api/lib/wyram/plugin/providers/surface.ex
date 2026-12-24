defmodule Wyram.Plugin.Providers.Surface do
  @moduledoc "Validates surfaces and lowers them to one value for each side of a block."
  @behaviour Wyram.Plugin.Provider
  alias Wyram.Capability.Surface
  alias Wyram.Plugin.{Diagnostic, SourceLocation}

  @upright [:north, :south, :east, :west]
  @sides [:top, :bottom | @upright]
  # Fields with a value for each side, and the lowest and highest value each can have.
  @per_side %{slipperiness: {0.0, 1.0}, bounciness: {0.0, 0.9}}

  @impl true
  def config_module, do: Surface
  @impl true
  def kinds, do: [:block]
  @impl true
  def config_schema,
    do: Map.new(@per_side, fn {field, {low, high}} -> {field, {:per_side, low, high}} end)

  @impl true
  def owned_fields, do: %{surface: :exclusive}

  @impl true
  def validate(config, context) do
    with {:ok, _} <- lower(config, context), do: :ok
  end

  @impl true
  def lower(%Surface{} = config, context) do
    fields = Map.from_struct(config)

    case Map.keys(fields) -- Map.keys(@per_side) do
      [] -> lower_fields(fields, context)
      unknown -> invalid("unknown surface fields: #{inspect(unknown)}", context)
    end
  end

  def lower(_, context), do: invalid("surface config must be Wyram.Capability.Surface", context)

  @doc "The sides of a block, which every field of a lowered surface has a value for."
  @spec sides() :: [Surface.side()]
  def sides, do: @sides

  @doc "Whether a lowered surface has a valid value for each side in every field."
  @spec valid_lowered?(term()) :: boolean()
  def valid_lowered?(surface) when is_map(surface) and map_size(surface) == map_size(@per_side) do
    Enum.all?(@per_side, fn {field, range} ->
      sides = Map.get(surface, field)

      is_map(sides) and map_size(sides) == length(@sides) and
        Enum.all?(@sides, &within?(Map.get(sides, &1), range))
    end)
  end

  def valid_lowered?(_), do: false

  defp lower_fields(fields, context) do
    Enum.reduce_while(@per_side, {:ok, %{surface: %{}}}, fn {field, range}, {:ok, lowered} ->
      case sides(field, Map.fetch!(fields, field), range) do
        {:ok, sides} -> {:cont, {:ok, put_in(lowered, [:surface, field], sides)}}
        {:error, message} -> {:halt, invalid(message, context)}
      end
    end)
  end

  defp sides(field, values, range) when is_map(values) do
    problem =
      Enum.find_value(values, fn {side, value} ->
        cond do
          side not in [:side | @sides] ->
            "#{field}: unknown side #{inspect(side)}; " <>
              "use top, bottom, side, north, south, east or west"

          not within?(value, range) ->
            "#{field}: #{side} #{takes(value, range)}"

          true ->
            nil
        end
      end)

    if problem do
      {:error, problem}
    else
      default = Map.fetch!(%Surface{}, field)
      upright = Map.get(values, :side, default)

      {:ok,
       Map.new(@sides, fn side ->
         {side, Map.get(values, side, if(side in @upright, do: upright, else: default)) / 1}
       end)}
    end
  end

  defp sides(field, value, range) do
    if within?(value, range),
      do: {:ok, Map.new(@sides, &{&1, value / 1})},
      else: {:error, "#{field} #{takes(value, range)}"}
  end

  defp within?(value, {low, high}), do: is_number(value) and value >= low and value <= high

  defp takes(value, {low, high}),
    do: "must be a number from #{low} to #{high}, got #{inspect(value)}"

  defp invalid(message, context) do
    source =
      case context do
        %{source: %SourceLocation{} = source} -> source
        _ -> nil
      end

    source =
      if source && SourceLocation.valid?(source),
        do: source,
        else: %SourceLocation{file: "<plugin>", line: 1}

    {:error, [Diagnostic.new!(:invalid_surface, message, source)]}
  end
end
