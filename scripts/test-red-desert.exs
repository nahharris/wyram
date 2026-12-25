# New worlds have no red desert, but those that were made with one keep it. It is also the
# only land with mesas and a border to another biome, so both are checked here.
alias Wyram.Engine.{Native, PluginManager, World, WorldGenerator, WorldSave}
alias Wyram.Test.LegacySurface

Code.require_file("legacy-surface.exs", __DIR__)

blocks = PluginManager.blocks()
former = LegacySurface.restore(WorldGenerator.normalize(PluginManager.worldgen()))
description = WorldGenerator.describe(former, nil, blocks)

# Crossing the margin near the original start, the path keeps returning to both
# kinds of ground. New worlds, without the desert, keep the shape of the woodland.
woodland = Enum.find_index(former.biomes, &(&1.id == "wyram:woodland"))
desert = Enum.find_index(former.biomes, &(&1.id == "wyram:red_desert"))
{:ok, mixed} = WorldGenerator.open(description, 2026)
true = Enum.at(mixed.weather, desert).rain < Enum.at(mixed.weather, woodland).rain
true = Enum.at(mixed.air, desert) != Enum.at(mixed.air, woodland)
{:ok, shipped} = WorldGenerator.compile(PluginManager.worldgen(), 2026, nil, blocks)
places = for x <- 600..960//6, z <- 680..980//6, do: {x, z}
{:ok, margin} = Native.sample_world(mixed.resource, places)
{:ok, now} = Native.sample_world(shipped.resource, places)

for {%{land: ^woodland} = was, here} <- Enum.zip(margin, now) do
  true = was.height == here.height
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
{:ok, hills} = Native.sample_world(shipped.resource, walks)

steps =
  for path <- Enum.chunk_every(Enum.zip(edge, hills), 361),
      [{a, plain_a}, {b, plain_b}] <- Enum.chunk_every(path, 2, 1, :discard),
      a.land != b.land,
      a.land in [woodland, desert] and b.land in [woodland, desert] do
    abs(a.height - plain_a.height) + abs(b.height - plain_b.height)
  end

true = length(steps) > 20 and Enum.max(steps) <= 1

# Further inside, the desert still has its mesas.
wide = for x <- -2048..2048//128, z <- -2048..2048//128, do: {x, z}
{:ok, far} = Native.sample_world(mixed.resource, wide)
{:ok, plain} = Native.sample_world(shipped.resource, wide)
rises = for {%{land: ^desert} = was, here} <- Enum.zip(far, plain), do: was.height - here.height
true = Enum.max(rises) > 16

# A world saved with the desert opens with its own settings, whatever new worlds get.
registry = %{versions: PluginManager.plugin_versions(), blocks: blocks}
worlds = Path.join(System.fetch_env!("WYRAM_DATA_DIR"), "former-worlds")
saved = %{seed: 2026, plugins: registry.versions, blocks: blocks, generator: description}
false = description == WorldGenerator.describe(PluginManager.worldgen(), nil, blocks)
:ok = WorldSave.write(Path.join(worlds, "desert"), saved)

{:ok, _, %{name: "desert", refused: [], metadata: opened}} =
  WorldSave.select(worlds, "desert", fn _ -> {:ok, registry} end)

true = opened == saved
{:ok, reopened} = WorldGenerator.open(opened.generator, opened.seed)
keys = for x <- 54..58, y <- 1..3, z <- 51..55, do: {x, y, z}
chunks = WorldGenerator.chunks(reopened, keys)
true = chunks == WorldGenerator.chunks(mixed, keys)
found = for {_, data} <- chunks, <<id::little-16 <- data>>, uniq: true, do: id

for id <- ~w(sand red_rock ochre cactus) do
  true = Map.fetch!(blocks, "wyram:" <> id) in found
end

# In the old world the same claw and petrified grove straddle two soils.
# Cover on the claw crosses a vertical chunk boundary.
for {x, y, z, names} <- [
      {-1776, 111, 453, ~w(weathered_bone dirt grass leaves)},
      {-1740, 115, 463, ~w(weathered_bone sand)},
      {-3796, 50, -2734, ~w(petrified_bark dirt grass leaves)},
      {-3798, 50, -2735, ~w(petrified_wood red_rock sand cactus)}
    ] do
  for {name, dy} <- Enum.with_index(names) do
    key = {Integer.floor_div(x, 16), Integer.floor_div(y + dy, 16), Integer.floor_div(z, 16)}
    [{^key, data}] = WorldGenerator.chunks(reopened, [key])
    id = Map.fetch!(blocks, "wyram:" <> name)

    {:ok, ^id} =
      Native.read_block(data, Integer.mod(x, 16), Integer.mod(y + dy, 16), Integer.mod(z, 16))
  end
end

# Its blocks can still be built with in every world.
for {name, x} <- Enum.with_index(~w(sand red_rock ochre ironstone cactus), 3210) do
  block = Map.fetch!(PluginManager.placeable(), "wyram:" <> name)
  {:ok, _revision} = World.set_block(x, 300, 3210, block)
  ^block = World.get_block(x, 300, 3210)
end
