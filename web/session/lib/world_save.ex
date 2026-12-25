defmodule Wyram.Engine.WorldSave do
  @moduledoc """
  A new world from the bundled catalog. The page VM owns its lifetime.
  There is no saved block table, world selection UI or resumable metadata.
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

  def select(root, "default", build) do
    with {:ok, registry} <- build.(%{}) do
      {:ok, registry,
       %{name: "default", directory: root <> "/default", metadata: nil, refused: []}}
    end
  end

  def select(_root, name, _build), do: {:error, {:invalid_world_name, name}}

  def default_seed("default", seed), do: seed

  def parse_seed(text) do
    case Integer.parse(text) do
      {seed, ""} when seed in 0..18_446_744_073_709_551_615 -> {:ok, seed}
      _ -> {:error, {:invalid_seed, text}}
    end
  end

  def notices(_world), do: []

  # World already owns the metadata, including the large generator settings.
  # Acknowledge preparation without copying them into another process.
  def write(_directory, _metadata), do: :ok

  def write_time(directory, time), do: SessionStore.put({:time, directory}, time)
  def read_time(directory), do: SessionStore.get({:time, directory})
end
