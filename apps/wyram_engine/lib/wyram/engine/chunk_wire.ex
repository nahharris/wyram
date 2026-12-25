defmodule Wyram.Engine.ChunkWire do
  @moduledoc """
  Versioned packed snapshot batches. A chunk of one kind of block is sent as that single
  block, and an empty payload replaces a chunk with air.
  """
  import Wyram.Engine.ChunkData, only: [is_full: 1, is_single: 1]
  alias Wyram.Engine.ChunkData

  @air [ChunkData.air(), ChunkData.full(ChunkData.air())]

  def encode(chunks) when length(chunks) <= 16,
    do: [<<"WYC2", length(chunks)::16>> | Enum.map(chunks, &encode_chunk/1)]

  def encode(_), do: raise(ArgumentError, "oversized chunk batch")

  defp encode_chunk({{x, y, z}, %{revision: revision, data: data}})
       when (is_full(data) or is_single(data)) and x in -2_147_483_648..2_147_483_647 and
              y in -2_147_483_648..2_147_483_647 and z in -2_147_483_648..2_147_483_647 and
              revision in 0..18_446_744_073_709_551_615 do
    data = if data in @air, do: <<>>, else: data
    [<<x::signed-32, y::signed-32, z::signed-32, revision::64, byte_size(data)::16>>, data]
  end

  defp encode_chunk(_), do: raise(ArgumentError, "invalid packed chunk")
end
