# All three are placeable in the packaged game. Puffcaps also grow beside sheltered walls.
alias Wyram.Character.{Contact, Input, State, Step}
alias Wyram.Engine.{Collision, PluginCatalog, PluginManager, World, WorldGenerator, WorldSave}
alias Wyram.Test.LegacySurface

Code.require_file("legacy-surface.exs", __DIR__)

names = ["ice", "trampoline", "puffcap"]

[ice, trampoline, puffcap] =
  for name <- names, do: Map.fetch!(PluginManager.placeable(), "wyram:" <> name)

stone = Map.fetch!(PluginManager.placeable(), "wyram:stone")
generated = inspect(PluginManager.worldgen(), limit: :infinity)

for {name, block} <- Enum.zip(names, [ice, trampoline, puffcap]) do
  true = Map.has_key?(PluginManager.block_icons(), block)
  true = String.contains?(generated, inspect(name)) == name in ["ice", "puffcap"]
end

# The blocks that a world made before these three was saved with.
before =
  PluginManager.blocks()
  |> Map.drop(Enum.map(names, &("wyram:" <> &1)))
  |> Map.keys()
  |> Enum.sort()
  |> Enum.with_index(1)
  |> Map.new()

package = Path.join(System.fetch_env!("WYRAM_DATA_DIR"), "plugins/wyram.wyrplug")
{:ok, files} = :zip.extract(String.to_charlist(package), [:memory])
file = fn name -> files |> List.keyfind(name, 0) |> elem(1) end

installed = %{
  manifest: Jason.decode!(file.(~c"manifest.json")),
  catalog:
    file.(~c"catalog.term")
    |> :erlang.binary_to_term([:safe])
    |> Wyram.Plugin.SharedParts.unpack()
    |> elem(1)
}

{:ok, opened} = PluginCatalog.build([installed], saved_block_ids: before)
true = Map.take(opened.blocks, Map.keys(before)) == before

for name <- names do
  block = opened.blocks["wyram:" <> name]
  true = block not in Map.values(before)
  true = opened.surfaces[block].top.block == "wyram:" <> name
end

# The previous Woodland release kept a six-element grove and no neighbor blocks.
# Open such a save with today's catalog. Only the registry may grow.
config = PluginManager.worldgen()
old = LegacySurface.earlier_blocks(config, PluginManager.blocks())
woods = LegacySurface.woodland(config)
description = WorldGenerator.describe(woods, nil, old)
root = Path.dirname(PluginManager.world().directory)
directory = Path.join(root, "woodland")
:ok = File.mkdir(directory)

:ok =
  WorldSave.write(directory, %{
    seed: 2026,
    plugins: PluginManager.plugin_versions(),
    blocks: old,
    generator: description
  })

{:ok, registry, %{name: "woodland", refused: [], metadata: saved}} =
  WorldSave.select(root, "woodland", &PluginCatalog.build([installed], saved_block_ids: &1))

true = Map.take(registry.blocks, Map.keys(old)) == old
true = Map.fetch!(registry.blocks, "wyram:prairie_loam") > map_size(old)
true = saved.generator == WorldGenerator.describe(woods, nil, registry.blocks)
{:ok, forest} = WorldGenerator.open(saved.generator, saved.seed)
{:ok, [%{land: 0}]} = Wyram.Engine.Native.sample_world(forest.resource, [{800, 835}])

# A line that ends exactly between two chunks also finds the block on the other side.
{:ok, _} = World.set_block(600, 250, 447, stone)
{:ok, [ray]} = Collision.sweep([{:ray, {600.5, 250.5, 452.0}, {0.0, 0.0, -4.0}}])
{{600.5, 250.5, 448.0}, {%{block: "wyram:stone"}, {600, 250, 447}}, false} = ray

# A lane of ice and one of stone, high up in the air.
[player | _] = PluginManager.character_definitions()

[on_stone, on_ice] =
  for {block, x} <- [{stone, 600}, {ice, 610}] do
    for dx <- 0..1, z <- 460..500, do: {:ok, _} = World.set_block(x + dx, 250, z, block)

    step = fn body, input ->
      {:ok, %{"player" => next}} = Step.advance([{"player", body, input}], &Collision.sweep/1)
      false = next.unavailable
      next
    end

    standing = step.(State.new(%{player | position: {x + 1.0, 251.0, 499.5}}), Input.idle())
    running = %{standing | velocity: {0.0, 0.0, -9.0}}
    still = Enum.reduce(1..200, running, fn _, body -> step.(body, Input.idle()) end)
    true = still.grounded
    {Contact.ground(still.contact), elem(running.position, 2) - elem(still.position, 2)}
  end

{%{block: "wyram:stone", slipperiness: grip}, short} = on_stone
{%{block: "wyram:ice", side: :top, slipperiness: slippery}, long} = on_ice
true = grip == 0.0
true = slippery > 0.5
true = long > short * 2

# A floor of each block with a wall of it at the far end, high up in the air.
[on_trampoline, on_puffcap] =
  for {block, x} <- [{trampoline, 620}, {puffcap, 630}] do
    for dx <- 0..1, z <- 492..500, do: {:ok, _} = World.set_block(x + dx, 250, z, block)
    for dx <- 0..1, y <- 251..256, do: {:ok, _} = World.set_block(x + dx, y, 492, block)

    steps = fn body, input ->
      Enum.scan(1..60, body, fn _, body ->
        {:ok, %{"player" => next}} =
          Step.advance([{"player", body, input}], &Collision.sweep/1)

        false = next.unavailable
        next
      end)
    end

    body = State.new(%{player | position: {x + 1.0, 254.0, 498.5}})
    dropped = steps.(body, Input.idle())
    thrown = steps.(%{body | velocity: {0.0, 0.0, -20.0}}, Input.idle())
    # How high it comes after the first contact, and how fast it comes back from the wall.
    {_, up} = Enum.split_while(dropped, &(elem(&1.velocity, 1) <= 0))
    highest = up |> Enum.map(&(elem(&1.position, 1) - 251.0)) |> Enum.max(fn -> 0.0 end)
    {highest, thrown |> Enum.map(&elem(&1.velocity, 2)) |> Enum.max()}
  end

# A drop of 3 blocks. The wall of the trampoline is solid, and all of the cap is soft.
{high, +0.0} = on_trampoline
{low, back} = on_puffcap
true = high > 1.4 and high < 2.5
true = low > 0.7 and low < high
true = back > 8.0
IO.puts("Ice, Trampoline and Puffcap are placeable and safe for older worlds")
