defmodule Wyram.Engine.WorldSave do
  @moduledoc """
  Chooses and describes the saved world to play.

  A world keeps the seed and complete generator settings it was created with, so
  content updates change new worlds without touching terrain around existing edits.
  A world this version cannot open is never modified: play continues in the next
  free name (`default`, `default-2`, ...), and `notices/1` tells the player why.
  """
  require Logger
  alias Wyram.Engine.{Carried, RegionSave, WorldGenerator}

  @format 3
  @max_names 100
  @max_seed 18_446_744_073_709_551_615

  @type metadata :: %{
          seed: non_neg_integer(),
          plugins: %{String.t() => String.t()},
          blocks: %{String.t() => pos_integer()},
          generator: WorldGenerator.description()
        }
  @type world :: %{
          name: String.t(),
          directory: Path.t(),
          metadata: metadata() | nil,
          refused: [{String.t(), reason :: String.t()}]
        }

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
      select(root, name, build, 1, single_file(root, name))
    else
      {:error, {:invalid_world_name, name}}
    end
  end

  defp select(_root, name, _build, attempt, _refused) when attempt > @max_names,
    do: {:error, {:no_usable_world, name}}

  defp select(root, base, build, attempt, refused) do
    name = if attempt == 1, do: base, else: "#{base}-#{attempt}"
    directory = Path.join(root, name)

    case open(directory, build) do
      {:ok, registry, metadata} ->
        world = %{name: name, directory: directory, metadata: metadata}
        {:ok, registry, Map.put(world, :refused, Enum.reverse(refused))}

      {:incompatible, reason} ->
        Logger.warning(
          "World #{name} cannot be opened by this version (#{reason}). It is unchanged in #{directory}."
        )

        select(root, base, build, attempt + 1, [{name, reason} | refused])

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

  @doc "Tells the player which worlds were refused before this one, and why."
  @spec notices(%{
          :name => String.t(),
          :refused => [{String.t(), String.t()}],
          optional(atom()) => term()
        }) :: [String.t()]
  def notices(world) do
    for {name, reason} <- world.refused do
      "World \"#{name}\" cannot be opened: #{reason}. " <>
        "It is unchanged. You play in \"#{world.name}\"."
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

  @doc "An older world has no player file or no play mode yet."
  @spec read_play_mode(Path.t()) :: :creative | :survival
  def read_play_mode(directory) do
    case read_player(directory) do
      {:ok, %{"play_mode" => "survival"}} -> :survival
      _ -> :creative
    end
  end

  @spec write_play_mode(Path.t(), :creative | :survival) :: :ok | {:error, atom()}
  def write_play_mode(directory, mode), do: write_player(directory, mode, %{})

  @spec read_survival(Path.t()) :: map()
  def read_survival(directory) do
    case read_player(directory) do
      {:ok, %{"survival" => values}} when is_map(values) ->
        for key <- [:health, :thirst, :hunger, :breath],
            value = values[Atom.to_string(key)],
            is_number(value) and value >= 0 and value <= 1,
            key != :health or value > 0,
            into: %{},
            do: {key, value / 1}

      _ ->
        %{}
    end
  end

  @doc "What the player carried, as `Wyram.Engine.Carried.dump/1` made it, or nil if nothing was ever saved."
  @spec read_carried(Path.t()) :: map() | nil
  def read_carried(directory) do
    case read_player(directory) do
      {:ok, player} -> player["carried"]
      _ -> nil
    end
  end

  @doc "Saves the player. Without `carried` what the file says about it stays."
  @spec write_player(Path.t(), :creative | :survival, map(), map() | nil) ::
          :ok | {:error, atom()}
  def write_player(directory, mode, survival, carried \\ nil)
      when mode in [:creative, :survival] do
    with {:ok, player} <- read_player(directory) do
      values = Map.new(survival, fn {k, v} -> {Atom.to_string(k), v} end)

      payload =
        player
        |> Map.put("play_mode", mode)
        |> Map.update("survival", values, &Map.merge(&1, values))
        |> then(&if(carried, do: Map.put(&1, "carried", carried), else: &1))

      RegionSave.write_atomic(player_path(directory), Jason.encode!(payload))
    end
  end

  defp read_player(directory) do
    with {:ok, bytes} <- File.read(player_path(directory)),
         {:ok, %{"format" => 1} = player} <- Jason.decode(bytes),
         true <- is_map(Map.get(player, "survival", %{})),
         true <- player["play_mode"] in [nil, "creative", "survival"],
         true <- player["carried"] == nil or Carried.valid?(player["carried"]) do
      {:ok, player}
    else
      {:error, :enoent} -> {:ok, %{"format" => 1}}
      _ -> {:error, :invalid_player_save}
    end
  end

  defp player_path(directory), do: Path.join(directory, "player.json")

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
      {:supported, false} -> {:incompatible, unsupported(algorithm, high - low + 1)}
      :error -> :error
    end
  rescue
    ArgumentError -> :error
  end

  defp decode_generator(_), do: :error

  defp unsupported("density-2", height),
    do: "it comes from an older version and is #{height} blocks tall"

  defp unsupported("density-3", _),
    do:
      "it comes from an older version, before the ocean, the underworld and " <>
        "the skies had biomes of their own"

  defp unsupported(algorithm, _), do: "terrain generator #{algorithm} is not available"

  defp valid_seed?(seed), do: is_integer(seed) and seed in 0..@max_seed
  defp metadata_path(directory), do: Path.join(directory, "world.json")
  defp time_path(directory), do: Path.join(directory, "time.json")

  # The first versions kept their only world in one file.
  defp single_file(root, "default") do
    path = Path.join(root, "world.json")

    if File.exists?(path) and not File.exists?(metadata_path(Path.join(root, "default"))) do
      Logger.warning("#{path} comes from an older version and cannot be opened. It is unchanged.")
      [{"world.json", "it comes from an older version"}]
    else
      []
    end
  end

  defp single_file(_root, _name), do: []
end
