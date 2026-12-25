# Standing, flying, looking around and giving commands at the ends of the real world.
alias Wyram.Character.{Input, State, Step}
alias Wyram.Engine.{Collision, Control, Native, PluginManager, World}

{low, high} = World.generation().bounds
stone = PluginManager.blocks()["wyram:stone"]
directory = Path.join(System.fetch_env!("WYRAM_DATA_DIR"), "heights")
File.mkdir_p!(directory)
{:ok, control} = Control.start_link(directory: directory, port: 0)
endpoint = directory |> Path.join("control.json") |> File.read!() |> Jason.decode!()

ask = fn command ->
  options = [:binary, packet: :line, active: false]
  {:ok, socket} = :gen_tcp.connect(~c"127.0.0.1", endpoint["port"], options)
  :ok = :gen_tcp.send(socket, Jason.encode!(Map.put(command, :token, endpoint["token"])) <> "\n")
  {:ok, line} = :gen_tcp.recv(socket, 0, 10_000)
  :gen_tcp.close(socket)
  Jason.decode!(line)
end

{x, z} = {4100, 4100}
set = fn y, block -> ask.(%{op: "set_block", x: x, y: y, z: z, block: block}) end

for y <- [low, high] do
  %{"ok" => true} = set.(y, "wyram:wood")
  %{"ok" => true, "blocks" => blocks} = ask.(%{op: "inspect", at: [x, y, z], radius: 1})
  true = Enum.any?(blocks, &(&1["y"] == y and &1["name"] == "wyram:wood"))
  # Nothing is there beyond the end.
  true = Enum.all?(blocks, &(&1["y"] in low..high))
  %{"ok" => true} = set.(y, 0)
end

for y <- [low - 1, high + 1], do: %{"error" => "out_of_world"} = set.(y, "wyram:wood")
GenServer.stop(control)

# A player stands on the highest block and on the lowest one, and may fly over the top.
[%{id: "player"} = player | _] = PluginManager.character_definitions()

step = fn body, input ->
  {:ok, %{"player" => next}} = Step.advance([{"player", body, input}], &Collision.sweep/1)
  false = next.unavailable
  next
end

for x <- 4099..4101, z <- 4099..4101 do
  for y <- [low, high], do: {:ok, _} = World.set_block(x, y, z, stone)
  for y <- (low + 1)..(low + 3), do: {:ok, _} = World.set_block(x, y, z, 0)
end

for floor <- [low, high] do
  true = World.get_block(x, floor, z) == stone
  body = State.new(%{player | position: {x + 0.5, floor + 2.0, z + 0.5}})
  landed = Enum.reduce(1..60, body, fn _, body -> step.(body, Input.idle()) end)
  true = landed.grounded
  true = abs(elem(landed.position, 1) - (floor + 1)) < 0.001
end

body = State.new(%{player | position: {x + 8.5, high - 1.0, z + 0.5}})
rise = %{Input.idle() | flight_request: 1, jump: true}
flying = Enum.reduce(1..60, body, fn _, body -> step.(body, rise) end)
true = flying.mode == :fly
true = elem(flying.position, 1) > high + 3

# Everybody starts on dry land, wherever the seed puts them.
for seed <- 1..12 do
  {:ok, other} =
    Wyram.Engine.WorldGenerator.open(PluginManager.world().metadata.generator, seed)

  {x, y, z} = Native.generator_spawn(other.resource)
  true = y in 5..200
  {:ok, [^y]} = Native.surface_heights(other.resource, [{x, z}])
end

IO.puts("Commands, building, standing, flying and spawning at the ends of the world passed")
