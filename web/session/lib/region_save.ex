defmodule Wyram.Engine.RegionSave do
  @moduledoc """
  The last complete snapshot of an edited region in this page.

  Region sends only edits. Replace the chunks, their revisions and the liquid
  frontier together so distant reads and a new owner see the same snapshot.
  """
  alias Wyram.Engine.ChunkData
  alias Wyram.Web.SessionStore

  @type key :: {integer(), integer(), integer()}
  @type t :: %{
          :chunks => %{key() => %{data: binary(), revision: pos_integer()}},
          :pending => [key()],
          :clean => boolean(),
          optional(:receipt) => non_neg_integer()
        }

  @spec path(String.t(), {integer(), integer()}) :: String.t()
  def path(directory, {rx, rz}), do: "#{directory}/regions/r.#{rx}.#{rz}.bin"

  @spec read(String.t()) :: {:ok, t() | nil}
  def read(path), do: {:ok, SessionStore.get(path)}

  # A neighbour can queue work in an unedited region. Forget it only after
  # the work has drained and the owner has closed cleanly.
  @spec write(String.t(), t()) :: :ok
  def write(path, %{chunks: chunks, pending: [], clean: true}) when map_size(chunks) == 0,
    do: SessionStore.put(path, nil)

  def write(path, %{chunks: chunks, pending: _, clean: _} = save) do
    chunks =
      Map.new(chunks, fn {key, chunk} -> {key, update_in(chunk.data, &ChunkData.full/1)} end)

    SessionStore.put(path, %{save | chunks: chunks})
  end
end
