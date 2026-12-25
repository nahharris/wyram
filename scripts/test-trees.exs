alias Wyram.Engine.{Collision, PluginManager, World}

blocks = PluginManager.blocks()
root = Map.fetch!(blocks, "wyram:root")
branch = Map.fetch!(blocks, "wyram:branch")
rules = PluginManager.collision().connecting

# The installed woodland uses the same two blocks for generation and building.
keys = for x <- 43..45, z <- 62..64, y <- 4..6, do: {x, y, z}
{:ok, chunks} = Wyram.Engine.Native.generate_world_chunks(World.generation().resource, keys)

ids =
  for {_, data} <- chunks,
      <<id::little-16 <- data>>,
      id in [root, branch],
      into: MapSet.new(),
      do: id

true = ids == MapSet.new([root, branch])

# In water or lava, a root or a branch holds the same blocks and is held like in air.
for {thin, names} <- [
      {"root",
       ~w(wood dead_wood grass dirt sand shell_sand silt stone bone bright_bone weathered_bone)},
      {"branch", ~w(wood dead_wood leaves)}
    ] do
  states = [thin | Enum.map(~w(water lava), &"#{thin}#in_wyram:#{&1}")]
  expected = Enum.sort(Enum.map(states ++ names, &Map.fetch!(blocks, "wyram:" <> &1)))

  for state <- states do
    {_, 4, holds} = List.keyfind(rules, Map.fetch!(blocks, "wyram:" <> state), 0)
    true = Enum.sort(holds) == expected
  end
end

# The dwarf's left edge passes at 7/8, inside the cell but clear of the root.
# Build across a chunk boundary, then walk between the roots and land on a branch.
for x <- 14..18, {z, id} <- [{0, root}, {2, root}, {6, branch}] do
  {:ok, _} = World.set_block(x, 350, z, id)
end

body = hd(PluginManager.character_definitions()).body
{height, _} = body.postures.stand

{:ok,
 [
   {{17.5, 350.0, 1.25}, {false, false, false}, false, _},
   {{16.5, 350.75, 6.5}, {false, true, false}, false, _}
 ]} =
  Collision.sweep([
    {{14.5, 350.0, 1.25}, {3.0, 0.0, 0.0}, body.radius, height},
    {{16.5, 352.0, 6.5}, {0.0, -2.0, 0.0}, body.radius, height}
  ])
