# The open sea is wide.
alias Wyram.Engine.{Native, PluginManager, World, WorldGenerator}

config = WorldGenerator.normalize(PluginManager.worldgen())
index = fn id -> Enum.find_index(config.biomes, &(&1.id == "wyram:" <> id)) end
sea = index.("open_sea")
game = World.generation()

# Deep water far from the coasts is open sea, not a patchwork with the forest.
places = for x <- -40..40//2, z <- -40..40//2, do: {x * 16, z * 16}
{:ok, columns} = Native.sample_world(game.resource, places)
deep = for {place, %{height: h} = c} <- Enum.zip(places, columns), h < -75, do: {place, c}
share = Enum.count(deep, fn {_, c} -> c.land == sea end) / length(deep)
if share < 0.9, do: raise("Only #{share} of the deep water is open sea")

IO.puts("Open sea: #{round(share * 100)}% of the deep water smoke passed")
