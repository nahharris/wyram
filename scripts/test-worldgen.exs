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

[:ocean, :skies, :surface, :underworld] =
  config.biomes |> Enum.map(& &1.realm) |> Enum.uniq() |> Enum.sort()

{:error, :out_of_world} = World.set_block(0, -1025, 0, 0)
{:error, :out_of_world} = World.set_block(0, 1024, 0, 0)

# Halls lie below, and some of them can be reached on foot.
{:ok, rooms} = Native.cave_rooms(context.resource, {-2048, -2048}, {2048, 2048})
true = Enum.any?(rooms, &(&1.height >= 50))
true = Enum.any?(rooms, & &1.entrance)
# Others are sealed, and violet veins lead there.
sealed = Enum.filter(rooms, & &1.sealed)
true = Enum.all?(sealed, &(&1.entrance == nil))
vein = PluginManager.blocks()["wyram:violet_vein"]
%{place: {rx, ry, rz}} = Enum.max_by(sealed, & &1.radius)
around = for dx <- -3..3, dy <- -2..-1, do: {div(rx, 16) + dx, div(ry, 16) + dy, div(rz, 16)}
veined = Native.generate_world_chunks(context.resource, around) |> elem(1)
true = Enum.any?(veined, fn {_, data} -> :binary.match(data, <<vein::little-16>>) != :nomatch end)

Code.require_file("test-sixpeak.exs", __DIR__)
Code.require_file("test-crownback-finds.exs", __DIR__)
Code.require_file("test-stone-trunks.exs", __DIR__)
Code.require_file("test-trees.exs", __DIR__)
Code.require_file("test-giant-trees.exs", __DIR__)

# Digging into plain rock and building in plain air last beyond a restart of their region.
{px, pz} = {8192, -8192}
stone = PluginManager.blocks()["wyram:stone"]
dark_rock = PluginManager.blocks()["wyram:dark_rock"]

plain = fn id ->
  Enum.find(-63..62, fn cy -> World.get_chunk(512, cy, -512).data == <<id::little-16>> end)
end

# Use an actual plain chunk of geological rock, below every possible sea floor.
natural =
  MapSet.new(
    Enum.take(config.geology, 88),
    &Map.fetch!(PluginManager.blocks(), Wyram.Block.Ref.canonical_id(&1))
  )

{rock, host} =
  Enum.find_value(-63..-24, fn cy ->
    case World.get_chunk(512, cy, -512).data do
      <<id::little-16>> -> if MapSet.member?(natural, id), do: {cy * 16, id}
      _ -> nil
    end
  end)

sky = plain.(0) * 16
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
true = World.get_block(px + 1, rock, pz) == host
true = World.get_block(px, sky, pz) == stone
true = World.get_block(px + 1, sky, pz) == 0
true = World.get_block(px, lowest, pz) == 0
true = World.get_block(px + 1, lowest, pz) == dark_rock
true = World.get_block(px, highest, pz) == stone
true = World.get_block(px + 1, highest, pz) == 0

player = Characters.snapshot()

{:ok, [{_, {false, false, false}, false, _}]} =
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
