alias Wyram.Engine.{Native, PluginManager, World, WorldGenerator}

config = WorldGenerator.normalize(PluginManager.worldgen())
description = WorldGenerator.describe(config, nil, PluginManager.blocks())

starts =
  for seed <- 1..128 do
    {:ok, %{resource: resource}} = WorldGenerator.open(description, seed)
    {x, y, z} = Native.generator_spawn(resource)
    {:ok, [ground]} = Native.sample_world(resource, [{x, z}])
    true = ground.height > config.sea_level and y > ground.height
    Enum.at(config.biomes, ground.land).id
  end

counts = Enum.frequencies(starts)
IO.inspect(counts, label: "Dry starts in 128 worlds")
true = counts["wyram:red_desert"] in 10..118 and counts["wyram:woodland"] in 10..118

# Crossing the margin near the original start, the path keeps returning to both
# kinds of ground. Removing the desert leaves the shape of the woodland alone.
woodland = Enum.find_index(config.biomes, &(&1.id == "wyram:woodland"))
desert = Enum.find_index(config.biomes, &(&1.id == "wyram:red_desert"))
{:ok, mixed} = WorldGenerator.open(description, 2026)
true = Enum.at(mixed.weather, desert).rain < Enum.at(mixed.weather, woodland).rain
true = Enum.at(mixed.air, desert) != Enum.at(mixed.air, woodland)
without = %{config | biomes: List.delete_at(config.biomes, desert)}
{:ok, original} = WorldGenerator.compile(without, 2026, nil, PluginManager.blocks())
places = for x <- 600..960//6, z <- 680..980//6, do: {x, z}
{:ok, margin} = Native.sample_world(mixed.resource, places)
{:ok, before} = Native.sample_world(original.resource, places)

for {%{land: ^woodland} = here, was} <- Enum.zip(margin, before) do
  true = here.height == was.height
end

crossings =
  for path <- Enum.chunk_every(margin, 51) do
    path
    |> Enum.map(& &1.land)
    |> Enum.filter(&(&1 in [woodland, desert]))
    |> Enum.dedup()
    |> length()
  end

true = Enum.count(crossings, &(&1 >= 5)) >= 5

# The edge of a patch must not itself turn into a mesa wall.
walks = for z <- 780..816//4, x <- 600..960, do: {x, z}
{:ok, edge} = Native.sample_world(mixed.resource, walks)
{:ok, hills} = Native.sample_world(original.resource, walks)

steps =
  for path <- Enum.chunk_every(Enum.zip(edge, hills), 361),
      [{a, old_a}, {b, old_b}] <- Enum.chunk_every(path, 2, 1, :discard),
      a.land != b.land,
      a.land in [woodland, desert] and b.land in [woodland, desert] do
    abs(a.height - old_a.height) + abs(b.height - old_b.height)
  end

true = length(steps) > 20 and Enum.max(steps) <= 1

for {name, x} <- Enum.with_index(~w(sand red_rock ochre ironstone cactus), 3210) do
  block = Map.fetch!(PluginManager.placeable(), "wyram:" <> name)
  {:ok, _revision} = World.set_block(x, 300, 3210, block)
  ^block = World.get_block(x, 300, 3210)
end
