defmodule Wyram.Engine.PluginManager do
  @moduledoc """
  Validates compiled plugin catalogs and loads their trusted BEAM modules at startup.

  It also chooses the world to play, because a saved world fixes the numeric block IDs
  that the catalogs are registered with.
  """
  use GenServer
  require Logger
  import Bitwise

  alias Wyram.Character.{Model, Pose}
  alias Wyram.Engine.{PluginCatalog, Surfaces, WorldSave}
  alias Wyram.Plugin.{ModuleName, SharedParts}

  @max_package_bytes 32 * 1024 * 1024
  @max_files 2048
  @max_beam_atoms 100_000
  @atom_limit_reserve 10_000
  @default_seed 2026
  @catalog_schema_modules Wyram.Ability.built_in() ++
                            [
                              Wyram.Block.Drawing,
                              Wyram.Block.Icon,
                              Wyram.Block.Ref,
                              Wyram.Block.Submerged,
                              Wyram.Block.Texture,
                              Wyram.Capability.Collision,
                              Wyram.Capability.Geometry,
                              Wyram.Capability.Tags,
                              Wyram.Shape.Connecting,
                              Wyram.Shape.GroundCover,
                              Wyram.Shape.Spray,
                              Wyram.Shape.Layer,
                              Wyram.Capability.Material,
                              Wyram.Capability.Liquid,
                              Wyram.Capability.Surface,
                              Wyram.Character.Body,
                              Wyram.Character.Definition,
                              Wyram.Character.Model,
                              Wyram.Character.Pose,
                              Wyram.Character.Style,
                              Wyram.Character.Weapon,
                              Wyram.Character.Gadget,
                              Wyram.Entity.Projectile,
                              Wyram.Item,
                              Wyram.Item.Tab,
                              Wyram.Item.Places,
                              Wyram.Item.Strikes,
                              Wyram.Item.Worn,
                              Wyram.Engine.PluginCatalog,
                              Wyram.Game.Config,
                              Wyram.WorldGen.Config,
                              Wyram.WorldGen.Air,
                              Wyram.WorldGen.Realms,
                              Wyram.WorldGen.Weather,
                              Wyram.WorldGen.Biome,
                              Wyram.WorldGen.Field,
                              Wyram.WorldGen.Carver,
                              Wyram.WorldGen.Caverns,
                              Wyram.WorldGen.Cover,
                              Wyram.WorldGen.Feature,
                              Wyram.WorldGen.Grove,
                              Wyram.WorldGen.Hall,
                              Wyram.WorldGen.Clouds,
                              Wyram.WorldGen.Islands,
                              Wyram.WorldGen.Part,
                              Wyram.WorldGen.Rooms,
                              Wyram.WorldGen.Sealed,
                              Wyram.WorldGen.Structure,
                              Wyram.WorldGen.Terrain,
                              Wyram.Plugin.BlockDefaults,
                              Wyram.Plugin.Content,
                              Wyram.Plugin.ContentRef,
                              Wyram.Plugin.Kind,
                              Wyram.Plugin.CapabilityContribution,
                              Wyram.Plugin.Declaration,
                              Wyram.Plugin.Declaration.Template,
                              Wyram.Plugin.DSL.Capability,
                              Wyram.Plugin.DSL.CollectedDeclaration,
                              Wyram.Plugin.DSL.Entry,
                              Wyram.Plugin.DSL.Literal,
                              Wyram.Plugin.DSL.StructLiteral,
                              Wyram.Plugin.Declarations,
                              Wyram.Plugin.Diagnostic,
                              Wyram.Plugin.ModuleName,
                              Wyram.Plugin.Provider,
                              SharedParts,
                              Wyram.Plugin.Providers.Collision,
                              Wyram.Plugin.Providers.Geometry,
                              Wyram.Plugin.Providers.Tags,
                              Wyram.Plugin.Providers.Material,
                              Wyram.Plugin.Providers.Liquid,
                              Wyram.Plugin.Providers.Surface,
                              Wyram.Plugin.Descriptor,
                              Wyram.Plugin.SourceLocation
                            ]

  def start_link(options) do
    case Keyword.get(options, :name, __MODULE__) do
      nil -> GenServer.start_link(__MODULE__, options)
      name -> GenServer.start_link(__MODULE__, options, name: name)
    end
  end

  @spec blocks() :: %{String.t() => pos_integer()}
  def blocks, do: GenServer.call(__MODULE__, :blocks)

  @spec block_colors() :: %{pos_integer() => [integer()]}
  def block_colors, do: GenServer.call(__MODULE__, :block_colors)

  @doc "Drawings of textured blocks in the form that clients read."
  @spec block_textures() :: %{pos_integer() => map()}
  def block_textures, do: GenServer.call(__MODULE__, :block_textures)

  @doc "Inventory pictures of placeable blocks as Base64 RGBA pixels."
  @spec block_icons() :: %{pos_integer() => String.t()}
  def block_icons, do: GenServer.call(__MODULE__, :block_icons)

  def spawn_policy, do: GenServer.call(__MODULE__, :spawn_policy)
  def worldgen, do: GenServer.call(__MODULE__, :worldgen)
  def liquids, do: GenServer.call(__MODULE__, :liquids)
  def render_descriptors, do: GenServer.call(__MODULE__, :render)
  def noncolliding, do: GenServer.call(__MODULE__, :noncolliding)

  @doc "The blocks that grappling hooks don't hold on to."
  @spec refusing_hooks() :: [pos_integer()]
  def refusing_hooks, do: Surfaces.refusing_hooks(collision().surfaces)

  @doc "What bodies meet in the terrain: blocks without collision, surfaces and liquids."
  @spec collision() :: Wyram.Engine.Collision.blocks()
  def collision, do: GenServer.call(__MODULE__, :collision)
  def placeable, do: GenServer.call(__MODULE__, :placeable)

  @spec palette() :: [pos_integer()] | nil
  def palette, do: GenServer.call(__MODULE__, :palette)

  @spec plugin_versions() :: %{String.t() => String.t()}
  def plugin_versions, do: GenServer.call(__MODULE__, :plugin_versions)

  @doc "The chosen world: name, directory, metadata to play with and metadata on disk."
  @spec world() :: %{
          name: String.t(),
          directory: Path.t(),
          metadata: WorldSave.metadata(),
          saved: WorldSave.metadata() | nil,
          refused: [{String.t(), String.t()}]
        }
  def world, do: GenServer.call(__MODULE__, :world)

  def character_definitions(server \\ __MODULE__),
    do: GenServer.call(server, :character_definitions)

  if Mix.env() != :prod do
    @doc "Creatures that stand in the playground, already in their places."
    def placed(server \\ __MODULE__), do: GenServer.call(server, :placed)
  end

  def character_models(server \\ __MODULE__), do: GenServer.call(server, :character_models)
  def character_poses(server \\ __MODULE__), do: GenServer.call(server, :character_poses)

  @doc "Every weapon of the game. A client names one by its place in this list."
  def weapons(server \\ __MODULE__), do: GenServer.call(server, :weapons)

  @doc "Every gadget of the game. A client names one by its place in this list."
  def gadgets(server \\ __MODULE__), do: GenServer.call(server, :gadgets)

  @doc "Every `Wyram.Item` of the game, in the order of the inventory. A client names one by its place in this list."
  def items(server \\ __MODULE__), do: GenServer.call(server, :items)

  @doc "The tabs of the item picker, with the places of their items in `items/1`."
  def tabs(server \\ __MODULE__), do: GenServer.call(server, :tabs)

  @doc "What players read for each biome, by its ID."
  def biome_names(server \\ __MODULE__), do: GenServer.call(server, :biome_names)

  @doc "Everything that can be shot or thrown in the game."
  def projectiles(server \\ __MODULE__), do: GenServer.call(server, :projectiles)

  # Shared with the browser, which omits the desktop package loader below.
  @collision [:noncolliding, :surfaces, :passages, :immersion, :connecting]

  @doc false
  def beam_module_name(<<"FOR1", size::unsigned-big-32, "BEAM", chunks::binary>> = beam)
      when size == byte_size(beam) - 8 do
    case find_module_atom(chunks) do
      {:ok, name} -> {:ok, name}
      _ -> {:error, :invalid_beam}
    end
  end

  def beam_module_name(_), do: {:error, :invalid_beam}

  @impl true
  def init(options) do
    directory = Keyword.fetch!(options, :directory)
    game = Keyword.get(options, :game) || System.get_env("WYRAM_GAME_PLUGIN")

    with {:ok, packages} <- scan(directory),
         {:ok, registry, world} <- select_world(directory, options, packages, game),
         :ok <- validate_load_collisions(packages),
         :ok <- load_packages(packages, registry.package_order),
         :ok <- check_abilities(packages) do
      Logger.info("Playing world #{world.name} with seed #{world.metadata.seed}")
      registry = populate(registry, world)
      {:ok, registry |> Map.delete(:package_order) |> Map.put(:world, share(world))}
    else
      {:error, reason} -> {:stop, reason}
    end
  rescue
    _ -> {:stop, :invalid_plugin_installation}
  end

  @impl true

  def handle_call(:character_definitions, _from, state),
    do: {:reply, state.character_definitions, state}

  if Mix.env() != :prod do
    def handle_call(:placed, _from, state), do: {:reply, Map.get(state, :placed, []), state}
  end

  def handle_call(:character_models, _from, state),
    do: {:reply, Enum.map(state.character_models, &Model.to_wire/1), state}

  def handle_call(:character_poses, _from, state),
    do: {:reply, Enum.map(state.character_poses, &Pose.to_wire/1), state}

  def handle_call(:weapons, _from, state), do: {:reply, Map.get(state, :weapons, []), state}
  def handle_call(:gadgets, _from, state), do: {:reply, Map.get(state, :gadgets, []), state}

  def handle_call(:items, _from, state), do: {:reply, Map.get(state, :items, []), state}

  def handle_call(:biome_names, _from, state),
    do: {:reply, Map.get(state, :biome_names, %{}), state}

  def handle_call(:tabs, _from, state), do: {:reply, Map.get(state, :tabs, []), state}

  def handle_call(:projectiles, _from, state),
    do: {:reply, Map.get(state, :projectiles, []), state}

  def handle_call(:spawn_policy, _from, state), do: {:reply, state.spawn_policy, state}
  def handle_call(:worldgen, _from, state), do: {:reply, state.worldgen, state}
  def handle_call(:world, _from, state), do: {:reply, state.world, state}
  def handle_call(:blocks, _from, state), do: {:reply, state.blocks, state}
  def handle_call(:liquids, _from, state), do: {:reply, state.liquids, state}
  def handle_call(:render, _from, state), do: {:reply, state.render, state}
  def handle_call(:noncolliding, _from, state), do: {:reply, state.noncolliding, state}

  def handle_call(:collision, _from, state),
    do: {:reply, Map.take(state, @collision), state}

  def handle_call(:placeable, _from, state), do: {:reply, state.placeable, state}
  def handle_call(:block_colors, _from, state), do: {:reply, state.colors, state}
  def handle_call(:block_textures, _from, state), do: {:reply, state.textures, state}
  def handle_call(:block_icons, _from, state), do: {:reply, state.icons, state}
  def handle_call(:palette, _from, state), do: {:reply, state.palette, state}
  def handle_call(:plugin_versions, _from, state), do: {:reply, state.versions, state}

  defp scan(directory) do
    paths =
      directory
      |> Path.join("*.wyrplug")
      |> String.replace("\\", "/")
      |> Path.wildcard()
      |> Enum.sort()

    with {:ok, packages} <- read_packages_metadata(paths),
         :ok <- validate_atom_budget(Enum.map(packages, & &1.atom_count)),
         :ok <- prepare_beam_atoms(packages),
         :ok <- ensure_catalog_schema_modules(),
         {:ok, packages} <- decode_packages(packages) do
      if packages == [], do: {:error, :no_plugins_installed}, else: {:ok, packages}
    end
  end

  defp read_packages_metadata(paths) do
    Enum.reduce_while(paths, {:ok, []}, fn path, {:ok, packages} ->
      case read_package_metadata(path) do
        {:ok, package} -> {:cont, {:ok, [package | packages]}}
        error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, packages} -> {:ok, Enum.reverse(packages)}
      error -> error
    end
  end

  defp read_package_metadata(path) do
    with {:ok, %{size: size}} when size <= @max_package_bytes <- File.stat(path),
         :ok <- validate_archive(path),
         {:ok, contents} <- :zip.extract(String.to_charlist(path), [:memory]),
         true <- length(contents) <= @max_files,
         true <-
           Enum.reduce(contents, 0, fn {_, bytes}, total -> total + byte_size(bytes) end) <=
             @max_package_bytes,
         :ok <- validate_paths(contents),
         {:ok, manifest_bytes} <- fetch_file(contents, "manifest.json"),
         {:ok, manifest} <- Jason.decode(manifest_bytes),
         :ok <- validate_manifest(manifest),
         {:ok, artifact_bytes} <- fetch_file(contents, "catalog.term"),
         true <- byte_size(artifact_bytes) <= @max_package_bytes,
         true <- sha256(artifact_bytes) == manifest["catalog_sha256"],
         :ok <- verify_beam_identities(manifest, contents),
         {:ok, atom_count} <- total_beam_atom_count(manifest["modules"], contents) do
      {:ok,
       %{
         path: path,
         manifest: manifest,
         catalog_bytes: artifact_bytes,
         contents: contents,
         atom_count: atom_count
       }}
    else
      false -> {:error, {:invalid_plugin_package, path}}
      {:error, reason} -> {:error, {:invalid_plugin_package, path, reason}}
      _ -> {:error, {:invalid_plugin_package, path}}
    end
  end

  defp decode_packages(packages) do
    Enum.reduce_while(packages, {:ok, []}, fn package, {:ok, decoded} ->
      case decode_package(package) do
        {:ok, package} -> {:cont, {:ok, [package | decoded]}}
        error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, packages} -> {:ok, Enum.reverse(packages)}
      error -> error
    end
  end

  defp decode_package(%{catalog_bytes: bytes} = package) do
    with {:ok, artifact} <- decode_catalog(bytes),
         :ok <- verify_beam_modules(package.manifest, artifact, package.contents) do
      {:ok, package |> Map.put(:catalog, artifact) |> Map.delete(:catalog_bytes)}
    else
      {:error, reason} -> {:error, {:invalid_plugin_package, package.path, reason}}
    end
  end

  defp validate_paths(contents) do
    names = Enum.map(contents, fn {name, _} -> List.to_string(name) end)

    if length(names) == length(Enum.uniq(names)) and Enum.all?(contents, &safe_file?/1),
      do: :ok,
      else: {:error, :unsafe_archive_path}
  end

  @doc false
  def validate_archive(path) do
    with {:ok, entries} <- :zip.list_dir(String.to_charlist(path)),
         files <- Enum.filter(entries, &match?({:zip_file, _, _, _, _, _}, &1)),
         true <- length(files) <= @max_files,
         true <- unique_archive_names?(files),
         true <- archive_paths_safe?(files),
         true <- archive_size(files) <= @max_package_bytes do
      :ok
    else
      _ -> {:error, :invalid_or_oversized_archive}
    end
  end

  defp unique_archive_names?(files) do
    names = Enum.map(files, fn {:zip_file, name, _, _, _, _} -> List.to_string(name) end)
    length(names) == length(Enum.uniq(names))
  end

  defp archive_paths_safe?(files) do
    Enum.all?(files, fn {:zip_file, name, _, _, _, _} ->
      safe_archive_name?(List.to_string(name))
    end)
  end

  defp safe_archive_name?(path) do
    String.valid?(path) and Path.type(path) != :absolute and
      not Enum.member?(Path.split(path), "..") and not String.contains?(path, "\\")
  end

  defp archive_size(files) do
    Enum.reduce(files, 0, fn {:zip_file, _name, info, _comment, _offset, _compressed_size},
                             total ->
      if is_tuple(info) and tuple_size(info) >= 3 and elem(info, 2) == :regular do
        total + elem(info, 1)
      else
        @max_package_bytes + 1 + total
      end
    end)
  end

  defp safe_file?({name, bytes}) do
    path = List.to_string(name)

    String.valid?(path) and byte_size(bytes) <= @max_package_bytes and
      Path.type(path) != :absolute and not Enum.member?(Path.split(path), "..") and
      not String.contains?(path, "\\")
  end

  defp fetch_file(contents, name) do
    case Enum.find(contents, fn {path, _} -> List.to_string(path) == name end) do
      {_, bytes} -> {:ok, bytes}
      nil -> {:error, {:missing_package_file, name}}
    end
  end

  defp validate_manifest(manifest) when is_map(manifest) do
    required = [
      "id",
      "version",
      "otp",
      "elixir",
      "entry",
      "modules",
      "dependencies",
      "catalog",
      "catalog_sha256"
    ]

    with true <- Enum.all?(required, &Map.has_key?(manifest, &1)),
         true <- Enum.sort(Map.keys(manifest)) == Enum.sort(required),
         true <- manifest["catalog"] == "catalog.term",
         true <- valid_id?(manifest["id"]),
         true <- is_binary(manifest["version"]) and manifest["version"] != "",
         true <- manifest["otp"] == System.otp_release(),
         true <- manifest["elixir"] == major_minor(Version.parse!(System.version())),
         true <- valid_module_name?(manifest["entry"]),
         modules when is_list(modules) and modules != [] <- manifest["modules"],
         true <- modules == Enum.sort(Enum.uniq(modules)),
         true <- Enum.all?(modules, &valid_module_name?/1),
         true <- manifest["entry"] in modules,
         dependencies when is_list(dependencies) <- manifest["dependencies"],
         true <- Enum.all?(dependencies, &valid_id?/1),
         hash when is_binary(hash) <- manifest["catalog_sha256"],
         true <- Regex.match?(~r/^[0-9a-f]{64}$/, hash) do
      :ok
    else
      _ -> {:error, :invalid_plugin_manifest}
    end
  rescue
    _ -> {:error, :invalid_plugin_manifest}
  end

  defp validate_manifest(_), do: {:error, :invalid_plugin_manifest}

  defp decode_catalog(<<131, 80, _::binary>>), do: {:error, :compressed_catalog_not_supported}

  defp decode_catalog(bytes) when is_binary(bytes) do
    bytes |> :erlang.binary_to_term([:safe]) |> SharedParts.unpack()
  rescue
    _ -> {:error, :invalid_catalog_term}
  end

  defp decode_catalog(_), do: {:error, :invalid_catalog_term}

  @doc false
  def ensure_catalog_schema_modules do
    Enum.reduce_while(@catalog_schema_modules, :ok, fn module, :ok ->
      case Code.ensure_loaded(module) do
        {:module, ^module} -> {:cont, :ok}
        _ -> {:halt, {:error, {:missing_catalog_schema_module, module}}}
      end
    end)
  end

  defp verify_beam_identities(manifest, contents) do
    Enum.reduce_while(manifest["modules"], :ok, fn name, :ok ->
      with {:ok, beam} <- fetch_file(contents, "ebin/#{name}.beam"),
           {:ok, ^name} <- beam_module_name(beam) do
        {:cont, :ok}
      else
        _ -> {:halt, {:error, {:beam_identity_mismatch, name}}}
      end
    end)
  end

  @doc false
  def validate_atom_budget(counts) when is_list(counts) do
    if Enum.all?(counts, &(is_integer(&1) and &1 >= 0)) do
      total = Enum.sum(counts)
      atom_count = :erlang.system_info(:atom_count)
      atom_limit = :erlang.system_info(:atom_limit)

      if total <= @max_beam_atoms and atom_count + total <= atom_limit - @atom_limit_reserve,
        do: :ok,
        else: {:error, :beam_atom_budget_exceeded}
    else
      {:error, :beam_atom_budget_exceeded}
    end
  end

  def validate_atom_budget(_counts), do: {:error, :beam_atom_budget_exceeded}

  defp prepare_beam_atoms(packages) do
    Enum.reduce_while(packages, :ok, fn package, :ok ->
      case prepare_package_beam_atoms(package.manifest, package.contents) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp prepare_package_beam_atoms(manifest, contents) do
    Enum.reduce_while(manifest["modules"], :ok, fn name, :ok ->
      case prepare_module_beam_atom(name, contents) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  rescue
    _ -> {:error, :invalid_beam}
  end

  defp prepare_module_beam_atom(name, contents) do
    {:ok, beam} = fetch_file(contents, "ebin/#{name}.beam")

    case :beam_lib.chunks(beam, [:atoms]) do
      {:ok, {module, _chunks}} when is_atom(module) ->
        if Atom.to_string(module) == name,
          do: :ok,
          else: {:error, {:beam_identity_mismatch, name}}

      _ ->
        {:error, {:invalid_beam, name}}
    end
  end

  defp total_beam_atom_count(modules, contents) do
    Enum.reduce_while(modules, {:ok, 0}, fn name, {:ok, total} ->
      case add_beam_atom_count(name, total, contents) do
        {:ok, next} when next <= @max_beam_atoms -> {:cont, {:ok, next}}
        {:ok, next} -> {:halt, {:ok, next}}
        error -> {:halt, error}
      end
    end)
  end

  defp add_beam_atom_count(name, total, contents) do
    with {:ok, beam} <- fetch_file(contents, "ebin/#{name}.beam"),
         {:ok, count} <- beam_atom_count(beam) do
      {:ok, total + count}
    end
  end

  defp beam_atom_count(<<"FOR1", size::unsigned-big-32, "BEAM", chunks::binary>> = beam)
       when size == byte_size(beam) - 8 do
    find_atom_count(chunks)
  end

  defp beam_atom_count(_), do: {:error, :invalid_beam}

  defp find_atom_count(<<chunk_id::binary-size(4), size::unsigned-big-32, rest::binary>>) do
    with {:ok, chunk, remaining} <- take_beam_chunk(rest, size) do
      atom_count_or_continue(chunk_id, chunk, remaining)
    end
  end

  defp find_atom_count(_), do: {:error, :invalid_beam}

  defp atom_count_or_continue(chunk_id, chunk, _remaining)
       when chunk_id in ["AtU8", "Atom"] do
    case chunk do
      <<count::signed-big-32, _::binary>> when count != 0 -> {:ok, abs(count)}
      _ -> {:error, :invalid_beam}
    end
  end

  defp atom_count_or_continue(_chunk_id, _chunk, remaining),
    do: find_atom_count(remaining)

  @doc false
  def verify_beam_modules(manifest, artifact, contents) do
    modules = Map.get(manifest, "modules")
    hashes = get_in(artifact, [:interface, :module_hashes])

    if valid_beam_hashes?(modules, hashes),
      do: verify_all_beam_modules(modules, hashes, contents),
      else: {:error, :invalid_beam_hashes}
  end

  defp valid_beam_hashes?(modules, hashes) do
    is_list(modules) and is_map(hashes) and Enum.sort(Map.keys(hashes)) == Enum.sort(modules)
  end

  defp verify_all_beam_modules(modules, hashes, contents) do
    Enum.reduce_while(modules, :ok, fn name, :ok ->
      case verify_beam_module(name, hashes, contents) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp verify_beam_module(name, hashes, contents) do
    with {:ok, beam} <- fetch_file(contents, "ebin/#{name}.beam"),
         {:ok, ^name} <- beam_module_name(beam),
         expected when is_binary(expected) <- Map.get(hashes, name),
         true <- sha256(beam) == expected do
      :ok
    else
      false -> {:error, {:module_hash_mismatch, name}}
      _ -> {:error, {:invalid_beam_metadata, name}}
    end
  end

  defp validate_load_collisions(packages) do
    modules = Enum.flat_map(packages, & &1.manifest["modules"])

    if Enum.any?(modules, fn name ->
         :code.which(String.to_existing_atom(name)) != :non_existing
       end),
       do: {:error, :module_collision},
       else: :ok
  end

  @doc false
  def load_packages(packages, order) do
    with :ok <- validate_load_collisions(packages) do
      load_validated_packages(packages, order)
    end
  end

  # The last check of the catalogs, because it asks the modules of the packages.
  defp check_abilities(packages) do
    with {:error, _} = error <- PluginCatalog.check_abilities(packages) do
      packages
      |> Enum.flat_map(& &1.manifest["modules"])
      |> Enum.map(&String.to_existing_atom/1)
      |> rollback_loaded_modules()

      error
    end
  end

  defp load_validated_packages(packages, order) do
    by_id = Map.new(packages, &{&1.manifest["id"], &1})

    case load_packages_in_order(order, by_id) do
      {:ok, _loaded} ->
        :ok

      {:error, reason, loaded} ->
        rollback_loaded_modules(loaded)
        {:error, reason}
    end
  end

  defp load_packages_in_order(order, by_id) do
    Enum.reduce_while(order, {:ok, []}, fn id, result ->
      load_next_package(id, result, by_id)
    end)
  end

  defp load_next_package(id, {:ok, loaded}, by_id) do
    case load_package(Map.fetch!(by_id, id)) do
      {:ok, package_loaded} -> {:cont, {:ok, package_loaded ++ loaded}}
      {:error, reason, attempted} -> {:halt, {:error, reason, attempted ++ loaded}}
    end
  end

  defp load_package(%{manifest: manifest, contents: contents}) do
    Enum.reduce_while(manifest["modules"], {:ok, []}, fn name, {:ok, loaded} ->
      {:ok, binary} = fetch_file(contents, "ebin/#{name}.beam")
      module = String.to_atom(name)

      case :code.load_binary(module, String.to_charlist(name <> ".beam"), binary) do
        {:module, ^module} ->
          {:cont, {:ok, [module | loaded]}}

        error ->
          attempted = attempted_modules(module, loaded)
          {:halt, {:error, {:beam_load_failed, name, error}, attempted}}
      end
    end)
  end

  defp attempted_modules(module, loaded) do
    if :code.is_loaded(module), do: [module | loaded], else: loaded
  end

  defp rollback_loaded_modules(modules) do
    Enum.each(modules, fn module ->
      :code.delete(module)
      :code.purge(module)
    end)
  end

  # The settings of a world with colossi take tens of megabytes. As a persistent term, every
  # process that asks for them reads the same copy.
  defp share(world) do
    :persistent_term.put({__MODULE__, :world}, world)
    :persistent_term.get({__MODULE__, :world})
  end

  if Mix.env() == :prod do
    defp populate(registry, _world), do: registry
  else
    defp populate(registry, world), do: Wyram.Playground.populate(registry, world)
  end

  defp select_world(directory, options, packages, game) do
    root = Keyword.get(options, :worlds) || directory |> Path.dirname() |> Path.join("worlds")
    name = Keyword.get(options, :world) || env("WYRAM_WORLD") || "default"
    build = &PluginCatalog.build(packages, game: game, saved_block_ids: &1)

    with {:ok, registry, world} <- WorldSave.select(root, name, build),
         {:ok, metadata} <- world_metadata(world.metadata, registry, name) do
      {:ok, registry, %{world | metadata: metadata} |> Map.put(:saved, world.metadata)}
    end
  end

  defp world_metadata(nil, registry, name) do
    game_seed = if registry.worldgen, do: registry.worldgen.seed, else: @default_seed

    seed =
      case env("WYRAM_SEED") do
        nil -> {:ok, WorldSave.default_seed(name, game_seed)}
        text -> WorldSave.parse_seed(text)
      end

    with {:ok, seed} <- seed, do: {:ok, WorldSave.new(registry, seed)}
  end

  # New content may extend a saved world, but never changes its seed or terrain.
  defp world_metadata(saved, registry, name) do
    if seed = env("WYRAM_SEED"),
      do: Logger.warning("World #{name} keeps its seed #{saved.seed}; ignoring seed #{seed}")

    {:ok, %{saved | plugins: registry.versions, blocks: registry.blocks}}
  end

  defp env(name) do
    case System.get_env(name) do
      "" -> nil
      value -> value
    end
  end

  defp find_module_atom(<<chunk_id::binary-size(4), size::unsigned-big-32, rest::binary>>) do
    with {:ok, chunk, remaining} <- take_beam_chunk(rest, size) do
      module_atom_or_continue(chunk_id, chunk, remaining)
    end
  end

  defp find_module_atom(_), do: {:error, :invalid_beam}

  defp module_atom_or_continue(chunk_id, chunk, _remaining) when chunk_id in ["AtU8", "Atom"],
    do: first_atom(chunk)

  defp module_atom_or_continue(_chunk_id, _chunk, remaining),
    do: find_module_atom(remaining)

  defp take_beam_chunk(rest, size) when byte_size(rest) >= size do
    <<chunk::binary-size(^size), tail::binary>> = rest
    padding = rem(4 - rem(size, 4), 4)

    if byte_size(tail) >= padding do
      <<_pad::binary-size(^padding), remaining::binary>> = tail
      {:ok, chunk, remaining}
    else
      {:error, :invalid_beam}
    end
  end

  defp take_beam_chunk(_rest, _size), do: {:error, :invalid_beam}

  defp first_atom(<<count::signed-big-32, rest::binary>>) when count > 0 do
    with <<length, tail::binary>> <- rest,
         true <- byte_size(tail) >= length,
         <<name::binary-size(^length), _::binary>> <- tail,
         true <- String.valid?(name) do
      {:ok, name}
    else
      _ -> {:error, :invalid_beam}
    end
  end

  defp first_atom(<<count::signed-big-32, rest::binary>>) when count < 0 do
    with {:ok, length, rest} <- decode_atom_length(rest),
         true <- length <= byte_size(rest),
         <<name::binary-size(^length), _::binary>> <- rest,
         true <- String.valid?(name) do
      {:ok, name}
    else
      _ -> {:error, :invalid_beam}
    end
  end

  defp first_atom(_), do: {:error, :invalid_beam}

  defp decode_atom_length(<<first, rest::binary>>) when (first &&& 0x08) != 0 do
    case rest do
      <<second, tail::binary>> -> {:ok, (first &&& 0xE0) <<< 3 ||| second, tail}
      _ -> {:error, :invalid_beam}
    end
  end

  defp decode_atom_length(<<first, rest::binary>>) when (first &&& 0xF0) != 0xF0,
    do: {:ok, first >>> 4, rest}

  defp decode_atom_length(_), do: {:error, :invalid_beam}

  defp valid_module_name?(name), do: ModuleName.valid_string?(name)

  defp valid_id?(id) when is_binary(id), do: Regex.match?(~r/^[a-z][a-z0-9_-]*$/, id)
  defp valid_id?(_), do: false

  defp sha256(bytes), do: :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)
  defp major_minor(%Version{major: major, minor: minor}), do: "#{major}.#{minor}"
end
