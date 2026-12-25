alias Wyram.Engine.{Collision, PluginManager, World}

blocks = PluginManager.blocks()
root = Map.fetch!(blocks, "wyram:root")
branch = Map.fetch!(blocks, "wyram:branch")
rules = PluginManager.collision().connecting

for {id, names} <- [
      {root, ~w(root wood grass dirt sand stone bone bright_bone weathered_bone)},
      {branch, ~w(branch wood leaves)}
    ] do
  {^id, 4, holds} = List.keyfind(rules, id, 0)
  true = Enum.sort(holds) == Enum.sort(Enum.map(names, &Map.fetch!(blocks, "wyram:" <> &1)))
end

# Build across a chunk boundary, then walk between the roots and land on a branch.
for x <- 14..18, {z, id} <- [{0, root}, {2, root}, {6, branch}] do
  {:ok, _} = World.set_block(x, 350, z, id)
end

body = hd(PluginManager.character_definitions()).body
{height, _} = body.postures.stand

{:ok,
 [
   {{17.5, 350.0, 1.5}, {false, false, false}, false, _},
   {{16.5, 350.75, 6.5}, {false, true, false}, false, _}
 ]} =
  Collision.sweep([
    {{14.5, 350.0, 1.5}, {3.0, 0.0, 0.0}, body.radius, height},
    {{16.5, 352.0, 6.5}, {0.0, -2.0, 0.0}, body.radius, height}
  ])
