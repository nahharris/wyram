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

  def view_radius(value \\ System.get_env("WYRAM_NEAR_VIEW_RADIUS")) do
    case Integer.parse(value || "11") do
      {radius, ""} when radius in 1..11 -> radius
      _ -> 11
    end
  end

  @doc "The chunks to load around a center, from the lowest to the highest block of the world."
  @spec keys(key(), {integer(), integer()}, pos_integer(), shape()) :: [key()]
  def keys({cx, cy, cz}, {low, high}, radius, shape) do
    {low, high} = {Integer.floor_div(low, 16), Integer.floor_div(high, 16)}

    layers =
      case shape do
        :ball -> max(low, cy - radius)..min(high, cy + radius)//1
        :columns -> low..high
      end

    keys =
      for x <- (cx - radius)..(cx + radius),
          z <- (cz - radius)..(cz + radius),
          y <- layers,
          loaded?(shape, {x - cx, y - cy, z - cz}, radius),
          distance = (x - cx) * (x - cx) + (y - cy) * (y - cy) + (z - cz) * (z - cz),
          do: {distance, y, x, z}

    keys |> Enum.sort() |> Enum.map(fn {_, y, x, z} -> {x, y, z} end)
  end

  defp loaded?(:ball, {x, y, z}, radius), do: x * x + y * y + z * z <= radius * radius
  defp loaded?(:columns, {x, _, z}, radius), do: x * x + z * z <= radius * radius
end
