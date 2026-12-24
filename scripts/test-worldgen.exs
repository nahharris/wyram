alias Wyram.Engine.{Characters, Native, PluginManager, World, WorldGenerator, WorldSave}

config = PluginManager.worldgen()
true = config.height == 2048
true = config.sea_level == 0
context = World.generation()
flow = Enum.at(PluginManager.liquids()[PluginManager.blocks()["wyram:water"]].variants, 1)
:ok = World.apply_liquid_edits([{{8000, 1024, 8000}, 0, flow}, {{8000, -1025, 8000}, 0, flow}])
true = World.get_block(8000, 1024, 8000) == 0
true = World.get_block(8000, -1025, 8000) == 0
true = context.bounds == {-1024, 1023}

{:ok, columns} =
  Native.sample_world(
    context.resource,
    for(z <- -2048..2048//128, x <- -2048..2048//128, do: {x, z})
  )

true = Enum.any?(columns, &(&1.height < -16))
true = Enum.any?(columns, &(&1.height > 64))
true = Enum.any?(columns, & &1.island)

# Every realm lies where the game says: its sky above 500, its underworld below -100.
true = Enum.all?(columns, &(&1.island == nil or elem(&1.island, 0) >= 500))
true = Enum.all?(columns, &(&1.roof <= -100 and &1.roof <= &1.height - 32))
[:ocean, :skies, :surface, :underworld] = config.biomes |> Enum.map(& &1.realm) |> Enum.sort()
{:error, :out_of_world} = World.set_block(0, -1025, 0, 0)
{:error, :out_of_world} = World.set_block(0, 1024, 0, 0)

# Halls lie below, and some of them can be reached on foot.
{:ok, rooms} = Native.cave_rooms(context.resource, {-2048, -2048}, {2048, 2048})
true = Enum.any?(rooms, &(&1.height >= 50))
true = Enum.any?(rooms, & &1.entrance)

# A colossus stands within reach of the start and spans several regions.
{:ok, anchors} = Native.structure_anchors(context.resource, {-2048, -2048}, {2048, 2048})
{ax, ay, az} = Enum.min_by(anchors, fn {x, _, z} -> x * x + z * z end)
bones = for name <- ["wyram:bone", "wyram:horn"], do: PluginManager.blocks()[name]

bone_regions =
  for x <- -12..12, z <- -12..12, y <- 0..3 do
    {Integer.floor_div(ax, 16) + x, Integer.floor_div(ay, 16) + y, Integer.floor_div(az, 16) + z}
  end
  |> Enum.chunk_every(256)
  |> Enum.flat_map(&World.get_chunks/1)
  |> Enum.filter(fn {_, data} ->
    Enum.any?(for(<<id::little-16 <- data>>, do: id), &(&1 in bones))
  end)
  |> Enum.uniq_by(fn {{x, _, z}, _} -> {Integer.floor_div(x, 4), Integer.floor_div(z, 4)} end)

true = length(bone_regions) >= 4

# Digging into plain rock and building in plain air last beyond a restart of their region.
{px, pz} = {8192, -8192}
stone = PluginManager.blocks()["wyram:stone"]
dark_rock = PluginManager.blocks()["wyram:dark_rock"]

plain = fn id ->
  Enum.find(-63..62, fn cy -> World.get_chunk(512, cy, -512).data == <<id::little-16>> end)
end

{rock, sky} = {plain.(stone) * 16, plain.(0) * 16}
{lowest, highest} = context.bounds
{:ok, 1} = World.set_block(px, rock, pz, 0)
{:ok, 1} = World.set_block(px, sky, pz, stone)
# The same at the very ends of the world.
true = World.get_block(px, lowest, pz) == dark_rock
{:ok, 1} = World.set_block(px, lowest, pz, 0)
{:ok, 1} = World.set_block(px, highest, pz, stone)
owner = World.region_pid(512, -512)
:ok = DynamicSupervisor.terminate_child(Wyram.Engine.RegionSupervisor, owner)
true = World.get_block(px, rock, pz) == 0
true = World.get_block(px + 1, rock, pz) == stone
true = World.get_block(px, sky, pz) == stone
true = World.get_block(px + 1, sky, pz) == 0
true = World.get_block(px, lowest, pz) == 0
true = World.get_block(px + 1, lowest, pz) == dark_rock
true = World.get_block(px, highest, pz) == stone
true = World.get_block(px + 1, highest, pz) == 0

player = Characters.snapshot()

{:ok, [{_, {false, false, false}, false}]} =
  Wyram.Engine.Collision.sweep([
    {List.to_tuple(player.feet), {0.0, 0.0, 0.0}, player.radius, player.height}
  ])

# A saved world reopens with the same seed and complete terrain settings.
{:ok, _} = World.set_block(8000, 200, 8000, PluginManager.blocks()["wyram:stone"])
:ok = World.save()
world = PluginManager.world()
registry = %{versions: PluginManager.plugin_versions(), blocks: PluginManager.blocks()}

{:ok, _, %{metadata: saved}} =
  WorldSave.select(Path.dirname(world.directory), world.name, fn _ -> {:ok, registry} end)

true = saved == world.metadata
{:ok, reopened} = WorldGenerator.open(saved.generator, saved.seed)
true = World.get_chunks([{70, 1, 70}]) == WorldGenerator.chunks(reopened, [{70, 1, 70}])
{:ok, alternate} = WorldGenerator.open(saved.generator, 41)
{:ok, [one]} = Native.sample_world(context.resource, [{1024, 1024}])
{:ok, [two]} = Native.sample_world(alternate.resource, [{1024, 1024}])
false = one.climate == two.climate

IO.puts(
  "2,048-block world, negative depth, climate fields, islands, safe spawn and reopened save smoke passed"
)
