defmodule Wyram.Engine.World do
  @moduledoc "Routes chunk operations to region actors and holds the current world's settings."
  use GenServer

  alias Wyram.Engine.{
    ChunkData,
    Native,
    PluginManager,
    Region,
    RegionSave,
    WorldGenerator,
    WorldSave
  }

  @region_side 4
  @chunk_side 16
  @coordinate_limit 1_000_000
  @air_chunk %{data: ChunkData.air(), revision: 0}

  def start_link(options), do: GenServer.start_link(__MODULE__, options, name: __MODULE__)

  @spec get_chunk(integer(), integer(), integer()) ::
          %{data: ChunkData.t(), revision: non_neg_integer()}
  def get_chunk(cx, cy, cz) do
    if supported_key?({cx, cy, cz}),
      do: call_region(region(cx, cz), {:chunk, {cx, cy, cz}}),
      else: @air_chunk
  end

  def generation, do: GenServer.call(__MODULE__, :generation)

  def surface_definitions(definitions) do
    case generation() do
      %{spawn: spawn} -> spawn_around(spawn, definitions)
      %{resource: nil} -> definitions
      %{resource: resource} -> place_definitions(resource, definitions)
    end
  end

  defp spawn_around({x, y, z}, definitions) do
    Enum.map(definitions, fn definition ->
      {dx, _, dz} = definition.position
      %{definition | position: {x + dx, y + 0.05, z + dz}}
    end)
  end

  defp place_definitions(resource, definitions) do
    {sx, _, sz} = Native.generator_spawn(resource)

    positions =
      Enum.map(definitions, fn definition ->
        {x, _, z} = definition.position
        {x + sx, z + sz}
      end)

    samples =
      Enum.flat_map(positions, fn {x, z} ->
        for dx <- [-0.5, 0.5], dz <- [-0.5, 0.5], do: {floor(x + dx), floor(z + dz)}
      end)

    {:ok, heights} = Native.surface_heights(resource, samples)

    definitions
    |> Enum.zip(positions)
    |> Enum.zip(Enum.chunk_every(heights, 4))
    |> Enum.map(fn {{definition, {x, z}}, samples} ->
      %{definition | position: {x, Enum.max(samples) + 0.05, z}}
    end)
  end

  @spec get_chunks([{integer(), integer(), integer()}]) :: [
          {{integer(), integer(), integer()}, binary()}
        ]
  def get_chunks(keys) do
    Enum.map(get_chunk_snapshots(keys), fn {key, chunk} -> {key, chunk.data} end)
  end

  def get_chunk_snapshots(keys) do
    {supported, outside} = keys |> Enum.uniq() |> Enum.split_with(&supported_key?/1)

    chunks =
      supported
      |> Enum.group_by(fn {cx, _cy, cz} -> region(cx, cz) end)
      |> Enum.flat_map(fn {region, owned} -> call_region(region, {:chunk_snapshots, owned}) end)

    chunks ++ Enum.map(outside, &{&1, @air_chunk})
  end

  @spec get_block(integer(), integer(), integer()) :: non_neg_integer()
  def get_block(x, y, z) do
    if supported_position?({x, y, z}) do
      {key, local} = address({x, y, z})
      call_region(region(key), {:block, key, local})
    else
      0
    end
  end

  @typedoc """
  Shows that a player paid for a block: its number, the one before it that this region has not saved yet or 0, and
  the process that waits for its save. See `Wyram.Engine.Carried`.
  """
  @type receipt :: {pos_integer(), non_neg_integer(), pid()}

  @doc """
  Put a block somewhere, or 0 to empty the place. A block that a player paid for comes with a receipt.
  """
  @spec set_block(
          integer(),
          integer(),
          integer(),
          non_neg_integer(),
          receipt() | nil
        ) :: {:ok, non_neg_integer()} | {:error, atom()}
  def set_block(x, y, z, id, receipt \\ nil) do
    %{bounds: {low, high}} = generation()

    if supported_position?({x, y, z}) and y in low..high do
      {key, local} = address({x, y, z})
      call_region(region(key), {:set, key, local, id, receipt})
    else
      {:error, :out_of_world}
    end
  end

  @doc "The region that owns a place."
  @spec region_at({integer(), integer(), integer()}) :: {integer(), integer()}
  def region_at(position) do
    {key, _local} = address(position)
    region(key)
  end

  @doc """
  The highest receipt that a region knows, the highest one that is surely on the disk, and its owner. A region
  without an owner stays that way, and its file answers. `payer` hears of its saves from now on.
  """
  @spec receipts({integer(), integer()}, pid()) ::
          {non_neg_integer(), non_neg_integer(), pid() | nil} | {:error, term()}
  def receipts(region, payer) do
    case Registry.lookup(Wyram.Engine.RegionRegistry, region) do
      [{pid, _}] -> GenServer.call(pid, {:receipts, payer})
      [] -> saved_receipts(region)
    end
  catch
    :exit, {reason, _} when reason in [:normal, :noproc, :shutdown] -> saved_receipts(region)
    :exit, reason -> {:error, reason}
  end

  defp saved_receipts(region) do
    case RegionSave.read(RegionSave.path(directory(), region)) do
      {:ok, nil} -> {0, 0, nil}
      {:ok, save} -> {Map.get(save, :receipt, 0), Map.get(save, :receipt, 0), nil}
      error -> error
    end
  end

  @doc "Remove one food plant only if the region still sees the aimed block."
  def harvest(position, expected) when is_integer(expected) and expected > 0 do
    {key, local} = address(position)
    call_region(region(key), {:harvest, key, local, expected})
  end

  def get_blocks(positions) do
    {supported, outside} = positions |> Enum.uniq() |> Enum.split_with(&supported_position?/1)

    values =
      supported
      |> group_positions()
      |> Enum.flat_map(fn {region, entries} -> call_region(region, {:read_blocks, entries}) end)

    Map.new(values ++ Enum.map(outside, &{&1, 0}))
  end

  @doc "Queues liquid cells and returns when each touched region next has work due."
  @spec schedule_liquids([{integer(), integer(), integer()}], integer()) :: [
          {{integer(), integer()}, integer()}
        ]
  def schedule_liquids(positions, due) do
    %{bounds: {low, high}} = generation()

    positions =
      Enum.filter(positions, fn {_, y, _} = position ->
        supported_position?(position) and y in low..high
      end)

    Enum.flat_map(group_positions(positions), fn {region, entries} ->
      schedule_region(region, entries, due)
    end)
  end

  # A crashed owner wakes its saved liquids again when it restarts.
  defp schedule_region(region, entries, due) do
    [{region, call_region(region, {:schedule_liquids, entries, due})}]
  catch
    :exit, _ -> []
  end

  @doc "Takes up to `limit` due liquid cells, with the due time of the region's remaining work."
  @spec liquid_frontier({integer(), integer()}, integer(), pos_integer()) ::
          {[{integer(), integer(), integer()}], integer() | nil}
  def liquid_frontier(region, now, limit), do: call_region(region, {:liquid_frontier, now, limit})

  def apply_liquid_edits(edits) do
    %{bounds: {low, high}} = generation()

    edits
    |> Enum.filter(fn {{_, y, _} = position, _, _} ->
      supported_position?(position) and y in low..high
    end)
    |> Enum.group_by(fn {{x, _, z}, _, _} ->
      region(Integer.floor_div(x, 16), Integer.floor_div(z, 16))
    end)
    |> Enum.each(fn {region, owned} ->
      entries =
        Enum.map(owned, fn {position, expected, id} ->
          {key, local} = address(position)
          {position, key, local, expected, id}
        end)

      call_region(region, {:liquid_edits, entries})
    end)
  end

  defp supported_position?(position),
    do:
      position |> Tuple.to_list() |> Enum.all?(&(is_integer(&1) and abs(&1) <= @coordinate_limit))

  defp supported_key?(key),
    do:
      key
      |> Tuple.to_list()
      |> Enum.all?(&(is_integer(&1) and abs(&1) <= div(@coordinate_limit, @chunk_side)))

  defp group_positions(positions) do
    positions
    |> Enum.map(fn position ->
      {key, local} = address(position)
      {position, key, local}
    end)
    |> Enum.group_by(fn {_, key, _} -> region(key) end)
  end

  defp region({cx, _cy, cz}), do: region(cx, cz)

  defp region(cx, cz),
    do: {Integer.floor_div(cx, @region_side), Integer.floor_div(cz, @region_side)}

  # An idle owner may unload between lookup and call. A normal exit means it never
  # handled the message, so asking its successor is safe, including for edits.
  defp call_region(region, message, timeout \\ 5_000) do
    GenServer.call(owner(region), message, timeout)
  catch
    :exit, {reason, _} when reason in [:normal, :noproc] -> call_region(region, message, timeout)
  end

  @doc "The owner of the region at a place, which starts if there is none."
  @spec owner_at({integer(), integer(), integer()}) :: pid()
  def owner_at(position), do: position |> region_at() |> owner()

  @spec region_pid(integer(), integer()) :: pid()
  def region_pid(cx, cz), do: owner(region(cx, cz))

  defp owner(region) do
    case Registry.lookup(Wyram.Engine.RegionRegistry, region) do
      [{pid, _}] -> if(Process.alive?(pid), do: pid, else: start_region(region))
      [] -> start_region(region)
    end
  end

  @doc """
  Chunks of the given regions that differ from generated terrain. Regions that are not
  loaded stay that way: their edits are read from their files.
  """
  @spec edited_chunks([{integer(), integer()}]) :: [{{integer(), integer(), integer()}, binary()}]
  def edited_chunks(regions) do
    directory = directory()

    for region <- regions,
        {key, %{data: data}} <- edited_region(region, directory),
        do: {key, data}
  end

  defp edited_region(region, directory) do
    case Registry.lookup(Wyram.Engine.RegionRegistry, region) do
      [{pid, _}] -> GenServer.call(pid, :edited_chunks)
      [] -> saved_region(region, directory)
    end
  catch
    # The owner just unloaded, so its file is complete.
    :exit, {reason, _} when reason in [:normal, :noproc, :shutdown] ->
      saved_region(region, directory)
  end

  # The owner reports a damaged file when it loads; from afar its edits are just missing.
  defp saved_region(region, directory) do
    case RegionSave.read(RegionSave.path(directory, region)) do
      {:ok, %{chunks: chunks}} -> chunks
      _ -> %{}
    end
  end

  @doc "Directory that holds the current world's files."
  @spec directory() :: Path.t()
  def directory, do: GenServer.call(__MODULE__, :directory)

  @doc "Makes sure the world's own file describes everything a region file may contain."
  @spec prepare_save() :: :ok | {:error, atom()}
  def prepare_save, do: GenServer.call(__MODULE__, :prepare_save, 30_000)

  @doc "Writes every unsaved edit now. Play does not need it: regions save themselves."
  @spec save() :: :ok | {:error, term()}
  def save do
    Wyram.Engine.RegionRegistry
    |> Registry.select([{{:"$1", :_, :_}, [], [:"$1"]}])
    |> Enum.map(&call_region(&1, :save, 60_000))
    |> Enum.find(:ok, &(&1 != :ok))
  end

  @impl true
  def init(_options) do
    world = PluginManager.world()

    case WorldGenerator.open(world.metadata.generator, world.metadata.seed) do
      {:ok, generation} -> {:ok, Map.put(world, :generation, generation)}
      {:error, reason} -> {:stop, reason}
    end
  end

  @impl true
  def handle_call(:generation, _from, state), do: {:reply, state.generation, state}
  def handle_call(:directory, _from, state), do: {:reply, state.directory, state}

  def handle_call(:prepare_save, _from, %{saved: metadata, metadata: metadata} = state),
    do: {:reply, :ok, state}

  def handle_call(:prepare_save, _from, state) do
    case WorldSave.write(state.directory, state.metadata) do
      :ok -> {:reply, :ok, %{state | saved: state.metadata}}
      error -> {:reply, error, state}
    end
  end

  defp start_region(region) do
    case DynamicSupervisor.start_child(Wyram.Engine.RegionSupervisor, {Region, region}) do
      {:ok, pid} -> pid
      {:error, {:already_started, pid}} -> pid
      {:error, reason} -> raise "could not start region #{inspect(region)}: #{inspect(reason)}"
    end
  end

  defp address({x, y, z}) do
    {{Integer.floor_div(x, @chunk_side), Integer.floor_div(y, @chunk_side),
      Integer.floor_div(z, @chunk_side)},
     {Integer.mod(x, @chunk_side), Integer.mod(y, @chunk_side), Integer.mod(z, @chunk_side)}}
  end
end
