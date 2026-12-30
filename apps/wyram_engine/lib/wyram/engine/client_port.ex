defmodule Wyram.Engine.ClientPort do
  @moduledoc "Bounded binary transport to the native graphics client."
  use GenServer
  alias Wyram.Character.{Gadget, Weapon}
  alias Wyram.Engine.Play, warn: false
  alias Wyram.Engine.Trace, warn: false
  alias Wyram.Item
  require Logger

  alias Wyram.Engine.{
    Characters,
    ChunkData,
    ChunkLoader,
    ChunkStream,
    ChunkWire,
    DistantTerrain,
    DistantWire,
    Native,
    Paths,
    PluginManager,
    Sky,
    World,
    WorldSave
  }

  @chunk_side 16
  # The client fills in what happens between two messages.
  @sky_every 1_000

  defmacrop for_client(batch) do
    if Mix.env() == :prod, do: batch, else: quote(do: Trace.annotate(unquote(batch)))
  end

  defmacrop observe_frame(packet) do
    if Mix.env() != :prod, do: quote(do: Trace.acknowledge(unquote(packet)))
  end

  def start_link(_), do: GenServer.start_link(__MODULE__, [], name: __MODULE__)

  @spec publish_chunk({integer(), integer(), integer()}, non_neg_integer(), binary()) :: :ok
  def publish_chunk(key, revision, data) do
    GenServer.cast(__MODULE__, {:publish_chunk, key, revision, data})
  end

  def snapshot, do: GenServer.call(__MODULE__, :snapshot)

  @doc "The first packet of a session: the blocks, the characters and how far land reaches."
  @spec hello(map()) :: map()
  def hello(distant) do
    {weapons, gadgets} = {PluginManager.weapons(), PluginManager.gadgets()}

    %{
      type: "hello",
      colors: PluginManager.block_colors(),
      textures: PluginManager.block_textures(),
      icons: PluginManager.block_icons(),
      descriptors: PluginManager.render_descriptors(),
      noncolliding: PluginManager.noncolliding(),
      connecting: Enum.map(PluginManager.collision().connecting, &Tuple.to_list/1),
      refusing_hooks: PluginManager.refusing_hooks(),
      characters: Characters.latest(),
      world_start: Characters.world_start(),
      distant: distant,
      models: PluginManager.character_models(),
      poses: PluginManager.character_poses(),
      weapons: Enum.map(weapons, &Weapon.to_wire/1),
      gadgets: Enum.map(gadgets, &Gadget.to_wire/1),
      items: items(weapons, gadgets),
      tabs: PluginManager.tabs(),
      biomes: PluginManager.biome_names(),
      projectiles: Enum.map(PluginManager.projectiles(), &Map.take(&1, [:id, :boxes, :spin])),
      notices: WorldSave.notices(PluginManager.world())
    }
  end

  # The client knows blocks, weapons and gadgets by number.
  defp items(weapons, gadgets) do
    places = fn all -> Map.new(Enum.with_index(all), fn {%{id: id}, place} -> {id, place} end) end

    numbers = %{
      block: PluginManager.placeable(),
      weapon: places.(weapons),
      gadget: places.(gadgets)
    }

    Enum.map(PluginManager.items(), &Item.to_wire(&1, numbers))
  end

  @spec await_exit() :: {:ok, non_neg_integer()} | {:error, :client_unavailable}
  def await_exit, do: GenServer.call(__MODULE__, :await_exit, :infinity)

  if Mix.env() != :prod do
    def benchmark_yaw(yaw), do: GenServer.cast(__MODULE__, {:benchmark_yaw, yaw})

    def teleport(x, y, z, yaw, pitch),
      do: GenServer.call(__MODULE__, {:teleport, x, y, z, yaw, pitch})

    def play(packet), do: GenServer.call(__MODULE__, {:play, packet})
  end

  @impl true
  def init(_) do
    Process.flag(:trap_exit, true)
    executable = Paths.client_executable()

    if File.regular?(executable) do
      port =
        Port.open({:spawn_executable, String.to_charlist(executable)}, [
          :binary,
          :exit_status,
          {:packet, 4},
          :hide
        ])

      state = initial_state(port)
      send(self(), :initialize)
      {:ok, state}
    else
      Logger.warning("Native client unavailable at #{executable}; engine running headlessly")
      {:ok, initial_state(nil)}
    end
  end

  @impl true
  def handle_info(:initialize, state) do
    send_packet(state.port, hello(distant_view(state)))

    Characters.connect()
    player = Enum.find(Characters.latest(), &(&1.id == "player"))
    send(self(), :sky)
    {:noreply, stream(%{state | player: player}, center(player))}
  end

  def handle_info(:sky, %{port: nil} = state), do: {:noreply, state}

  def handle_info(:sky, state) do
    send_sky(state)
    Process.send_after(self(), :sky, @sky_every)
    {:noreply, state}
  end

  def handle_info({:stream_batch, ref}, %{stream_ref: ref, port: port} = state)
      when not is_nil(port) do
    {:noreply, %{state | loader: ChunkLoader.dispatch(state.loader)}}
  end

  def handle_info({:stream_batch, _}, state), do: {:noreply, state}

  def handle_info({ref, chunks}, state) when is_reference(ref) and is_list(chunks) do
    {loader, accepted} = ChunkLoader.complete(state.loader, ref, chunks)

    send_chunks(state, accepted)
    sent = Enum.reduce(accepted, state.sent, fn {key, _}, acc -> MapSet.put(acc, key) end)
    state = %{state | sent: sent, loader: ChunkLoader.dispatch(loader)}
    {:noreply, load_distant(state)}
  end

  def handle_info({ref, {:distant, _} = result}, state) when is_reference(ref) do
    {distant, tiles} = DistantTerrain.complete(state.distant, ref, result)
    if tiles != [], do: send_payload(state.port, DistantWire.encode(tiles))
    {:noreply, load_distant(%{state | distant: distant})}
  end

  def handle_info(:refresh_distant, state),
    do: {:noreply, load_distant(%{state | distant: DistantTerrain.refresh(state.distant)})}

  def handle_info({:DOWN, ref, :process, _pid, reason}, %{distant: %{tasks: tasks}} = state)
      when is_map_key(tasks, ref) do
    Logger.error("Distant terrain is incomplete: #{inspect(reason)}")
    {:noreply, %{state | distant: %{state.distant | tasks: Map.delete(tasks, ref)}}}
  end

  def handle_info({:DOWN, ref, :process, _pid, reason}, state) do
    if Map.has_key?(state.loader.tasks, ref),
      do: {:stop, {:chunk_request_failed, reason}, state},
      else: {:noreply, state}
  end

  def handle_info({port, {:data, bytes}}, %{port: port} = state) do
    case Jason.decode(bytes) do
      {:ok, packet} -> {:noreply, handle_packet(packet, state)}
      _ -> {:noreply, state}
    end
  end

  def handle_info({port, {:exit_status, status}}, %{port: port} = state) do
    if status != 0, do: Logger.warning("Native client exited with status #{status}")
    Characters.disconnect()
    Enum.each(state.exit_waiters, &GenServer.reply(&1, {:ok, status}))
    if loader = Map.get(state, :loader), do: ChunkLoader.cancel(loader)
    distant = DistantTerrain.cancel(state.distant)

    {:noreply,
     state
     |> Map.merge(%{
       port: nil,
       sent: MapSet.new(),
       distant: distant,
       player: nil,
       exit_status: status,
       exit_waiters: []
     })
     |> Map.put(:loader, ChunkLoader.new())}
  end

  def handle_info(:poll_client, %{port: nil} = state), do: {:noreply, state}

  def handle_info(:poll_client, state) do
    case Native.process_status(state.process_watch) do
      {:ok, nil} ->
        Process.send_after(self(), :poll_client, 100)
        {:noreply, state}

      {:ok, status} ->
        handle_info({state.port, {:exit_status, status}}, state)

      {:error, reason} ->
        {:stop, {:client_monitor_failed, reason}, state}
    end
  end

  def handle_info({port, {:exit_status, _}}, state) when is_port(port), do: {:noreply, state}

  def handle_info({:EXIT, port, _reason}, state) when is_port(port) do
    # Keep await_exit waiters alive until the native exit_status arrives.
    {:noreply, state}
  end

  @impl true
  def handle_call(:snapshot, _from, state) do
    {:reply, %{connected: state.port != nil, player: state.player}, state}
  end

  def handle_call(:await_exit, _from, %{exit_status: status} = state) when is_integer(status) do
    {:reply, {:ok, status}, state}
  end

  def handle_call(:await_exit, _from, %{port: nil} = state) do
    {:reply, {:error, :client_unavailable}, state}
  end

  def handle_call(:await_exit, from, state) do
    {:noreply, %{state | exit_waiters: [from | state.exit_waiters]}}
  end

  if Mix.env() != :prod do
    def handle_call({:play, _}, _from, %{port: nil} = state),
      do: {:reply, {:error, :client_unavailable}, state}

    def handle_call({:play, packet}, _from, state) do
      send_packet(state.port, packet)
      {:reply, :ok, state}
    end

    def handle_call({:teleport, _, _, _, _, _}, _from, %{port: nil} = state) do
      {:reply, {:error, :client_unavailable}, state}
    end

    def handle_call({:teleport, x, y, z, yaw, pitch}, _from, state) do
      case Characters.teleport(x, y, z, yaw, pitch) do
        :ok ->
          send_packet(state.port, %{type: "character_states", characters: Characters.latest()})
          {:reply, :ok, state}

        error ->
          {:reply, error, state}
      end
    end
  end

  defmacrop observe_publish(key, revision, accepted) do
    if Mix.env() != :prod do
      quote do
        Trace.record(%{
          kind: :publish,
          chunk: Tuple.to_list(unquote(key)),
          revision: unquote(revision),
          accepted: unquote(accepted)
        })
      end
    end
  end

  @impl true
  def handle_cast({:publish_chunk, key, revision, data}, state) do
    {loader, accepted} = ChunkLoader.publish(state.loader, key, revision)

    observe_publish(key, revision, accepted)

    if accepted do
      send_chunk(state.port, key, revision, data)
    end

    sent = if accepted, do: MapSet.put(state.sent, key), else: state.sent
    distant = DistantTerrain.changed(state.distant, key)
    {:noreply, %{state | loader: loader, sent: sent, distant: distant}}
  end

  def handle_cast(:characters_restarted, state) do
    # The new owner counts from the start.
    state = %{state | entities: {0, elem(state.entities, 1)}, inventory: 0}
    if state.port != nil, do: Characters.connect()
    {:noreply, state}
  end

  if Mix.env() != :prod do
    def handle_cast({:benchmark_yaw, yaw}, state) do
      send_packet(state.port, %{type: "benchmark_yaw", yaw: yaw})
      {:noreply, state}
    end

    def handle_cast({:profile_ping, from}, state) do
      send(from, {:ping, System.monotonic_time(:microsecond)})
      {:noreply, state}
    end
  end

  def handle_cast(:characters_ready, state) do
    batch = Characters.latest()
    Characters.acknowledge()
    {entities, state} = entities(state)
    {inventory, state} = inventory(state)
    packet = %{type: "character_states", characters: for_client(batch)}
    send_packet(state.port, packet |> Map.merge(entities) |> Map.merge(inventory))
    player = Enum.find(batch, &(&1.id == "player"))
    center = center(player)
    next = if state.center != center, do: stream(state, center), else: state
    {:noreply, %{next | player: player}}
  end

  # Those that changed since the last packet, and those that are gone.
  defp entities(%{entities: {seen, known}} = state) do
    case Characters.entities(seen) do
      nil ->
        {%{}, state}

      {changed, ids, now} ->
        fields = %{entities: changed, gone: known -- ids}
        {fields, %{state | entities: {now, ids}}}
    end
  end

  defp inventory(%{inventory: seen} = state) do
    case Characters.inventory(seen) do
      nil -> {%{}, state}
      {slots, now} -> {%{inventory: slots}, %{state | inventory: now}}
    end
  end

  defp handle_packet(%{"type" => "input"} = packet, state) do
    observe_frame(packet)
    Characters.input(packet)
    state
  end

  defp handle_packet(%{"type" => "capabilities", "chunk_protocol" => 2} = packet, state) do
    forget_protocol = if packet["forget_protocol"] == 1, do: 1, else: 0
    distant = if packet["distant_protocol"] == 1, do: 1, else: 0

    load_distant(%{
      state
      | chunk_protocol: 2,
        forget_protocol: forget_protocol,
        distant_protocol: distant
    })
  end

  defp handle_packet(%{"type" => "view", "near" => near, "rings" => rings} = packet, state)
       when near in 1..16 and rings in 0..5 and
              (not is_map_key(packet, "detail") or
                 (is_integer(:erlang.map_get("detail", packet)) and
                    :erlang.map_get("detail", packet) >= near and
                    :erlang.map_get("detail", packet) <= 44)) do
    detail = Map.get(packet, "detail", near)
    rings = if state.shape == :ball, do: DistantTerrain.fit(detail, rings), else: 0
    distant = DistantTerrain.resize(state.distant, near, rings, detail)
    state = %{state | view_radius: near, distant: distant}
    send_packet(state.port, %{type: "view", distant: distant_view(state)})
    if state.center, do: stream(state, state.center), else: state
  end

  # Places what lies in the slot, or breaks the block for nil.
  defp handle_packet(%{"type" => "edit", "x" => x, "y" => y, "z" => z, "slot" => slot}, state)
       when is_integer(x) and is_integer(y) and is_integer(z) and
              (is_nil(slot) or is_integer(slot)) do
    Characters.edit({x, y, z}, slot)
    state
  end

  defp handle_packet(%{"type" => "take", "item" => item, "slot" => slot} = packet, state)
       when is_nil(item) or is_integer(item) do
    case packet["amount"] do
      nil -> Characters.take(item, slot)
      amount when is_integer(amount) -> Characters.take_amount(item, slot, amount)
      _ -> :ignore
    end

    state
  end

  defp handle_packet(%{"type" => "move", "from" => from, "to" => to} = packet, state) do
    Characters.move_amount(from, to, packet["amount"])
    state
  end

  defp handle_packet(
         %{
           "type" => "use_hand",
           "epoch" => epoch,
           "slot" => slot,
           "yaw" => yaw,
           "pitch" => pitch
         },
         state
       )
       when is_integer(epoch) and epoch >= 0 and is_integer(slot) and is_number(yaw) and
              abs(yaw) <= 1000 and is_number(pitch) and abs(pitch) <= 1.55 do
    Characters.use_hand(epoch, slot, {yaw, pitch})
    state
  end

  defp handle_packet(%{"type" => "set_play_mode", "mode" => mode}, state)
       when mode in ["creative", "survival"] do
    Characters.play_mode(if(mode == "creative", do: :creative, else: :survival))
    state
  end

  defp handle_packet(%{"type" => "pass_time", "hours" => hours}, state) do
    if Sky.pass(hours) == :ok, do: send_sky(state)
    state
  end

  defp handle_packet(%{"type" => "set_weather", "weather" => name}, state) do
    if Sky.set_weather(name) == :ok, do: send_sky(state)
    state
  end

  if Mix.env() != :prod do
    defp handle_packet(%{"type" => "play"} = packet, state) do
      Play.report(packet)
      state
    end
  end

  defp handle_packet(_, state), do: state

  defp send_sky(%{player: player} = state) do
    place = if player, do: {player.x, player.y, player.z}, else: {0, 0, 0}
    send_packet(state.port, place |> Sky.at() |> Map.put(:type, "sky"))
  end

  defp initial_state(port) do
    watch =
      if port != nil do
        {:os_pid, pid} = Port.info(port, :os_pid)
        prefer_game(pid)

        case Native.watch_process(pid) do
          {:ok, watch} ->
            Process.send_after(self(), :poll_client, 100)
            watch

          {:error, _} ->
            nil
        end
      end

    generation = World.generation()
    view_radius = ChunkStream.view_radius()
    # Only native generators can sample a world far from the loaded chunks. Without distant
    # terrain, everything above and below the player has to be loaded.
    shape = if generation.resource, do: :ball, else: :columns
    rings = if shape == :ball, do: DistantTerrain.ring_count(view_radius), else: 0

    %{
      port: port,
      sent: MapSet.new(),
      center: nil,
      loader: ChunkLoader.new(),
      stream_ref: nil,
      bounds: generation.bounds,
      shape: shape,
      view_radius: view_radius,
      distant: DistantTerrain.new(view_radius, rings),
      player: nil,
      # The revision of the entities that the client has, and their IDs.
      entities: {0, []},
      # The revision of the inventory that the client has.
      inventory: 0,
      exit_status: nil,
      exit_waiters: [],
      process_watch: watch,
      chunk_protocol: 0,
      forget_protocol: 0,
      distant_protocol: 0
    }
  end

  # The engine and its client. The game also runs without this, only less evenly on a busy computer.
  defp prefer_game(client) do
    engine = System.pid() |> String.to_integer()

    for pid <- [engine, client], {:error, reason} <- [Native.prefer_process(pid)] do
      Logger.debug("Process #{pid} keeps its priority: #{reason}")
    end
  end

  defp center(player),
    do:
      {Integer.floor_div(floor(player.x), @chunk_side),
       Integer.floor_div(floor(player.y), @chunk_side),
       Integer.floor_div(floor(player.z), @chunk_side)}

  defp stream(%{port: nil} = state, _), do: state

  defp stream(state, center) do
    keys = ChunkStream.keys(center, state.bounds, state.view_radius, state.shape)

    # Only sent chunks can enter the margin. Keep their revisions and forward edits.
    {margin, forgotten} =
      state.sent
      |> MapSet.difference(MapSet.new(keys))
      |> Enum.split_with(&ChunkStream.keep?(state.shape, &1, center, state.view_radius))

    forgotten
    |> ChunkStream.forget_packets(state.forget_protocol)
    |> Enum.each(&send_packet(state.port, &1))

    ref = make_ref()
    send(self(), {:stream_batch, ref})

    load_distant(%{
      state
      | center: center,
        sent: MapSet.difference(state.sent, MapSet.new(forgotten)),
        loader: ChunkLoader.reset(state.loader, keys ++ margin),
        stream_ref: ref
    })
  end

  defp distant_view(state) do
    {low, high} = state.bounds
    layers = [Integer.floor_div(low, @chunk_side), Integer.floor_div(high, @chunk_side)]
    view = %{near: state.view_radius, shape: state.shape, layers: layers}

    case state.distant.rings do
      [{1, 0, detail} | coarse] -> Map.merge(view, %{detail: detail, rings: length(coarse)})
      coarse -> Map.put(view, :rings, length(coarse))
    end
  end

  # Loaded chunks come first. One task at a time keeps the horizon growing meanwhile.
  defp load_distant(%{distant_protocol: 1, port: port, center: {x, _, z}} = state)
       when not is_nil(port) do
    {distant, forgotten} = DistantTerrain.move(state.distant, {x, z})

    forgotten
    |> Enum.chunk_every(64)
    |> Enum.each(fn keys ->
      send_packet(port, %{type: "forget_distant", keys: Enum.map(keys, &Tuple.to_list/1)})
    end)

    limit = if state.loader.pending == [], do: 2, else: 1
    %{state | distant: DistantTerrain.dispatch(%{distant | limit: limit})}
  end

  defp load_distant(state), do: state

  defp send_chunk(port, key, revision, data) do
    send_packet(port, %{
      type: "chunk",
      key: Tuple.to_list(key),
      revision: revision,
      data: data |> ChunkData.full() |> Base.encode64()
    })
  end

  defp send_chunks(_state, []), do: :ok

  defp send_chunks(%{chunk_protocol: 2} = state, chunks),
    do: send_payload(state.port, ChunkWire.encode(chunks))

  defp send_chunks(state, chunks) do
    chunks =
      Enum.map(chunks, fn {key, chunk} ->
        %{
          key: Tuple.to_list(key),
          revision: chunk.revision,
          data: chunk.data |> ChunkData.full() |> Base.encode64()
        }
      end)

    send_packet(state.port, %{type: "chunks", chunks: chunks})
  end

  @impl true
  def terminate(_reason, state) do
    if loader = Map.get(state, :loader), do: ChunkLoader.cancel(loader)
    if distant = Map.get(state, :distant), do: DistantTerrain.cancel(distant)
    :ok
  end

  defp send_packet(nil, _packet), do: :ok

  defp send_packet(port, packet) do
    send_payload(port, Jason.encode!(packet))
  end

  defp send_payload(nil, _), do: :ok

  defp send_payload(port, bytes) do
    Port.command(port, bytes)
  rescue
    ArgumentError -> {:error, :client_closed}
  end
end
