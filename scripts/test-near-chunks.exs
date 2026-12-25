# Moves the player through the real world and checks which chunks and tiles a client has.
alias Wyram.Engine.{ChunkLoader, ChunkStream, ClientPort, DistantTerrain, World}

original = :sys.get_state(ClientPort)
:ball = original.shape
bounds = World.generation().bounds

# Nothing reads this port, but the engine keeps account of everything it sends.
:sys.replace_state(ClientPort, fn state ->
  %{state | port: make_ref(), chunk_protocol: 2, forget_protocol: 1, distant_protocol: 1}
end)

settle = fn settle, center, turns ->
  state = :sys.get_state(ClientPort)

  cond do
    state.center == center and state.loader.pending == [] and state.loader.tasks == %{} and
      state.distant.pending == [] and state.distant.tasks == %{} ->
      state

    turns == 0 ->
      raise "the chunks around #{inspect(center)} never arrived; the player is in #{inspect(state.center)}"

    true ->
      Process.sleep(20)
      settle.(settle, center, turns - 1)
  end
end

visit = fn {cx, cy, cz} = center ->
  # No simulation runs without a connected client, so the player stays there.
  {x, y, z} = {cx * 16 + 8, cy * 16 + 6, cz * 16 + 8}
  # Deep in the rock, a small room is dug first.
  for up <- -2..2,
      World.get_block(x, y + up, z) != 0,
      do: {:ok, _} = World.set_block(x, y + up, z, 0)

  :ok = ClientPort.teleport(x + 0.5, y / 1, z + 0.5, 0.0, 0.0)
  GenServer.cast(ClientPort, :characters_ready)
  settle.(settle, center, 1_500)
end

near = fn {x, y, z}, {cx, cy, cz} -> (x - cx) ** 2 + (y - cy) ** 2 + (z - cz) ** 2 end

try do
  # In the air, one step up, one down, at the top, at the bottom, and sideways.
  centers = [{40, 7, 40}, {40, 8, 40}, {40, 7, 40}, {40, 63, 40}, {40, -64, 40}, {43, 7, 40}]

  Enum.reduce(centers, MapSet.new(), fn center, previous ->
    state = visit.(center)
    radius = state.view_radius
    ball = MapSet.new(ChunkStream.keys(center, bounds, radius, :ball))
    kept = MapSet.filter(previous, &(near.(&1, center) <= (radius + 2) ** 2))
    true = state.sent == MapSet.union(ball, kept)
    if elem(center, 1) in 7..8, do: 5_575 = MapSet.size(ball)

    # Whatever lies above and below the ball has a tile.
    for {x, _, z} <- state.sent do
      tile = {2, Integer.floor_div(x, 4), Integer.floor_div(z, 4)}
      true = MapSet.member?(state.distant.sent, tile)
    end

    state.sent
  end)

  # The player changes both distances while playing.
  view = fn near, rings ->
    port = :sys.get_state(ClientPort).port
    packet = Jason.encode!(%{type: "view", near: near, rings: rings})
    send(ClientPort, {port, {:data, packet}})
    settle.(settle, {43, 7, 40}, 1_500)
  end

  state = view.(4, 0)
  # The old ball filled the entire new margin. Nothing outside radius six stays.
  true = state.sent == MapSet.new(ChunkStream.keys(state.center, bounds, 6, :ball))
  true = length(state.distant.rings) == DistantTerrain.least_rings(4)
  state = view.(11, 3)
  5_575 = MapSet.size(state.sent)
  3 = length(state.distant.rings)
after
  :sys.replace_state(ClientPort, fn state ->
    ChunkLoader.cancel(state.loader)
    DistantTerrain.cancel(state.distant)
    original
  end)
end
