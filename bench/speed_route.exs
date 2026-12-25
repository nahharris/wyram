# Does world loading keep up with a character at the speed caps? Flies straight ahead for
# WYRAM_ROUTE_SECONDS at WYRAM_ROUTE_SPEED, and then falls from the top of the world.
# Invoke like bench/flight_route.exs, with a fresh WYRAM_DATA_DIR and a new WYRAM_CLIENT_METRICS
# path. The summary goes to WYRAM_ROUTE_OUTPUT. See docs/benchmarking.md.
alias Wyram.Ability.Fly
alias Wyram.Engine.{Characters, ClientPort, World}

capture = System.fetch_env!("WYRAM_CLIENT_METRICS")
output = System.fetch_env!("WYRAM_ROUTE_OUTPUT")
false = File.exists?(output)
speed = System.get_env("WYRAM_ROUTE_SPEED", "30") |> String.to_integer()
seconds = System.get_env("WYRAM_ROUTE_SECONDS", "15") |> String.to_integer()
true = speed in 1..100 and seconds in 1..120

now = fn -> System.monotonic_time(:millisecond) end

wait = fn wait, what, ready?, left ->
  cond do
    ready?.() -> :ok
    left <= 0 -> raise "gave up waiting for #{what}"
    true -> Process.sleep(100) && wait.(wait, what, ready?, left - 1)
  end
end

frames = fn ->
  case File.read(capture) do
    {:ok, bytes} -> length(:binary.matches(bytes, "\n"))
    {:error, :enoent} -> 0
  end
end

wait.(wait, "the client", fn -> match?(%{player: %{}}, ClientPort.snapshot()) end, 300)
%{x: x, y: y, z: z} = ClientPort.snapshot().player
{low, high} = World.generation().bounds
:ok = ClientPort.teleport(x, min(y + 80, high - 8.0), z, 0.0, -0.35)
epoch = Characters.snapshot().epoch

input = fn forward ->
  Characters.input(%{
    "sequence" => System.unique_integer([:positive, :monotonic]) + 1_000_000,
    "epoch" => Characters.snapshot().epoch,
    "forward" => forward,
    "right" => 0.0,
    "yaw" => 0.0,
    "pitch" => -0.35,
    "running" => true,
    "jump" => false,
    "flight_request" => 1
  })
end

# No creature flies this fast, so the benchmark changes the settings of this one.
change_flight = fn change ->
  :sys.replace_state(Characters, fn state ->
    update_in(state.bodies["player"], fn body ->
      abilities =
        Enum.map(body.abilities, &if(&1.ability == Fly, do: change.(&1), else: &1))

      %{body | abilities: abilities, action: nil}
    end)
  end)
end

loading = fn ->
  %{loader: loader, view_radius: radius} = :sys.get_state(ClientPort)
  {loader, radius}
end

drained? = fn ->
  input.(0.0)
  {loader, _} = loading.()
  loader.pending == [] and loader.tasks == %{} and map_size(loader.revisions) > 0
end

# How far straight ahead every chunk around the height of the player has been sent, in blocks.
ahead = fn player ->
  {loader, radius} = loading.()
  [cx, cy, cz] = for at <- [player.x, player.y, player.z], do: floor(at / 16)
  # Nothing is ever loaded above and below the world.
  layers = max(cy - 5, floor(low / 16))..min(cy + 1, floor(high / 16))

  missing =
    Enum.find(1..radius, radius + 1, fn step ->
      Enum.any?(for(dx <- -1..1, y <- layers, do: {cx + dx, y, cz - step}), fn key ->
        not is_map_key(loader.revisions, key)
      end)
    end)

  # From the player to the near side of the first chunk that is missing.
  %{blocks: player.z - (cz - missing + 1) * 16, waiting: length(loader.pending)}
end

# Samples until the time is over or the player stands, and returns what was seen.
watch = fn watch, until, forward, seen ->
  input.(forward)
  player = Characters.snapshot()

  sample =
    Map.merge(ahead.(player), Map.take(player, [:z, :y, :velocity, :unavailable, :sequence]))

  seen = [Map.put(sample, :ms, now.()) | seen]

  if now.() >= until or (forward == 0.0 and player.grounded),
    do: Enum.reverse(seen),
    else: Process.sleep(100) && watch.(watch, until, forward, seen)
end

summary = fn seen, axis ->
  first = hd(seen)
  last = List.last(seen)
  time = (last.ms - first.ms) / 1000

  %{
    seconds: time,
    blocks: abs(Map.fetch!(last, axis) - Map.fetch!(first, axis)),
    # 50 steps a second is full speed. Fewer means that a step waited for terrain.
    steps_per_second: (last.sequence - first.sequence) / time,
    unavailable: Enum.count(seen, & &1.unavailable),
    fastest:
      seen |> Enum.map(fn s -> s.velocity |> Enum.map(&abs/1) |> Enum.max() end) |> Enum.max(),
    nearest_missing_blocks: seen |> Enum.map(& &1.blocks) |> Enum.min(),
    most_waiting: seen |> Enum.map(& &1.waiting) |> Enum.max(),
    samples: length(seen)
  }
end

input.(0.0)
change_flight.(&put_in(&1.settings.speed, speed / 1))
started = now.()
wait.(wait, "the first view", drained?, 900)
first_view = (now.() - started) / 1000
# The client still draws what it got last.
Enum.each(1..40, fn _ -> input.(0.0) && Process.sleep(100) end)

before = frames.()
flight = watch.(watch, now.() + seconds * 1000, 1.0, [])
flown = frames.()
wait.(wait, "the rest of the view", drained?, 300)

%{x: x, z: z} = Characters.snapshot()
:ok = ClientPort.teleport(x, high - 8.0, z, 0.0, -0.35)
true = Characters.snapshot().epoch > epoch
change_flight.(fn fly -> %{fly | state: %{fly.state | request: 1, flying: false}} end)
fall = watch.(watch, now.() + 20_000, 0.0, [])

result = %{
  schema: 1,
  speed: speed,
  first_view_seconds: first_view,
  # Lines of the frame capture that belong to the flight. The writer buffers, so they lag a little.
  flight_frames: [before, flown],
  flight: summary.(flight, :z),
  fall: summary.(fall, :y)
}

File.mkdir_p!(Path.dirname(output))
File.write!(output, Jason.encode!(result, pretty: true))
IO.puts(Jason.encode!(result, pretty: true))
:ok = Application.stop(:wyram_engine)
Process.sleep(500)
