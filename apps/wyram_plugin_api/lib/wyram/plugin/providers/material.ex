defmodule Wyram.Plugin.Providers.Material do
  @moduledoc "Validates and lowers supported block material settings."
  @behaviour Wyram.Plugin.Provider

  alias Wyram.Block.Texture
  alias Wyram.Capability.Material
  alias Wyram.Plugin.{Diagnostic, SourceLocation}

  @modes [:opaque, :blended, :emissive]

  @impl true
  def config_module, do: Material

  @impl true
  def kinds, do: [:block]

  @impl true
  def config_schema,
    do: %{
      color: :rgb8,
      texture: {:struct, Texture},
      mode: {:one_of, @modes},
      opacity: {:integer, 1..255}
    }

  @impl true
  def owned_fields, do: %{material: :exclusive}

  @impl true
  def validate(%Material{color: color, mode: mode} = config, context) do
    cond do
      unknown_fields(config) != [] ->
        invalid(
          :unknown_config_field,
          "unknown material fields: #{inspect(unknown_fields(config))}",
          context
        )

      not valid_rgb?(color) and not (color == nil and config.texture != nil) ->
        invalid(
          :invalid_material_color,
          "material color must be an RGB tuple of integers from 0 to 255",
          context
        )

      mode not in @modes ->
        invalid(
          :unsupported_material_mode,
          "material mode must be opaque, blended or emissive",
          context
        )

      not valid_opacity?(config) ->
        invalid(
          :invalid_material_opacity,
          "blended opacity must be 1..254; opaque and emissive require 255",
          context
        )

      true ->
        validate_texture(config.texture, context)
    end
  end

  def validate(config, context),
    do:
      invalid(
        :invalid_material,
        "material config must be Wyram.Capability.Material",
        context,
        inspect(config)
      )

  @impl true
  def lower(%Material{color: color, mode: mode} = config, context) do
    with :ok <- validate(config, context) do
      material = config.texture |> textured() |> Map.put(:mode, mode)
      material = if color, do: Map.put(material, :color, color), else: material

      material =
        if mode == :blended, do: Map.put(material, :opacity, config.opacity), else: material

      {:ok, %{material: material}}
    end
  end

  def lower(config, context), do: validate(config, context)

  defp unknown_fields(config),
    do: Map.keys(config) -- [:__struct__, :color, :texture, :mode, :opacity]

  defp validate_texture(nil, _context), do: :ok

  defp validate_texture(texture, context) do
    case Texture.pack(texture) do
      {:ok, _} -> :ok
      {:error, message} -> invalid(:invalid_material_texture, message, context)
    end
  end

  defp textured(nil), do: %{}

  defp textured(texture) do
    {:ok, packed} = Texture.pack(texture)
    %{texture: packed, color: Texture.average(packed.top)}
  end

  defp valid_opacity?(%Material{mode: :blended, opacity: opacity}),
    do: is_integer(opacity) and opacity in 1..254

  defp valid_opacity?(%Material{opacity: opacity}), do: opacity == 255

  defp valid_rgb?({r, g, b}),
    do: Enum.all?([r, g, b], &(is_integer(&1) and &1 >= 0 and &1 <= 255))

  defp valid_rgb?(_), do: false

  defp invalid(code, message, context, detail \\ nil) do
    message = if detail, do: message <> ": " <> detail, else: message
    {:error, [Diagnostic.new!(code, message, source(context))]}
  end

  defp source(%{source: %SourceLocation{} = source}) do
    if SourceLocation.valid?(source), do: source, else: source(%{})
  end

  defp source(_context), do: %Wyram.Plugin.SourceLocation{file: "<plugin>", line: 1}
end
