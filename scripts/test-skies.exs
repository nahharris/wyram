# The water of the islands never floods the land below, also after a region was saved and
# opened again. It is no liquid, so the flow has nothing to move.
alias Wyram.Engine.{Native, PluginManager, RegionSave, World, WorldGenerator}

blocks = PluginManager.blocks()
[brook, mist, water, stone] = Enum.map(~w(brook mist water stone), &blocks["wyram:" <> &1])
liquids = PluginManager.liquids()
false = Enum.any?([brook, mist], &Map.has_key?(liquids, &1))
true = Enum.all?([brook, mist], &(&1 in PluginManager.noncolliding()))
context = World.generation()

# Every island lies in one of the layers that the game chose, clear of the clouds.
layers = PluginManager.worldgen().islands.layers
[{500, 585}, {615, 735}, {765, 935}, {965, 1000}] = layers
places = for x <- -32..31, z <- -32..31, do: {x * 32, z * 32}
{:ok, columns} = Native.sample_world(context.resource, places)
isles = for {{x, z}, %{island: {low, top}}} <- Enum.zip(places, columns), do: {x, z, low, top}
layer = fn {_, _, low, top} -> Enum.find_index(layers, fn {a, b} -> a <= low and top <= b end) end
true = isles |> Enum.map(layer) |> Enum.uniq() |> Enum.sort() == [0, 1, 2, 3]

# The foot of a fall: the lowest mist near an island.
held = fn chunks, id ->
  for {{cx, cy, cz}, data} <- chunks,
      {:ok, found} = Native.liquid_positions(data, [id]),
      {x, y, z} <- found,
      do: {cx * 16 + x, cy * 16 + y, cz * 16 + z}
end

{fx, fy, fz} =
  Enum.find_value(isles, fn {x, z, _, top} ->
    keys =
      for cx <- -1..1,
          cy <- -5..0,
          cz <- -1..1,
          do: {div(x, 16) + cx, div(top, 16) + cy, div(z, 16) + cz}

    chunks = WorldGenerator.chunks(context, keys)

    if held.(chunks, brook) != [],
      do: Enum.min_by(held.(chunks, mist), &elem(&1, 1), fn -> nil end)
  end)

# The meadows are alive: from most places on an island a tree or a bush is close.
leaves = blocks["wyram:leaves"]
places = isles |> Enum.sort_by(fn {x, z, _, _} -> :erlang.phash2({x, z}) end) |> Enum.take(48)

green =
  places
  |> Task.async_stream(
    fn {x, z, _, top} ->
      [cx, cy, cz] = Enum.map([x, top, z], &Integer.floor_div(&1, 16))
      keys = for dx <- -1..1, dy <- -1..1, dz <- -1..1, do: {cx + dx, cy + dy, cz + dz}
      held.(WorldGenerator.chunks(context, keys), leaves) != []
    end,
    max_concurrency: 4,
    timeout: 60_000
  )
  |> Enum.count(&(&1 == {:ok, true}))

if green < 30, do: raise("Only #{green} of 48 places on islands have a plant close by")

# The trees of the large island near the start hold on with roots and spread their branches.
grove = for cx <- 8..14, cz <- 31..39, cy <- 35..37, do: {cx, cy, cz}
grove = WorldGenerator.chunks(context, grove)

for name <- ~w(wood root branch),
    held.(grove, blocks["wyram:" <> name]) == [],
    do: raise("No #{name} on the island at 168 572 590")

# It ends in the air, far above the land.
{:ok, [%{height: ground}]} = Native.sample_world(context.resource, [{fx, fz}])
true = fy - max(ground, 0) > 100

true =
  World.get_blocks(for y <- (fy - 64)..(fy - 1), do: {fx, y, fz})
  |> Enum.all?(&(elem(&1, 1) == 0))

{cx, cy, cz} = {Integer.floor_div(fx, 16), Integer.floor_div(fy, 16), Integer.floor_div(fz, 16)}
near = for x <- -1..1, y <- -4..4, z <- -1..1, do: {cx + x, cy + y, cz + z}
region = {Integer.floor_div(cx, 4), Integer.floor_div(cz, 4)}

wait = fn predicate ->
  Enum.reduce_while(1..120, false, fn _, _ ->
    if predicate.(), do: {:halt, true}, else: {:cont, Process.sleep(100) != :ok}
  end)
end

# Real water that someone pours out in the same region does fall. It shows that the flow
# is at work here.
{wx, wz} =
  Enum.find(
    for(
      x <- 0..3,
      z <- 0..3,
      do: {elem(region, 0) * 64 + x * 16 + 8, elem(region, 1) * 64 + z * 16 + 8}
    ),
    fn {x, z} ->
      far = abs(Integer.floor_div(x, 16) - cx) > 1 or abs(Integer.floor_div(z, 16) - cz) > 1
      far and Enum.all?((fy - 8)..fy, &(World.get_block(x, &1, z) == 0))
    end
  )

pour = fn ->
  {:ok, _} = World.set_block(wx, fy, wz, water)
  true = wait.(fn -> Map.has_key?(liquids, World.get_block(wx, fy - 4, wz)) end)
  {:ok, _} = World.set_block(wx, fy, wz, 0)
  true = wait.(fn -> Enum.all?((fy - 8)..fy, &(World.get_block(wx, &1, wz) == 0)) end)
end

# A player builds beside the foot of the fall, which wakes the flow there.
{:ok, _} = World.set_block(fx + 3, fy, fz, stone)
before = World.get_chunks(near)
true = held.(before, brook) != [] and {fx, fy, fz} in held.(before, mist)
pour.()
true = World.get_chunks(near) == before

# The region is saved and its owner dies without closing it. The next owner checks every
# liquid of the file again, and finds none in the fall.
:ok = World.save()
{:ok, %{clean: false}} = RegionSave.read(RegionSave.path(World.directory(), region))
owner = World.region_pid(cx, cz)
monitor = Process.monitor(owner)
Process.exit(owner, :kill)

receive do
  {:DOWN, ^monitor, :process, ^owner, _} -> :ok
after
  5_000 -> raise "the region did not stop"
end

true = World.get_block(fx + 3, fy, fz) == stone
pour.()
true = World.get_chunks(near) == before

# The same after a region closed in order.
:ok = DynamicSupervisor.terminate_child(Wyram.Engine.RegionSupervisor, World.region_pid(cx, cz))
pour.()
true = World.get_chunks(near) == before

true =
  World.get_blocks(for y <- (fy - 64)..(fy - 1), do: {fx, y, fz})
  |> Enum.all?(&(elem(&1, 1) == 0))

IO.puts(
  "Islands in four layers, #{green} of 48 places near a plant and a waterfall at #{fx}, #{fy}, #{fz} that stays as it is smoke passed"
)
