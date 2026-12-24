defmodule Wyram.Engine.WorldSave do
  @moduledoc """
  Chooses and describes the saved world to play.

  A world keeps the seed and complete generator settings it was created with, so
  content updates change new worlds without touching terrain around existing edits.
  A world this version cannot open is never modified: play continues in the next
  free name (`default`, `default-2`, ...).
  """
  require Logger
  alias Wyram.Engine.{RegionSave, WorldGenerator}

  @format 3
  @region_side 4
  @max_names 100
  @max_seed 18_446_744_073_709_551_615

  @type metadata :: %{
          seed: non_neg_integer(),
          plugins: %{String.t() => String.t()},
          blocks: %{String.t() => pos_integer()},
          generator: WorldGenerator.description()
        }
  @type world :: %{name: String.t(), directory: Path.t(), metadata: metadata() | nil}

  @doc "Seed for a new world: the game's own for `default`, otherwise derived from the name."
  @spec default_seed(String.t(), non_neg_integer()) :: non_neg_integer()
  def default_seed("default", seed), do: seed
  def default_seed(name, seed), do: :erlang.phash2({name, seed}, 4_294_967_296)

  @spec parse_seed(String.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def parse_seed(text) do
    case Integer.parse(text) do
      {seed, ""} when seed in 0..@max_seed -> {:ok, seed}
      _ -> {:error, {:invalid_seed, text}}
    end
  end

  @doc "Metadata for a world created from the active plugins."
  def new(registry, seed) do
    %{
      seed: seed,
      plugins: registry.versions,
      blocks: registry.blocks,
      generator: WorldGenerator.describe(registry.worldgen, registry.palette, registry.blocks)
    }
  end

  @doc """
  Finds the first usable world for `name`. `build` resolves the plugin registry for
  that world's saved block IDs. Damaged files are errors: they are never skipped.
  """
  @spec select(Path.t(), String.t(), (map() -> {:ok, map()} | {:error, term()})) ::
          {:ok, map(), world()} | {:error, term()}
  def select(root, name, build) do
    if Regex.match?(~r/\A[A-Za-z0-9_-]{1,64}\z/, name) do
      with :ok <- import_single_file(root, name, build), do: select(root, name, build, 1)
    else
      {:error, {:invalid_world_name, name}}
    end
  end

  defp select(_root, name, _build, attempt) when attempt > @max_names,
    do: {:error, {:no_usable_world, name}}

  defp select(root, base, build, attempt) do
    name = if attempt == 1, do: base, else: "#{base}-#{attempt}"
    directory = Path.join(root, name)

    case open(directory, build) do
      {:ok, registry, metadata} ->
        {:ok, registry, %{name: name, directory: directory, metadata: metadata}}

      {:incompatible, reason} ->
        Logger.warning(
          "World #{name} cannot be opened by this version (#{reason}). It is unchanged in #{directory}."
        )

        select(root, base, build, attempt + 1)

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp open(directory, build) do
    case read(directory) do
      {:ok, nil} -> with {:ok, registry} <- build.(%{}), do: {:ok, registry, nil}
      {:ok, metadata} -> open_saved(metadata, build)
      error -> error
    end
  end

  defp open_saved(metadata, build) do
    with {:ok, registry} <- build_saved(metadata.blocks, build),
         :ok <- plugins_available(metadata.plugins, registry.versions),
         do: {:ok, registry, metadata}
  end

  defp build_saved(blocks, build) do
    case build.(blocks) do
      {:error, :invalid_saved_block_ids} -> {:incompatible, "it uses blocks that are missing"}
      result -> result
    end
  end

  defp plugins_available(saved, active) do
    Enum.find_value(saved, :ok, fn {id, version} ->
      cond do
        is_nil(active[id]) -> {:incompatible, "plugin #{id} is missing"}
        older?(active[id], version) -> {:incompatible, "it needs plugin #{id} #{version}"}
        true -> nil
      end
    end)
  end

  defp older?(version, version), do: false

  defp older?(active, saved) do
    with {:ok, active} <- Version.parse(active), {:ok, saved} <- Version.parse(saved) do
      Version.compare(active, saved) == :lt
    else
      :error -> true
    end
  end

  @spec write(Path.t(), metadata()) :: :ok | {:error, atom()}
  def write(directory, metadata) do
    %{algorithm: algorithm, bounds: {low, high}, settings: settings} = metadata.generator

    payload = %{
      format: @format,
      seed: metadata.seed,
      plugins: metadata.plugins,
      blocks: metadata.blocks,
      generator: %{
        algorithm: algorithm,
        bounds: [low, high],
        settings: settings |> :erlang.term_to_binary([:deterministic]) |> Base.encode64()
      }
    }

    RegionSave.write_atomic(metadata_path(directory), Jason.encode!(payload))
  end

  @doc "Saves how many seconds have passed in the world, once the world itself is saved."
  @spec write_time(Path.t(), number()) :: :ok | {:error, atom()}
  def write_time(directory, time) do
    if File.exists?(metadata_path(directory)),
      do: RegionSave.write_atomic(time_path(directory), Jason.encode!(%{format: 1, time: time})),
      else: :ok
  end

  @doc "The saved time, or nil to start with the first morning."
  @spec read_time(Path.t()) :: number() | nil
  def read_time(directory) do
    path = time_path(directory)

    with {:ok, bytes} <- File.read(path),
         {:ok, %{"format" => 1, "time" => time}} when is_number(time) and time >= 0 <-
           Jason.decode(bytes) do
      time
    else
      {:error, :enoent} ->
        nil

      _ ->
        Logger.warning("The time in #{path} cannot be read, so the day starts again.")
        nil
    end
  end

  defp read(directory) do
    path = metadata_path(directory)

    case File.read(path) do
      {:ok, bytes} -> decode(bytes, path)
      {:error, :enoent} -> {:ok, nil}
      {:error, reason} -> {:error, {reason, path}}
    end
  end

  defp decode(bytes, path) do
    with {:ok, %{"format" => @format, "seed" => seed, "generator" => generator} = data} <-
           Jason.decode(bytes),
         true <- valid_seed?(seed),
         %{"plugins" => plugins, "blocks" => blocks} when is_map(plugins) and is_map(blocks) <-
           data,
         {:ok, generator} <- decode_generator(generator) do
      {:ok, %{seed: seed, plugins: plugins, blocks: blocks, generator: generator}}
    else
      {:ok, %{"format" => format}} when is_integer(format) and format > @format ->
        {:incompatible, "it was saved by a newer version"}

      {:incompatible, reason} ->
        {:incompatible, reason}

      _ ->
        {:error, {:invalid_save, path}}
    end
  end

  defp decode_generator(%{
         "algorithm" => algorithm,
         "bounds" => [low, high],
         "settings" => settings
       })
       when is_binary(algorithm) and is_integer(low) and is_integer(high) do
    # Loading the module first also creates the atoms that safe decoding accepts.
    Code.ensure_loaded!(WorldGenerator)

    with {:supported, true} <- {:supported, WorldGenerator.supported?(algorithm)},
         {:ok, bytes} <- Base.decode64(settings) do
      settings = :erlang.binary_to_term(bytes, [:safe])
      {:ok, %{algorithm: algorithm, bounds: {low, high}, settings: settings}}
    else
      {:supported, false} -> {:incompatible, "terrain generator #{algorithm} is not available"}
      :error -> :error
    end
  rescue
    ArgumentError -> :error
  end

  defp decode_generator(_), do: :error

  defp valid_seed?(seed), do: is_integer(seed) and seed in 0..@max_seed
  defp metadata_path(directory), do: Path.join(directory, "world.json")
  defp time_path(directory), do: Path.join(directory, "time.json")

  # Before format 3 the only world was one file, identified by a hash of its settings.
  defp import_single_file(root, "default", build) do
    path = Path.join(root, "world.json")
    directory = Path.join(root, "default")

    if File.exists?(path) and not File.exists?(metadata_path(directory)) do
      case convert(path, directory, build) do
        :ok ->
          Logger.info("Imported #{path} as world default. The original file is unchanged.")

        {:incompatible, reason} ->
          Logger.warning("#{path} cannot be opened (#{reason}). It is unchanged.")

        {:error, reason} ->
          {:error, reason}
      end
    else
      :ok
    end
  end

  defp import_single_file(_root, _name, _build), do: :ok

  defp convert(path, directory, build) do
    with {:ok, bytes} <- File.read(path),
         {:ok, data} <- decode_single_file(bytes, path),
         {:ok, registry} <- build_saved(data["blocks"], build),
         :ok <- same_terrain(data["generator"], registry.worldgen),
         :ok <- plugins_available(data["plugins"], registry.versions),
         {:ok, chunks} <- decode_chunks(data["chunks"], path),
         :ok <- write_regions(directory, chunks) do
      # Metadata goes last: until it exists, an interrupted import starts over.
      legacy = %{registry | worldgen: WorldGenerator.legacy_settings(registry.worldgen)}
      write(directory, new(legacy, data["seed"]))
    end
  end

  defp decode_single_file(bytes, path) do
    case Jason.decode(bytes) do
      {:ok, %{"format" => 1}} ->
        {:incompatible, "it uses the original layered terrain"}

      {:ok, %{"format" => 2, "blocks" => blocks, "plugins" => plugins, "seed" => seed} = data}
      when is_map(blocks) and is_map(plugins) and seed in 0..@max_seed ->
        {:ok, data}

      _ ->
        {:error, {:invalid_save, path}}
    end
  end

  defp same_terrain(identity, config) do
    if identity == WorldGenerator.legacy_identity(config),
      do: :ok,
      else: {:incompatible, "it was made with different terrain settings"}
  end

  defp decode_chunks(chunks, path) do
    {:ok,
     Map.new(chunks, fn {name, %{"data" => data, "revision" => revision}} ->
       [cx, cy, cz] = name |> String.split(",") |> Enum.map(&String.to_integer/1)
       {{cx, cy, cz}, %{data: Base.decode64!(data), revision: revision}}
     end)}
  rescue
    _ -> {:error, {:invalid_save, path}}
  end

  defp write_regions(directory, chunks) do
    chunks
    |> Enum.group_by(fn {{cx, _, cz}, _} ->
      {Integer.floor_div(cx, @region_side), Integer.floor_div(cz, @region_side)}
    end)
    |> Enum.reduce_while(:ok, fn {region, owned}, :ok ->
      save = %{chunks: Map.new(owned), pending: [], clean: false}

      case RegionSave.write(RegionSave.path(directory, region), save) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end
end
