defmodule Wyram.Engine.WorldSave do
  @moduledoc """
  A new world from the bundled catalog. The page VM owns its lifetime.
  There is no saved block table, world selection, seed entry or resumable metadata.
  """
  alias Wyram.Engine.WorldGenerator
  alias Wyram.Web.SessionStore

  @type metadata :: %{
          seed: non_neg_integer(),
          plugins: %{String.t() => String.t()},
          blocks: %{String.t() => pos_integer()},
          generator: WorldGenerator.description()
        }

  @spec new(map(), non_neg_integer()) :: metadata()
  def new(registry, seed) do
    %{
      seed: seed,
      plugins: registry.versions,
      blocks: registry.blocks,
      generator: WorldGenerator.describe(registry.worldgen, registry.palette, registry.blocks)
    }
  end

  @doc "No other world can have been refused before this one."
  @spec notices(map()) :: [String.t()]
  def notices(_world), do: []

  # World already owns the metadata, including the large generator settings.
  # Acknowledge preparation without copying them into another process.
  @spec write(String.t(), metadata()) :: :ok
  def write(_directory, _metadata), do: :ok

  @spec write_time(String.t(), number()) :: :ok
  def write_time(directory, time), do: SessionStore.put({:time, directory}, time)

  @spec read_time(String.t()) :: number() | nil
  def read_time(directory), do: SessionStore.get({:time, directory})

  @spec read_play_mode(String.t()) :: :creative | :survival
  def read_play_mode(directory), do: SessionStore.get({:play_mode, directory}) || :creative

  @spec write_play_mode(String.t(), :creative | :survival) :: :ok
  def write_play_mode(directory, mode), do: SessionStore.put({:play_mode, directory}, mode)

  @spec read_survival(String.t()) :: map()
  def read_survival(directory), do: SessionStore.get({:survival, directory}) || %{}

  @spec read_carried(String.t()) :: map() | nil
  def read_carried(directory), do: SessionStore.get({:carried, directory})

  @spec write_player(String.t(), :creative | :survival, map(), map() | nil) :: :ok
  def write_player(directory, mode, survival, carried \\ nil) do
    if carried, do: :ok = SessionStore.put({:carried, directory}, carried)
    :ok = SessionStore.put({:survival, directory}, survival)
    write_play_mode(directory, mode)
  end
end
