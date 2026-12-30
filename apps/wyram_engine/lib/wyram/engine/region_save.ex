defmodule Wyram.Engine.RegionSave do
  @moduledoc """
  One compressed file per edited region, replaced atomically.

  `clean` records that the owner closed in an orderly way, so `pending` lists every
  liquid cell that still had work. Otherwise saved liquids need a fresh check.

  `receipt` is the last piece of a player that became a block in here; see `Wyram.Engine.Carried`. A region in
  which nobody placed one can be without it.
  """

  import Wyram.Engine.ChunkData, only: [is_full: 1]
  alias Wyram.Engine.ChunkData

  @type key :: {integer(), integer(), integer()}
  @type t :: %{
          :chunks => %{key() => %{data: binary(), revision: pos_integer()}},
          :pending => [key()],
          :clean => boolean(),
          optional(:receipt) => non_neg_integer()
        }

  @spec path(Path.t(), {integer(), integer()}) :: Path.t()
  def path(directory, {rx, rz}), do: Path.join([directory, "regions", "r.#{rx}.#{rz}.bin"])

  @spec read(Path.t()) :: {:ok, t() | nil} | {:error, atom()}
  def read(path) do
    case File.read(path) do
      {:ok, bytes} -> decode(bytes)
      {:error, :enoent} -> {:ok, nil}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec write(Path.t(), t()) :: :ok | {:error, atom()}
  def write(path, %{chunks: chunks, pending: _, clean: _} = save) do
    # Every version of the game reads full data.
    chunks =
      Map.new(chunks, fn {key, chunk} -> {key, update_in(chunk.data, &ChunkData.full/1)} end)

    save = %{save | chunks: chunks}
    write_atomic(path, :erlang.term_to_binary({:wyram_region, 1, save}, compressed: 1))
  end

  @doc "Replaces a file only once its new contents have reached the disk."
  @spec write_atomic(Path.t(), iodata()) :: :ok | {:error, atom()}
  def write_atomic(path, bytes) do
    temp = path <> ".tmp"

    with :ok <- File.mkdir_p(Path.dirname(path)),
         :ok <- File.write(temp, bytes, [:sync]) do
      File.rename(temp, path)
    end
  end

  defp decode(bytes) do
    {:wyram_region, 1, %{chunks: chunks, pending: pending, clean: clean} = save} =
      :erlang.binary_to_term(bytes, [:safe])

    true = is_boolean(clean) and is_list(pending) and Enum.all?(pending, &position?/1)
    true = is_map(chunks) and Enum.all?(chunks, &chunk?/1)
    true = is_integer(Map.get(save, :receipt, 0))
    {:ok, save}
  rescue
    _ in [ArgumentError, MatchError] -> {:error, :invalid_region_save}
  end

  defp chunk?({key, %{data: data, revision: revision}}),
    do: position?(key) and is_full(data) and is_integer(revision)

  defp chunk?(_), do: false

  defp position?({x, y, z}), do: is_integer(x) and is_integer(y) and is_integer(z)
  defp position?(_), do: false
end
