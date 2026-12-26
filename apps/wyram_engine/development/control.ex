defmodule Wyram.Engine.Control do
  @moduledoc "Opt-in loopback JSON command socket for local automation."
  use GenServer
  alias Wyram.Character.Hit

  alias Wyram.Engine.{
    Characters,
    ChunkData,
    ClientPort,
    Evidence,
    Play,
    PluginManager,
    Profile,
    Sky,
    Trace,
    World
  }

  @max_radius 3
  @build Mix.env()
  @coordinate_limit 2_147_483_647

  def attach(children, directory) do
    case System.get_env("WYRAM_CONTROL_PORT") do
      nil ->
        children

      port ->
        children ++ [Play, {__MODULE__, directory: directory, port: String.to_integer(port)}]
    end
  end

  def start_link(options), do: GenServer.start_link(__MODULE__, options)

  @impl true
  def init(options) do
    Trace.open(Keyword.get(options, :capacity, 512))
    directory = Keyword.fetch!(options, :directory)
    port = Keyword.fetch!(options, :port)

    {:ok, listener} =
      :gen_tcp.listen(port, [
        :binary,
        packet: :line,
        packet_size: 16_384,
        send_timeout: 5_000,
        send_timeout_close: true,
        active: false,
        ip: {127, 0, 0, 1}
      ])

    {:ok, {_address, bound_port}} = :inet.sockname(listener)
    token = :crypto.strong_rand_bytes(24) |> Base.encode16(case: :lower)
    endpoint = Path.join(directory, "control.json")
    File.write!(endpoint, Jason.encode!(%{host: "127.0.0.1", port: bound_port, token: token}))
    {:ok, %{listener: listener, endpoint: endpoint, token: token}, {:continue, :accept}}
  end

  @impl true
  def handle_continue(:accept, state) do
    {:ok, _pid} = Task.start_link(fn -> accept_loop(state.listener, state.token) end)
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    :gen_tcp.close(state.listener)
    File.rm(state.endpoint)
    :ok
  end

  defp accept_loop(listener, token) do
    case :gen_tcp.accept(listener) do
      {:ok, socket} ->
        response =
          case :gen_tcp.recv(socket, 0, 5_000) do
            {:ok, line} -> handle_request(line, token)
            _ -> error("invalid_request")
          end

        reply = response |> Jason.encode!() |> String.replace(token, "[redacted]")
        :gen_tcp.send(socket, reply <> "\n")
        :gen_tcp.close(socket)
        accept_loop(listener, token)

      {:error, :closed} ->
        :ok

      {:error, reason} ->
        raise "control socket failed: #{inspect(reason)}"
    end
  end

  defp handle_request(line, token) do
    case Jason.decode(line) do
      {:ok, %{"token" => ^token} = request} -> execute(Map.delete(request, "token"))
      {:ok, _} -> error("unauthorized")
      _ -> error("invalid_request")
    end
  end

  # Actor names describe trusted local callers, not credentials. Keep only
  # selected fields so neither tokens nor arbitrary input enter the history.
  defp execute(%{"op" => op} = request)
       when op in ~w(teleport set_sky set_block player_edit hit) do
    actor = Map.get(request, "actor", "local")

    {label, result} =
      if is_binary(actor) and byte_size(actor) in 1..64,
        do: {actor, dispatch(request)},
        else: {"invalid", error("invalid_actor")}

    Map.put(result, :event, Trace.intervention(label, op, request, result))
  end

  # Play input is no intervention. The client applies it like a key or a mouse, and Play records it.
  defp execute(%{"op" => "play", "command" => command} = request)
       when command in ~w(take start leave) do
    actor = Map.get(request, "actor", "local")

    if is_binary(actor) and byte_size(actor) in 1..64,
      do: Play.request(actor, Map.take(request, ~w(command turn steps))),
      else: error("invalid_actor")
  end

  defp execute(request), do: dispatch(request)

  defp dispatch(%{"op" => "trace"} = request),
    do: Trace.read(Map.get(request, "after", 0), request["kind"], request["cause"])

  defp dispatch(%{"op" => "capture", "focus" => focus}), do: Trace.capture(focus)

  defp dispatch(%{"op" => "sweep"} = request), do: Wyram.Engine.CollisionProbe.run(request)
  defp dispatch(%{"op" => "profile"} = request), do: Profile.run(request)
  defp dispatch(%{"op" => "stacks"} = request), do: Wyram.Engine.Stacks.run(request)
  defp dispatch(%{"op" => "edit", "event" => id}), do: Evidence.edit(id)
  defp dispatch(%{"op" => "frame"} = request), do: Evidence.frame(request)
  defp dispatch(%{"op" => "packets"} = request), do: Evidence.packets(request)

  defp dispatch(%{"op" => "play_status", "script" => id}), do: Play.status(id)

  defp dispatch(%{"op" => "session"}) do
    connected = ClientPort.snapshot().connected

    operations =
      ~w(session status inspect set_block player_edit hit set_sky trace capture profile edit frame packets sweep stacks)

    %{
      ok: true,
      build: @build,
      mode: if(connected, do: :interactive, else: :headless),
      profile: System.get_env("WYRAM_DEV_PROFILE", "unknown"),
      plugins: PluginManager.plugin_versions(),
      operations:
        if(connected, do: ["teleport", "play", "play_status" | operations], else: operations)
    }
  end

  defp dispatch(%{"op" => "status"}) do
    client = ClientPort.snapshot()

    %{
      ok: true,
      client_connected: client.connected,
      player: client.player,
      sky: Sky.at(place(client.player)),
      plugins: PluginManager.plugin_versions(),
      blocks: PluginManager.blocks(),
      regions: Registry.count(Wyram.Engine.RegionRegistry),
      beam_processes: :erlang.system_info(:process_count),
      beam_memory_bytes: :erlang.memory(:total)
    }
  end

  defp dispatch(%{"op" => "inspect"} = request) do
    radius = Map.get(request, "radius", 1)
    player = ClientPort.snapshot().player
    at = Map.get(request, "at") || player_position(player)

    if valid_radius?(radius) and valid_position?(at, radius) do
      inspect_blocks(at, radius) |> Map.put(:ok, true)
    else
      error(if(is_nil(at), do: "no_player", else: "invalid_request"))
    end
  end

  defp dispatch(%{"op" => op, "x" => x, "y" => y, "z" => z, "block" => block})
       when op in ~w(set_block player_edit) do
    id = if is_binary(block), do: PluginManager.blocks()[block], else: block

    if valid_position?([x, y, z]) and is_integer(id) and id in 0..65_535 do
      result =
        if op == "player_edit",
          do: GenServer.call(Characters, {:player_edit, {x, y, z}, id}),
          else: World.set_block(x, y, z, id)

      case result do
        {:ok, revision} -> %{ok: true, revision: revision}
        {:error, reason} -> error(Atom.to_string(reason))
      end
    else
      error("invalid_request")
    end
  end

  defp dispatch(%{"op" => "hit", "creature" => id} = request) do
    case read_hit(request) do
      {:ok, hit} ->
        case Characters.hit(id, hit) do
          :ok -> %{ok: true}
          {:error, reason} -> error(Atom.to_string(reason))
        end

      :error ->
        error("invalid_request")
    end
  end

  defp dispatch(%{"op" => "teleport", "x" => x, "y" => y, "z" => z} = request) do
    yaw = Map.get(request, "yaw", 0.0)
    pitch = Map.get(request, "pitch", 0.0)

    if valid_vector?([x, y, z]) and valid_vector?([yaw, pitch]) and
         abs(yaw) <= 1_000 and abs(pitch) <= 1.55 do
      case ClientPort.teleport(x, y, z, yaw, pitch) do
        :ok -> %{ok: true, accepted: true}
        {:error, reason} -> error(Atom.to_string(reason))
      end
    else
      error("invalid_request")
    end
  end

  defp dispatch(%{"op" => "set_sky", "hour" => hour}), do: hour |> Sky.set_hour() |> done()

  defp dispatch(%{"op" => "set_sky", "weather" => name}),
    do: name |> Sky.set_weather() |> done()

  defp dispatch(_), do: error("invalid_request")

  defp done(:ok), do: %{ok: true}
  defp done({:error, reason}), do: error(Atom.to_string(reason))

  defp place(nil), do: {0, 0, 0}
  defp place(%{x: x, y: y, z: z}), do: {x, y, z}

  defp inspect_blocks([cx, cy, cz], radius) do
    positions =
      for x <- (cx - radius)..(cx + radius),
          y <- (cy - radius)..(cy + radius),
          z <- (cz - radius)..(cz + radius),
          do: {x, y, z}

    chunks =
      positions
      |> Enum.map(fn {x, y, z} -> chunk_key(x, y, z) end)
      |> Enum.uniq()
      |> Map.new(fn {x, y, z} = key -> {key, ChunkData.full(World.get_chunk(x, y, z).data)} end)

    names = Map.new(PluginManager.blocks(), fn {name, id} -> {id, name} end)

    blocks =
      Enum.flat_map(positions, fn {x, y, z} ->
        data = Map.fetch!(chunks, chunk_key(x, y, z))
        index = (Integer.mod(y, 16) * 16 + Integer.mod(z, 16)) * 16 + Integer.mod(x, 16)
        id = data |> binary_part(index * 2, 2) |> :binary.decode_unsigned(:little)

        if id == 0 do
          []
        else
          [%{x: x, y: y, z: z, id: id, name: Map.get(names, id, "unknown")}]
        end
      end)

    %{
      center: [cx, cy, cz],
      radius: radius,
      blocks: blocks,
      air_count: length(positions) - length(blocks)
    }
  end

  defp chunk_key(x, y, z),
    do: {Integer.floor_div(x, 16), Integer.floor_div(y, 16), Integer.floor_div(z, 16)}

  defp read_hit(request) do
    part = Enum.find([:head, :body, :legs], &(Atom.to_string(&1) == request["part"]))
    kind = Enum.find(Hit.kinds(), &(Atom.to_string(&1) == request["kind"]))
    push = Map.get(request, "push", [0, 0, 0])
    push = if is_list(push), do: List.to_tuple(push)
    {harm, speed} = {Map.get(request, "harm", 0.0), Map.get(request, "speed", 1.0)}
    hit = %Hit{part: part, kind: kind, harm: harm, speed: speed, push: push}
    if Hit.valid?(hit), do: {:ok, hit}, else: :error
  end

  defp player_position(nil), do: nil
  defp player_position(%{x: x, y: y, z: z}), do: [floor(x), floor(y), floor(z)]

  defp valid_radius?(radius), do: is_integer(radius) and radius in 0..@max_radius

  defp valid_position?(position, margin \\ 0),
    do:
      is_list(position) and length(position) == 3 and
        Enum.all?(position, &(is_integer(&1) and abs(&1) <= @coordinate_limit - margin))

  defp valid_vector?(vector), do: Enum.all?(vector, &(is_number(&1) and abs(&1) <= 1_000_000))
  defp error(reason), do: %{ok: false, error: reason}
end
