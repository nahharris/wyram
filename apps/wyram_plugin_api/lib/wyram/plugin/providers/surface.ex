defmodule Wyram.Plugin.Providers.Surface do
  @moduledoc "Validates surfaces and lowers them to one value for each side of a block, or for all of it."
  @behaviour Wyram.Plugin.Provider
  alias Wyram.Capability.Surface
  alias Wyram.Plugin.{Diagnostic, SourceLocation}

  @upright [:north, :south, :east, :west]
  @sides [:top, :bottom | @upright]
  # Fields with a value for each side, and the lowest and highest value each can have.
  @per_side %{slipperiness: {0.0, 1.0}, bounciness: {0.0, 0.9}}
  # Fields with one value for the whole block, true or false. Catalogs from before such a field don't
  # have it, and then the block has the default.
  @whole [:hooks]
  # The same with a number, and the lowest and highest value.
  @amounts %{slowing: {0.0, 0.9}}
  @undivided @whole ++ Map.keys(@amounts)
  @fields Map.keys(@per_side) ++ @undivided

  @impl true
  def config_module, do: Surface
  @impl true
  def kinds, do: [:block]
  @impl true
  def config_schema do
    @per_side
    |> Map.new(fn {field, {low, high}} -> {field, {:per_side, low, high}} end)
    |> Map.merge(Map.new(@whole, &{&1, :boolean}))
    |> Map.merge(Map.new(@amounts, fn {field, {low, high}} -> {field, {:number, low, high}} end))
  end

  @impl true
  def owned_fields, do: %{surface: :exclusive}

  @impl true
  def validate(config, context) do
    with {:ok, _} <- lower(config, context), do: :ok
  end

  @impl true
  def lower(%Surface{} = config, context) do
    fields = Map.from_struct(config)

    case Map.keys(fields) -- @fields do
      [] -> lower_fields(fields, context)
      unknown -> invalid("unknown surface fields: #{inspect(unknown)}", context)
    end
  end

  def lower(_, context), do: invalid("surface config must be Wyram.Capability.Surface", context)

  @doc "The sides of a block."
  @spec sides() :: [Surface.side()]
  def sides, do: @sides

  @doc "What one side of a lowered surface feels like, by field. `nil` stands for no side."
  @spec felt(map() | nil, Surface.side() | nil) :: %{atom() => term()}
  def felt(nil, _side), do: %{}

  def felt(surface, side) do
    for {field, value} <- surface, side != nil or field in @undivided, into: %{} do
      {field, if(field in @undivided, do: value, else: Map.fetch!(value, side))}
    end
  end

  @doc "Whether a lowered surface has a valid value in every field, and for each side where it needs one."
  @spec valid_lowered?(term()) :: boolean()
  def valid_lowered?(surface) when is_map(surface) do
    Map.keys(surface) -- @fields == [] and
      Enum.all?(@whole, &is_boolean(Map.get(surface, &1, true))) and
      Enum.all?(@amounts, fn {field, range} -> within?(Map.get(surface, field, 0.0), range) end) and
      Enum.all?(@per_side, fn {field, range} ->
        sides = Map.get(surface, field)

        is_map(sides) and map_size(sides) == length(@sides) and
          Enum.all?(@sides, &within?(Map.get(sides, &1), range))
      end)
  end

  def valid_lowered?(_), do: false

  defp lower_fields(fields, context) do
    Enum.reduce_while(@fields, {:ok, %{surface: %{}}}, fn field, {:ok, lowered} ->
      case value(field, Map.fetch!(fields, field)) do
        {:ok, value} -> {:cont, {:ok, put_in(lowered, [:surface, field], value)}}
        {:error, message} -> {:halt, invalid(message, context)}
      end
    end)
  end

  defp value(field, value) when field in @whole and is_boolean(value), do: {:ok, value}

  defp value(field, value) when field in @whole,
    do: {:error, "#{field} must be true or false for the whole block, got #{inspect(value)}"}

  defp value(field, value) when is_map_key(@amounts, field) do
    range = Map.fetch!(@amounts, field)

    if within?(value, range),
      do: {:ok, value / 1},
      else: {:error, "#{field} #{takes(value, range)}"}
  end

  defp value(field, value), do: sides(field, value, Map.fetch!(@per_side, field))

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
