defmodule Wyram.Plugin.Descriptor do
  @moduledoc "Shared compiler/runtime contract for supported native block descriptors."

  alias Wyram.Block.{Icon, Texture}
  alias Wyram.Plugin.Providers.{Surface, Tags}

  @spec valid?(term()) :: boolean()
  def valid?(descriptor) when is_map(descriptor) do
    required = [:geometry, :collision, :material]

    Enum.all?(required, &Map.has_key?(descriptor, &1)) and
      Enum.all?(descriptor, fn {field, value} -> valid_field?(field, value) end) and
      descriptor.collision.primitive in collisions(descriptor.geometry.primitive) and
      (descriptor.geometry.primitive not in [:spray, :ground_cover] or
         descriptor.material.mode != :blended) and
      (not Map.has_key?(descriptor, :liquid) or
         (descriptor.geometry.primitive == :cube and descriptor.collision == %{primitive: :none}))
  end

  def valid?(_), do: false

  # What each shape can be for bodies.
  defp collisions(:cube), do: [:cube, :none]
  defp collisions(shape) when shape in [:spray, :ground_cover], do: [:none]
  defp collisions(shape), do: [shape]

  @spec valid_field?(atom(), term()) :: boolean()
  def valid_field?(:geometry, %{primitive: primitive} = value)
      when primitive in [:cube, :spray, :ground_cover],
      do: map_size(value) == 1

  def valid_field?(:geometry, %{primitive: :layer, height: height} = value),
    do: map_size(value) == 2 and height in 1..7

  def valid_field?(:geometry, %{primitive: :connecting, width: width, holds: holds} = value),
    do: map_size(value) == 3 and width in 1..7 and Tags.valid?(holds)

  def valid_field?(:tags, names), do: Tags.valid?(names)

  def valid_field?(:collision, %{primitive: primitive} = value)
      when primitive in [:cube, :none, :connecting, :layer], do: map_size(value) == 1

  def valid_field?(:material, %{texture: texture} = value) do
    Texture.valid_packed?(texture) and valid_field?(:material, Map.delete(value, :texture))
  end

  def valid_field?(:material, %{icon: icon} = value) do
    Icon.valid_packed?(icon) and valid_field?(:material, Map.delete(value, :icon))
  end

  def valid_field?(:material, %{color: color, mode: mode} = value) do
    valid_rgb?(color) and valid_material_mode?(mode, value)
  end

  def valid_field?(:liquid, %{flow_ms: ms, max_level: level} = value) do
    # Catalogs from before thickness and buoyancy hold a liquid like water.
    like_water = Map.merge(%{thickness: 1.0, buoyancy: 1.0}, value)

    map_size(like_water) == 4 and is_integer(ms) and ms in 100..5000 and
      is_integer(level) and level in 1..7 and
      within?(like_water.thickness, 0.1, 20) and within?(like_water.buoyancy, 0, 10)
  end

  def valid_field?(:surface, value), do: Surface.valid_lowered?(value)

  def valid_field?(_, _), do: false

  defp valid_material_mode?(:blended, %{opacity: opacity} = value),
    do: map_size(value) == 3 and is_integer(opacity) and opacity in 1..254

  defp valid_material_mode?(mode, value) when mode in [:opaque, :emissive],
    do: map_size(value) == 2

  defp valid_material_mode?(_, _), do: false
  defp within?(value, min, max), do: is_number(value) and value >= min and value <= max
  defp valid_rgb?({r, g, b}), do: Enum.all?([r, g, b], &(is_integer(&1) and &1 in 0..255))
  defp valid_rgb?(_), do: false
end
