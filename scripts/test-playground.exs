# Runs in place of the game, in the playground that scripts/test-playground.ps1 opened.
alias Wyram.Engine.{Characters, PluginManager, World}
alias Wyram.Playground
alias Wyram.Playground.Course

[step] = System.argv()
%{name: "playground"} = PluginManager.world()

walls = Enum.find(Playground.layout(), &(&1.id == "walls"))
{x, _, z} = Course.start(walls)
floor = {floor(x), -1, floor(z)}
blocks = PluginManager.blocks()
grass = blocks["wyram:grass"]
stone = blocks["wyram:stone"]
edited = World.get_block(floor(x), -1, floor(z))

# Play starts in front of the first wall, which is one block high.
%{x: ^x, z: ^z} = Characters.snapshot()
^stone = World.get_block(floor(x), 0, -1)
0 = World.get_block(floor(x), 1, -1)
^grass = World.get_block(-1000, -1, 1000)

# The target that refuses hooks is made of a block that only the playground has.
hook = Enum.find(Playground.layout(), &(&1.id == "hook"))
{x, _, z} = Course.start(hook, "smooth")
smooth = blocks["test_playground:smooth"]
^smooth = World.get_block(floor(x), 1, floor(z) - 9)

# Sprays from every Surface family let a hook pass. The course's target still refuses it.
refusing = PluginManager.refusing_hooks()
true = smooth in refusing
false = stone in refusing

for plant <- ~w(bluebell dry_grass fireweed cane river_mint tree_fern sun_orchid) do
  true = Map.fetch!(blocks, "wyram:" <> plant) in refusing
end

# The dummies stand in their places whenever it opens.
combat = Enum.find(Playground.layout(), &(&1.id == "combat"))
bodies = :sys.get_state(Characters).bodies

for {id, _, {x, _, z}, _} <- combat.creatures do
  %{position: {^x, _, ^z}} = Map.fetch!(bodies, id)
end

case step do
  "edit" ->
    Code.require_file("test-playground-moves.exs", __DIR__)
    ^grass = edited
    {:ok, _} = World.set_block(elem(floor, 0), -1, elem(floor, 2), 0)
    :ok = World.save()

  "edited" ->
    0 = edited

  "reset" ->
    ^grass = edited
end
