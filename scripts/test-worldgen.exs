alias Wyram.Engine.{Characters, Native, PluginManager, World, WorldGenerator, WorldSave}

config = PluginManager.worldgen()
true = config.height == 512
true = config.sea_level == 0
context = World.generation()
flow = Enum.at(PluginManager.liquids()[PluginManager.blocks()["wyram:water"]].variants, 1)
:ok = World.apply_liquid_edits([{{8000, 320, 8000}, 0, flow}, {{8000, -193, 8000}, 0, flow}])
true = World.get_block(8000, 320, 8000) == 0
true = World.get_block(8000, -193, 8000) == 0
true = context.bounds == {-192, 319}

{:ok, columns} =
  Native.sample_world(
    context.resource,
    for(z <- -2048..2048//128, x <- -2048..2048//128, do: {x, z})
  )

true = Enum.any?(columns, &(&1.height < -16))
true = Enum.any?(columns, &(&1.height > 64))
true = Enum.any?(columns, & &1.island)
{:error, :out_of_world} = World.set_block(0, -193, 0, 0)
{:error, :out_of_world} = World.set_block(0, 320, 0, 0)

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
  "512-block world, negative depth, climate fields, islands, safe spawn and reopened save smoke passed"
)
