defmodule Wyram.Engine.ChunkData do
  @moduledoc """
  The blocks of a chunk, as every part of the engine passes them on.

  Full data has two bytes for each of the 4,096 places, the lower byte first: along X,
  then Z, then Y. A chunk that certainly holds only one kind of block is generated as that
  single block of two bytes. `Wyram.Engine.Native` reads both, and always returns full data
  after an edit. Use `full/1` before reading places out of the data yourself.
  """
  @single_bytes 2
  @full_bytes 8192

  @type t :: binary()

  # `byte_size` alone also counts a last byte that is not whole.
  defguard is_single(data) when is_binary(data) and byte_size(data) == @single_bytes
  defguard is_full(data) when is_binary(data) and byte_size(data) == @full_bytes

  @doc "The data of a chunk that holds nothing."
  @spec air() :: t()
  def air, do: <<0, 0>>

  @doc "One block for every place."
  @spec full(t()) :: binary()
  def full(data) when is_full(data), do: data
  def full(data) when is_single(data), do: :binary.copy(data, div(@full_bytes, @single_bytes))

  def full(data),
    do: raise(ArgumentError, "a chunk cannot have #{byte_size(data)} bytes of data")
end
