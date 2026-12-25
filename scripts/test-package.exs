alias Wyram.Engine.{ChunkData, Control, PluginManager, World}

{:ok, _} = Application.ensure_all_started(:wyram_engine)
true = List.keymember?(Supervisor.which_children(Wyram.Engine.Supervisor), Control, 0)
false = Code.ensure_loaded?(Wyram.Playground.Course)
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

catalog = %{models: PluginManager.character_models(), poses: PluginManager.character_poses()}
path = Path.join(System.fetch_env!("WYRAM_DATA_DIR"), "character-models.json")
File.write!(path, Jason.encode!(catalog))
