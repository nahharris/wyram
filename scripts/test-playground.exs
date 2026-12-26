# Runs in place of the game, in the playground that scripts/test-playground.ps1 opened.
alias Wyram.Engine.{Characters, PluginManager, World}
alias Wyram.Playground
alias Wyram.Playground.Course

[step] = System.argv()
%{name: "playground"} = PluginManager.world()

walls = Enum.find(Playground.layout(), &(&1.id == "walls"))
{x, _, z} = Course.start(walls)
floor = {floor(x), -1, floor(z)}
grass = PluginManager.blocks()["wyram:grass"]
stone = PluginManager.blocks()["wyram:stone"]
edited = World.get_block(floor(x), -1, floor(z))

# Play starts in front of the first wall, which is one block high.
%{x: ^x, z: ^z} = Characters.snapshot()
^stone = World.get_block(floor(x), 0, -1)
0 = World.get_block(floor(x), 1, -1)
^grass = World.get_block(-1000, -1, 1000)

# The target that refuses hooks is made of a block that only the playground has.
hook = Enum.find(Playground.layout(), &(&1.id == "hook"))
{x, _, z} = Course.start(hook, "smooth")
smooth = PluginManager.blocks()["test_playground:smooth"]
^smooth = World.get_block(floor(x), 1, floor(z) - 9)
# Woodland sprays also let a hook pass. The course's target still refuses it.
true = smooth in PluginManager.refusing_hooks()
false = stone in PluginManager.refusing_hooks()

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
