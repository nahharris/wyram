defmodule Wyram.Engine.ChunkStream do
  @moduledoc """
  The chunks loaded around the player, nearest first.

  Worlds with distant terrain load a ball. Its size does not depend on the height of the
  world. Other worlds have nothing to show beyond the loaded chunks, so they load a circle
  of full columns.
  """

  @type shape :: :ball | :columns
  @type key :: {integer(), integer(), integer()}

  def forget_packets(keys, 1) do
    keys
    |> Enum.chunk_every(16)
    |> Enum.map(fn batch -> %{type: "forget_chunks", keys: Enum.map(batch, &Tuple.to_list/1)} end)
  end

  def forget_packets(keys, _protocol),
    do: Enum.map(keys, &%{type: "forget", key: Tuple.to_list(&1)})

  if Mix.env() == :prod do
    def view_radius, do: 11
  else
    def view_radius, do: view_radius(System.get_env("WYRAM_NEAR_VIEW_RADIUS"))
  end

  def view_radius(value) do
    case Integer.parse(value || "11") do
      {radius, ""} when radius in 1..11 -> radius
      _ -> 11
    end
  end

  @doc "The chunks to load around a center, from the lowest to the highest block of the world."
  @spec keys(key(), {integer(), integer()}, pos_integer(), shape()) :: [key()]
  def keys({cx, cy, cz} = center, bounds, radius, shape) do
    {{west, east}, {bottom, top}, {north, south}} = box(shape, center, bounds, radius)

    keys =
      for x <- west..east//1,
          z <- north..south//1,
          y <- bottom..top//1,
          loaded?(shape, {x - cx, y - cy, z - cz}, radius),
          distance = (x - cx) * (x - cx) + (y - cy) * (y - cy) + (z - cz) * (z - cz),
          do: {distance, y, x, z}

    keys |> Enum.sort() |> Enum.map(fn {_, y, x, z} -> {x, y, z} end)
  end

  # First and last chunk along each axis that may be loaded. `verification/lean/Near.lean`
  # proves that this and `loaded?/3` give the ball that the client expects in `place.rs`.
  defp box(shape, {cx, cy, cz}, {low, high}, radius) do
    {low, high} = {Integer.floor_div(low, 16), Integer.floor_div(high, 16)}

    layers =
      case shape do
        :ball -> {max(low, cy - radius), min(high, cy + radius)}
        :columns -> {low, high}
      end

    {{cx - radius, cx + radius}, layers, {cz - radius, cz + radius}}
  end

  defp loaded?(:ball, {x, y, z}, radius), do: x * x + y * y + z * z <= radius * radius
  defp loaded?(:columns, {x, _, z}, radius), do: x * x + z * z <= radius * radius

  @doc "Keep a sent chunk through a swing of up to two chunks, without loading the margin."
  @spec keep?(shape(), key(), key(), pos_integer()) :: boolean()
  def keep?(shape, {x, y, z}, {cx, cy, cz}, radius),
    do: loaded?(shape, {x - cx, y - cy, z - cz}, radius + 2)
end
