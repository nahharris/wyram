# Runs inside the packaged Wyram game: Ice is there to place, feels slippery to the real dwarf, isn't
# part of the generated world, and leaves the blocks of older worlds alone.
alias Wyram.Character.{Contact, Input, State, Step}
alias Wyram.Engine.{Collision, PluginCatalog, PluginManager, World}

ice = Map.fetch!(PluginManager.placeable(), "wyram:ice")
stone = Map.fetch!(PluginManager.placeable(), "wyram:stone")
true = Map.has_key?(PluginManager.block_icons(), ice)
false = PluginManager.worldgen() |> inspect(limit: :infinity) |> String.contains?("\"ice\"")

# The blocks that a world made before Ice was saved with.
before = %{
  "wyram:bone" => 1,
  "wyram:dirt" => 2,
  "wyram:grass" => 3,
  "wyram:horn" => 4,
  "wyram:lava" => 5,
  "wyram:lava#falling" => 6,
  "wyram:lava#flow_1" => 7,
  "wyram:lava#flow_2" => 8,
  "wyram:lava#flow_3" => 9,
  "wyram:leaves" => 10,
  "wyram:stone" => 11,
  "wyram:water" => 12,
  "wyram:water#falling" => 13,
  "wyram:water#flow_1" => 14,
  "wyram:water#flow_2" => 15,
  "wyram:water#flow_3" => 16,
  "wyram:water#flow_4" => 17,
  "wyram:water#flow_5" => 18,
  "wyram:water#flow_6" => 19,
  "wyram:water#flow_7" => 20,
  "wyram:wood" => 21
}

package = Path.join(System.fetch_env!("WYRAM_DATA_DIR"), "plugins/wyram.wyrplug")
{:ok, files} = :zip.extract(String.to_charlist(package), [:memory])
file = fn name -> files |> List.keyfind(name, 0) |> elem(1) end

installed = %{
  manifest: Jason.decode!(file.(~c"manifest.json")),
  catalog: :erlang.binary_to_term(file.(~c"catalog.term"), [:safe])
}

{:ok, opened} = PluginCatalog.build([installed], saved_block_ids: before)
true = Map.take(opened.blocks, Map.keys(before)) == before
true = opened.blocks["wyram:ice"] not in Map.values(before)
true = opened.surfaces[opened.blocks["wyram:ice"]].top.block == "wyram:ice"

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
IO.puts("Ice is placeable, slippery, not generated and safe for older worlds")
