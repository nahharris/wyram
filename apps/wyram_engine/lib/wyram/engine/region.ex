defmodule Wyram.Engine.Region do
  @moduledoc """
  Owns the chunk data (`Wyram.Engine.ChunkData`) for one 4 by 4 chunk-column region.

  Edits are saved to the region's own file in the background, at most about a second
  after they are made. An orderly stop also records which liquids still have work; after
  a crash they are found again by rechecking the saved chunks.

  A region without recent use, unsaved edits or pending liquids unloads itself. While it is
  in use, it forgets unedited chunks that nobody asked for since the last idle check. They
  are generated again when they are needed.
  """
  use GenServer, restart: :transient, shutdown: 30_000
  require Logger

  alias Wyram.Engine.Evidence, warn: false

  alias Wyram.Engine.{
    Atmosphere,
    ClientPort,
    LiquidFlow,
    LiquidSimulation,
    Native,
    PluginManager,
    RegionSave,
    Submerged,
    World,
    WorldGenerator
  }

  @idle_check_ms 30_000
  @save_ms 1_000
  @retry_ms 5_000
  @new_save %{chunks: %{}, pending: [], clean: true}

  defmacrop observe(event) do
    if Mix.env() != :prod, do: event
  end

  defmacrop observe_save(call, contents) do
    if Mix.env() == :prod do
      call
    else
      quote do
        Evidence.persisted(unquote(call), unquote(contents).chunks)
      end
    end
  end

  def start_link(region) do
    GenServer.start_link(__MODULE__, region,
      name: {:via, Registry, {Wyram.Engine.RegionRegistry, region}}
    )
  end

  @impl true
  def init(region) do
    # Orderly shutdown must reach terminate/2.
    Process.flag(:trap_exit, true)
    path = RegionSave.path(World.directory(), region)
    save = load(path)

    state = %{
      path: path,
      dirty: false,
      # What the file says about liquids, and the scheduled or running background save.
      closed: {save.clean, save.pending},
      saving: nil,
      chunks: save.chunks,
      pending: %{},
      liquids: PluginManager.liquids(),
      placeable: Map.values(PluginManager.placeable()),
      generation: World.generation(),
      # Both since the last idle check.
      used: true,
      asked: MapSet.new()
    }

    if save.pending != [], do: LiquidSimulation.changed(save.pending, 100)
    if not save.clean, do: seed_liquids(state)
    Process.send_after(self(), :idle_check, @idle_check_ms)
    {:ok, state}
  end

  # Does not count as use: distant terrain alone must not keep a region loaded.
  @impl true
  def handle_call(:edited_chunks, _from, state), do: {:reply, edited(state), state}
  def handle_call(request, _from, state), do: serve(request, %{state | used: true})

  defp serve({:chunk, key}, state) do
    {chunk, state} = ensure_chunk(state, key)
    {:reply, chunk, state}
  end

  defp serve({:chunks, keys}, state) do
    state = ensure_chunks(state, keys)
    {:reply, Enum.map(keys, &{&1, state.chunks[&1].data}), state}
  end

  defp serve({:chunk_snapshots, keys}, state) do
    state = ensure_chunks(state, keys)
    {:reply, Enum.map(keys, &{&1, state.chunks[&1]}), state}
  end

  defp serve({:block, key, local}, state) do
    {chunk, state} = ensure_chunk(state, key)
    {:ok, id} = apply(Native, :read_block, [chunk.data | Tuple.to_list(local)])
    {:reply, id, state}
  end

  defp serve({:weather, key, local, ids, w, bolt}, state),
    do: weather(state, key, local, ids, w, bolt)

  defp serve({:empty_catcher, key, local, full, empty}, state),
    do: edit_block(state, key, local, empty, full)

  defp serve({:harvest, key, local, expected}, state) do
    edit_block(state, key, local, 0, expected)
  end

  defp serve({:set, key, local, id}, state) do
    if id in state.placeable or id == 0 do
      edit_block(state, key, local, id)
    else
      {:reply, {:error, :unknown_block}, state}
    end
  end

  defp serve({:read_blocks, entries}, state) do
    {values, state} =
      entries
      |> Enum.group_by(&elem(&1, 1))
      |> Enum.map_reduce(state, fn {key, entries}, acc ->
        {chunk, acc} = ensure_chunk(acc, key)
        {:ok, ids} = Native.read_blocks(chunk.data, Enum.map(entries, &elem(&1, 2)))
        {Enum.zip(Enum.map(entries, &elem(&1, 0)), ids), acc}
      end)

    {:reply, List.flatten(values), state}
  end

  defp serve({:liquid_frontier, now, limit}, state) do
    positions =
      state.pending
      |> Enum.filter(fn {_, due} -> due <= now end)
      |> Enum.sort_by(fn {position, due} -> {due, position} end)
      |> Enum.take(limit)
      |> Enum.map(&elem(&1, 0))

    pending = Map.drop(state.pending, positions)
    {:reply, {positions, next_due(pending)}, %{state | pending: pending}}
  end

  defp serve({:liquid_edits, entries}, state) do
    state =
      entries
      |> Enum.group_by(&elem(&1, 1))
      |> Enum.reduce(state, fn {key, batch}, acc -> apply_liquid_batch(acc, key, batch) end)

    {:reply, :ok, state}
  end

  defp serve(:save, state) do
    state = await_save(state)

    if state.dirty do
      case write(state.path, contents(state, false)) do
        :ok -> {:reply, :ok, saved(state)}
        error -> {:reply, error, state}
      end
    else
      {:reply, :ok, state}
    end
  end

  defp serve({:schedule_liquids, entries, due}, state) do
    pending =
      Enum.reduce(entries, state.pending, fn {position, _, _}, acc ->
        # A newer cause postpones reevaluation until its material's flow interval elapses.
        Map.update(acc, position, due, &max(&1, due))
      end)

    {:reply, next_due(pending), %{state | pending: pending}}
  end

  @impl true
  def handle_cast(:seed_liquids, state) do
    seed_liquids(state)
    {:noreply, state}
  end

  @impl true
  def handle_info(
        :idle_check,
        %{used: false, dirty: false, pending: pending} = state
      )
      when map_size(pending) == 0,
      do: {:stop, :normal, state}

  def handle_info(:idle_check, state) do
    Process.send_after(self(), :idle_check, @idle_check_ms)
    {:noreply, %{forget_unasked(state) | used: false, asked: MapSet.new()}}
  end

  def handle_info(:collect_garbage, state) do
    :erlang.garbage_collect()
    {:noreply, state}
  end

  def handle_info(:save, %{dirty: false} = state), do: {:noreply, %{state | saving: nil}}

  def handle_info(:save, state) do
    contents = contents(state, false)

    task =
      Task.Supervisor.async_nolink(Wyram.Engine.StreamSupervisor, fn ->
        write(state.path, contents)
      end)

    {:noreply, %{saved(state) | saving: task}}
  end

  def handle_info({ref, result}, %{saving: %Task{ref: ref}} = state) do
    Process.demonitor(ref, [:flush])
    {:noreply, finish_save(state, result)}
  end

  def handle_info({:DOWN, ref, :process, _, reason}, %{saving: %Task{ref: ref}} = state),
    do: {:noreply, finish_save(state, {:error, reason})}

  # A linked process that ended normally, such as a port, does not affect the region.
  def handle_info({:EXIT, _, _}, state), do: {:noreply, state}

  @impl true
  def terminate(reason, state) do
    state = await_save(state)
    clean = reason in [:normal, :shutdown] or match?({:shutdown, _}, reason)
    contents = contents(state, clean)

    if state.dirty or {clean, contents.pending} != state.closed do
      case write(state.path, contents) do
        :ok -> :ok
        error -> Logger.error("Could not save #{state.path}: #{inspect(error)}")
      end
    end
  end

  defp load(path) do
    case RegionSave.read(path) do
      {:ok, nil} ->
        @new_save

      {:ok, save} ->
        save

      {:error, :invalid_region_save} ->
        # Keep the damaged file for recovery instead of overwriting it with new edits.
        aside = "#{path}.damaged-#{System.os_time(:second)}"
        :ok = File.rename(path, aside)
        Logger.error("#{path} is damaged. Its edits are not loaded; the file is now #{aside}")
        @new_save

      {:error, reason} ->
        raise File.Error, reason: reason, action: "read region", path: path
    end
  end

  defp contents(state, clean) do
    %{
      chunks: edited(state),
      pending: state.pending |> Map.keys() |> Enum.sort(),
      clean: clean
    }
  end

  defp edited(state), do: Map.filter(state.chunks, fn {_, chunk} -> chunk.revision > 0 end)

  defp write(path, contents) do
    observe_save(
      with(:ok <- World.prepare_save(), do: RegionSave.write(path, contents)),
      contents
    )
  catch
    :exit, reason -> {:error, reason}
  end

  defp mark_dirty(state), do: schedule_save(%{state | dirty: true}, @save_ms)

  defp schedule_save(%{saving: nil} = state, delay) do
    Process.send_after(self(), :save, delay)
    %{state | saving: :scheduled}
  end

  defp schedule_save(state, _delay), do: state

  defp saved(state), do: %{state | dirty: false, closed: nil}

  defp finish_save(state, :ok) do
    state = %{state | saving: nil}
    if state.dirty, do: schedule_save(state, @save_ms), else: state
  end

  defp finish_save(state, error) do
    Logger.warning("Could not save #{state.path}, trying again: #{inspect(error)}")
    schedule_save(%{state | saving: nil, dirty: true}, @retry_ms)
  end

  defp await_save(%{saving: %Task{} = task} = state) do
    case Task.yield(task, 20_000) || Task.shutdown(task) do
      {:ok, :ok} -> %{state | saving: nil}
      _ -> %{state | saving: nil, dirty: true}
    end
  end

  defp await_save(state), do: state

  defp next_due(pending), do: pending |> Map.values() |> Enum.min(fn -> nil end)

  defp apply_liquid_batch(state, key, entries) do
    {chunk, state} = ensure_chunk(state, key)
    batch = Enum.map(entries, fn {_, _, {x, y, z}, expected, id} -> {x, y, z, expected, id} end)

    allowed? = fn {_, _, _, old, new} -> LiquidFlow.may_write?(old, new, state.liquids) end

    with true <- Enum.all?(entries, allowed?),
         {:ok, data} <- Native.compare_write_blocks(chunk.data, batch) do
      Enum.each(entries, fn {position, _, _, expected, id} ->
        notify_liquid(position, expected, id, state.liquids)
      end)

      commit_edit(state, key, chunk.revision + 1, data)
    else
      _ ->
        LiquidSimulation.changed(Enum.map(entries, &elem(&1, 0)), 100)
        state
    end
  end

  defp notify_liquid(position, old, id, table) do
    settings = table[id] || table[old]
    delay = if settings, do: settings.flow_ms, else: 100
    LiquidSimulation.changed([position], delay)
  end

  defp seed_liquids(state) do
    Enum.each(state.chunks, fn {key, chunk} -> seed_chunk(key, chunk.data, state.liquids) end)
  end

  defp seed_chunk(_key, _data, table) when map_size(table) == 0, do: :ok

  defp seed_chunk({cx, cy, cz}, data, table) do
    {:ok, positions} = Native.liquid_positions(data, Map.keys(table))
    positions = Enum.map(positions, fn {x, y, z} -> {cx * 16 + x, cy * 16 + y, cz * 16 + z} end)
    if positions != [], do: LiquidSimulation.changed(positions, 100)
  end

  defp edit_block(state, key, local, id, expected \\ nil) do
    {chunk, state} = ensure_chunk(state, key)
    place = Tuple.to_list(local)

    # The owner of the place decides what stays there, so no other edit can come in between.
    with {:ok, old} <- apply(Native, :read_block, [chunk.data | place]),
         true <- is_nil(expected) or old == expected,
         id = Submerged.put(id, old, state.liquids),
         {:ok, data} <- apply(Native, :write_block, [chunk.data | place] ++ [id]) do
      notify_edit(key, local, old, id, state.liquids)
      revision = chunk.revision + 1
      {:reply, {:ok, revision}, commit_edit(state, key, revision, data)}
    else
      false -> {:reply, {:error, :changed}, state}
      {:error, _} -> {:reply, {:error, :invalid_block}, state}
    end
  end

  defp notify_edit({cx, cy, cz}, {x, y, z}, old, id, table) do
    if map_size(table) > 0,
      do: notify_liquid({cx * 16 + x, cy * 16 + y, cz * 16 + z}, old, id, table)
  end

  # All edited chunks stay resident, including roofs above the view.
  # Never generate an absent chunk just to lay cover.
  defp weather(state, {cx, cy, cz}, {x, y, z}, ids, w, bolt) do
    top =
      state.chunks
      |> Enum.filter(fn {{a, b, c}, _} -> a == cx and c == cz and b >= cy end)
      |> Enum.sort_by(fn {{_, b, _}, _} -> -b end)
      |> Enum.find_value(fn {{_, level, _} = key, chunk} ->
        first = if level == cy, do: y, else: 0
        positions = for j <- 15..first//-1, do: {x, j, z}
        {:ok, values} = Native.read_blocks(chunk.data, positions)

        case Enum.find_index(values, &(&1 != 0)) do
          nil -> nil
          i -> {key, 15 - i, Enum.at(values, i)}
        end
      end)

    weather_top(state, top, x, z, ids, w, bolt)
  end

  defp weather_top(state, nil, _, _, _, _, _), do: {:reply, :skip, state}

  defp weather_top(state, {{a, b, c} = key, y, id}, x, z, ids, w, bolt) do
    above = {a, b + div(y + 1, 16), c}
    j = rem(y + 1, 16)

    w =
      Atmosphere.receive_at(w, b * 16 + y, nearby_heat(state.chunks[key].data, x, y, z, ids.heat))

    hollow = w.contact.rain > 0 and hollow?(state.chunks[above], x, j, z)

    edit =
      case Atmosphere.deposit(ids, id, w, bolt, hollow) do
        {:above, next}
        when is_map_key(state.chunks, above) and not is_map_key(state.liquids, id) ->
          edit_block(state, above, {x, j, z}, next, 0)

        {:replace, next} ->
          edit_block(state, key, {x, y, z}, next, id)

        _ ->
          {:reply, :skip, state}
      end

    {:reply, result, updated} = edit
    {:reply, if(bolt, do: {:hit, b * 16 + y}, else: result), updated}
  end

  defp nearby_heat(data, x, y, z, hot) do
    points =
      for {i, j, k} <- [
            {x, y, z},
            {x - 1, y, z},
            {x + 1, y, z},
            {x, y, z + 1},
            {x, y, z - 1},
            {x, y - 1, z}
          ],
          i in 0..15,
          j in 0..15,
          k in 0..15,
          do: {i, j, k}

    {:ok, blocks} = Native.read_blocks(data, points)
    if Enum.any?(blocks, &MapSet.member?(hot, &1)), do: 28, else: 0
  end

  defp hollow?(%{data: data}, x, y, z) when x in 1..14 and z in 1..14 do
    {:ok, neighbours} =
      Native.read_blocks(data, [{x + 1, y, z}, {x - 1, y, z}, {x, y, z + 1}, {x, y, z - 1}])

    Enum.all?(neighbours, &(&1 != 0))
  end

  defp hollow?(_, _, _, _), do: false

  defp commit_edit(state, key, revision, data) do
    observe(Evidence.committed(key, revision))
    ClientPort.publish_chunk(key, revision, data)
    mark_dirty(put_in(state.chunks[key], %{data: data, revision: revision}))
  end

  # Edited chunks always stay, whether or not they are saved.
  defp forget_unasked(state) do
    kept =
      Map.filter(state.chunks, fn {key, chunk} ->
        keep_chunk?(chunk.revision, MapSet.member?(state.asked, key))
      end)

    # The data lies outside the process, which frees it only when it collects garbage.
    if map_size(kept) < map_size(state.chunks), do: send(self(), :collect_garbage)
    %{state | chunks: kept}
  end

  defp keep_chunk?(revision, asked), do: revision > 0 or asked

  defp ensure_chunk(state, key) do
    state = ensure_chunks(state, [key])
    {state.chunks[key], state}
  end

  defp ensure_chunks(state, keys) do
    missing = keys |> Enum.uniq() |> Enum.reject(&Map.has_key?(state.chunks, &1))
    generated = WorldGenerator.chunks(state.generation, missing)
    state = %{state | asked: MapSet.union(state.asked, MapSet.new(keys))}

    Enum.reduce(generated, state, fn {key, data}, acc ->
      # Worldgen liquids are stable sources. Edits wake adjacent liquid cells; do not queue entire oceans.
      if is_nil(state.generation.resource), do: seed_chunk(key, data, state.liquids)
      put_in(acc.chunks[key], %{data: data, revision: 0})
    end)
  end
end
