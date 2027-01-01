alias Wyram.Engine.{ChunkData, ChunkStream, Control, DistantTerrain, Paths, PluginManager, World}

{:ok, _} = Application.ensure_all_started(:wyram_engine)
false = List.keymember?(Supervisor.which_children(Wyram.Engine.Supervisor), Control, 0)
false = Code.ensure_loaded?(Control)
false = Code.ensure_loaded?(Wyram.Engine.Trace)
false = Code.ensure_loaded?(Wyram.Playground.Course)
false = File.exists?(Path.join(Paths.data_dir(), "control.json"))
11 = ChunkStream.view_radius()
3 = DistantTerrain.ring_count(11)
["wyram"] = Map.keys(PluginManager.plugin_versions())

%{height: 2048, sea_level: 0} = PluginManager.worldgen()
{low, high} = {-1024, 1023} = World.generation().bounds
%{"wyram:stone" => stone, "wyram:dark_rock" => dark_rock} = PluginManager.blocks()
^dark_rock = World.get_block(0, low, 0)
8192 = byte_size(ChunkData.full(World.get_chunk(0, -64, 0).data))
0 = World.get_block(0, high, 0)
{:ok, _} = World.set_block(0, high, 0, stone)
{:ok, _} = World.set_block(0, low, 0, 0)
^stone = World.get_block(0, high, 0)
0 = World.get_block(0, low, 0)
{:error, :out_of_world} = World.set_block(0, high + 1, 0, stone)
{:error, :out_of_world} = World.set_block(0, low - 1, 0, stone)
:ok = World.save()
Code.require_file("test-realms.exs", __DIR__)
Code.require_file("survey-geology.exs", __DIR__)

# The release has no model validation switch. Check the loaded production catalog
# against the same models and poses that the native client tests import.
catalog = %{models: PluginManager.character_models(), poses: PluginManager.character_poses()}
fixture = Path.expand("../native/crates/wyram_client/src/fixtures/dwarves.json", __DIR__)
true = Jason.decode!(Jason.encode!(catalog)) == Jason.decode!(File.read!(fixture))
