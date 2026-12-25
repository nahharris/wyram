alias Wyram.Engine.{Native, PluginManager, World, WorldGenerator}

config = WorldGenerator.normalize(PluginManager.worldgen())
index = fn id -> Enum.find_index(config.biomes, &(&1.id == "wyram:" <> id)) end
forest = index.("kelp_forest")
sea = index.("open_sea")
true = is_integer(forest) and is_integer(sea)
game = World.generation()
true = Enum.at(game.air, forest) != Enum.at(game.air, sea)
true = Enum.at(game.weather, forest) != Enum.at(game.weather, sea)

{:ok, columns} =
  Native.sample_world(game.resource, for(x <- -1920..1920//96, z <- -1920..1920//96, do: {x, z}))

true = Enum.any?(columns, &(&1.land == forest and &1.height in -5..-1))
true = Enum.any?(columns, &(&1.land == sea))

# Walk west from the dry edge into shell sand, through shallows into the grove.
path = for x <- 950..790//-1, do: {x, 455}
{:ok, coast} = Native.sample_world(game.resource, path)
true = hd(coast).height >= 0 and List.last(coast).height < -15

true =
  Enum.all?(Enum.chunk_every(coast, 2, 1, :discard), fn [a, b] ->
    abs(a.height - b.height) <= 1
  end)

blocks = PluginManager.blocks()
water = Map.fetch!(blocks, "wyram:water")
sand = Map.fetch!(blocks, "wyram:shell_sand")

true = Enum.any?(coast, &(&1.land == forest and &1.height in -5..-1))

for {{x, z}, %{land: ^forest, height: h}} <- Enum.zip(path, coast) do
  ^sand = World.get_block(x, h, z)
end

# These are generated handles in the installed game. Each real edit must recover the source.
names = ~w(kelp kelp_blade fire_coral moon_coral sea_grass)
stem = Map.fetch!(blocks, "wyram:kelp#in_wyram:water")
leaf = Map.fetch!(blocks, "wyram:kelp_blade#in_wyram:water")
connecting = PluginManager.collision().connecting
{^stem, _, stems_hold} = List.keyfind(connecting, stem, 0)
{^leaf, _, leaves_hold} = List.keyfind(connecting, leaf, 0)
true = stem in stems_hold and leaf in stems_hold
true = stem in leaves_hold and leaf not in leaves_hold
liquids = PluginManager.liquids()
render = PluginManager.render_descriptors()
keys = for cx <- 49..52, cz <- 27..28, cy <- -2..0, do: {cx, cy, cz}

chunks =
  Enum.flat_map(Enum.chunk_every(keys, 16), fn batch ->
    {:ok, result} = Native.generate_world_chunks(game.resource, batch)
    result
  end)

for name <- names do
  dry = Map.fetch!(blocks, "wyram:" <> name)
  wet = Map.fetch!(blocks, "wyram:" <> name <> "#in_wyram:water")
  %{source: ^water, level: 0} = liquids[wet]
  %{block: ^dry} = render[wet]
  if name in ~w(fire_coral moon_coral), do: true = render[dry].emissive

  {x, y, z} =
    Enum.find_value(chunks, fn {{cx, cy, cz}, data} ->
      case :binary.match(data, <<wet::little-16>>) do
        {offset, 2} when rem(offset, 2) == 0 ->
          i = div(offset, 2)
          {cx * 16 + rem(i, 16), cy * 16 + div(i, 256), cz * 16 + rem(div(i, 16), 16)}

        _ ->
          nil
      end
    end)

  ^wet = World.get_block(x, y, z)
  {:ok, _} = World.set_block(x, y, z, 0)
  ^water = World.get_block(x, y, z)
  {:ok, _} = World.set_block(x, y, z, dry)
  ^wet = World.get_block(x, y, z)
end
