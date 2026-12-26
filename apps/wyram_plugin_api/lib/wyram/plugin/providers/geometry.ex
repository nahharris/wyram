defmodule Wyram.Plugin.Providers.Geometry do
  @moduledoc "Validates and lowers supported block geometry."
  @behaviour Wyram.Plugin.Provider

  alias Wyram.Capability.Geometry
  alias Wyram.Plugin.{Diagnostic, SourceLocation}
  alias Wyram.Plugin.Providers.Tags
  alias Wyram.Shape.{Connecting, Cube, GroundCover, Layer, Spray}

  @impl true
  def config_module, do: Geometry

  @impl true
  def kinds, do: [:block]

  @impl true
  def config_schema, do: %{shape: {:one_of, [Cube, Connecting, GroundCover, Layer, Spray]}}

  @impl true
  def owned_fields, do: %{geometry: :exclusive}

  @impl true
  def validate(%Geometry{shape: %Connecting{} = shape} = config, context) do
    cond do
      shape.width not in 1..7 ->
        invalid(config, context, "connecting core width must be an integer from 1 to 7 pixels")

      not Tags.valid?(shape.holds) ->
        invalid(config, context, "holds must list plugin:tag names")

      true ->
        validate_fields(config, [:shape], context)
    end
  end

  def validate(%Geometry{shape: %Layer{} = shape} = config, context) do
    if shape.height in 1..7 and map_size(shape) == 2,
      do: validate_fields(config, [:shape], context),
      else: invalid(config, context, "layer height must be an integer from 1 to 7 eighths")
  end

  def validate(%Geometry{shape: shape} = config, context) do
    if plain?(shape),
      do: validate_fields(config, [:shape], context),
      else:
        invalid(
          config,
          context,
          "geometry shape must be Wyram.Shape.Cube, Connecting, GroundCover, Layer or Spray"
        )
  end

  def validate(config, context),
    do: invalid(config, context, "geometry config must be Wyram.Capability.Geometry")

  @impl true
  def lower(%Geometry{} = config, context) do
    with :ok <- validate(config, context) do
      case config.shape do
        %Connecting{width: width, holds: holds} ->
          {:ok, %{geometry: %{primitive: :connecting, width: width, holds: holds}}}

        %Layer{height: height} ->
          {:ok, %{geometry: %{primitive: :layer, height: height}}}

        %GroundCover{} ->
          {:ok, %{geometry: %{primitive: :ground_cover}}}

        %Spray{} ->
          {:ok, %{geometry: %{primitive: :spray}}}

        %Cube{} ->
          {:ok, %{geometry: %{primitive: :cube}}}
      end
    end
  end

  def lower(config, context),
    do: invalid(config, context, "geometry config must be Wyram.Capability.Geometry")

  defp validate_fields(config, allowed, context) do
    case unknown_fields(config, allowed) do
      [] ->
        :ok

      fields ->
        {:error,
         [
           diagnostic(
             :unknown_config_field,
             "unknown geometry fields: #{inspect(fields)}",
             context[:source]
           )
         ]}
    end
  end

  defp invalid(config, context, message) do
    case unknown_fields(config, [:shape]) do
      [] ->
        {:error, [diagnostic(:invalid_geometry, message, context[:source])]}

      fields ->
        {:error,
         [
           diagnostic(
             :unknown_config_field,
             "unknown geometry fields: #{inspect(fields)}",
             context[:source]
           )
         ]}
    end
  end

  defp unknown_fields(%{__struct__: Geometry} = config, allowed),
    do: Map.keys(config) -- [:__struct__ | allowed]

  defp unknown_fields(config, allowed) when is_map(config), do: Map.keys(config) -- allowed
  defp unknown_fields(_config, _allowed), do: []

  # Shapes without settings.
  defp plain?(%module{} = shape) when module in [Cube, GroundCover, Spray],
    do: map_size(shape) == 1

  defp plain?(_), do: false

  defp diagnostic(code, message, %SourceLocation{} = source),
    do:
      Diagnostic.new!(
        code,
        message,
        if(SourceLocation.valid?(source), do: source, else: fallback_source())
      )

  defp diagnostic(code, message, _source), do: Diagnostic.new!(code, message, fallback_source())

  defp fallback_source, do: %Wyram.Plugin.SourceLocation{file: "<plugin>", line: 1}
end
