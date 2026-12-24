defmodule Wyram.Engine.DistantWire do
  @moduledoc "Versioned batches of distant tiles. Native code defines the column format."

  def encode(tiles) when length(tiles) <= 16,
    do: [<<"WYD1", length(tiles)::16>> | Enum.map(tiles, &encode_tile/1)]

  defp encode_tile({{cell, x, z}, data}),
    do: [<<cell::8, x::signed-32, z::signed-32, byte_size(data)::32>>, data]
end
