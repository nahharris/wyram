id = Wyram.Engine.PluginManager.blocks()["test_terrain:violet"]
{:ok, _revision} = Wyram.Engine.World.set_block(0, 74, 0, id)

# Stop as the game does, immediately after the edit: shutdown must save it.
System.stop(0)
Process.sleep(:infinity)
