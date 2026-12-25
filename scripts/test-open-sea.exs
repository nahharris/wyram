# The open sea is a place of its own: dark silt, little life, a rare light, and wide.
alias Wyram.Engine.{Native, PluginManager, World, WorldGenerator}

config = WorldGenerator.normalize(PluginManager.worldgen())
index = fn id -> Enum.find_index(config.biomes, &(&1.id == "wyram:" <> id)) end
[sea, forest, woods] = Enum.map(~w(open_sea kelp_forest woodland), index)
game = World.generation()

# Its weather and its air are its own.
for own <- [game.air, game.weather], other <- [forest, woods] do
  true = Enum.at(own, sea) != Enum.at(own, other)
end

blocks = PluginManager.blocks()

[water, silt, stone, dirt, loam] =
  Enum.map(~w(water silt stone dirt forest_loam), &blocks["wyram:" <> &1])

wet = fn name -> blocks["wyram:#{name}#in_wyram:water"] end
[grass, coral, kelp] = Enum.map(~w(sea_grass moon_coral kelp), wet)

# Deep water far from the coasts is open sea, not a patchwork with the forest.
places = for x <- -40..40//2, z <- -40..40//2, do: {x * 16, z * 16}
{:ok, columns} = Native.sample_world(game.resource, places)
deep = for {place, %{height: h} = c} <- Enum.zip(places, columns), h < -75, do: {place, c}
share = Enum.count(deep, fn {_, c} -> c.land == sea end) / length(deep)
if share < 0.9, do: raise("Only #{share} of the deep water is open sea")

# What stands in one part of it, 12 by 12 chunks wide and far from the forest.
{{cx, cz}, floor} =
  Enum.find_value(deep, fn {{x, z}, _} ->
    {cx, cz} = {div(x, 16), div(z, 16)}
    square = for dx <- -6..6, dz <- -6..6, do: {(cx + dx) * 16, (cz + dz) * 16}
    {:ok, floor} = Native.sample_world(game.resource, square)
    if Enum.all?(floor, &(&1.land == sea)), do: {{cx, cz}, floor}
  end)

{low, high} =
  floor |> Enum.map(& &1.height) |> Enum.min_max()

layers = (Integer.floor_div(low, 16) - 1)..(Integer.floor_div(high, 16) + 1)
keys = for x <- -6..5, y <- layers, z <- -6..5, do: {cx + x, y, cz + z}

counts =
  WorldGenerator.chunks(game, keys)
  |> Enum.reduce(%{}, fn {_, data}, counts ->
    ids = if byte_size(data) == 2, do: [], else: for(<<id::little-16 <- data>>, do: id)
    Enum.reduce(ids, counts, &Map.update(&2, &1, 1, fn n -> n + 1 end))
  end)

count = &Map.get(counts, &1, 0)
true = count.(silt) > 20_000 and count.(dirt) == 0 and count.(loam) == 0
true = count.(stone) > 0
# Something grows there and something shines, but far less than in the forest.
area = 12 * 12
true = count.(grass) in div(area, 4)..(area * 8)
true = count.(coral) in 8..(area * 2)
# At most a stray stalk of the forest.
true = count.(kelp) < 500
%{block: dry} = PluginManager.render_descriptors()[coral]
true = PluginManager.render_descriptors()[dry].emissive
# Roots of sea grass and coral hold on to the silt.
{^grass, _, holds} = List.keyfind(PluginManager.collision().connecting, grass, 0)
true = silt in holds and water not in holds

IO.puts(
  "Open sea: #{round(share * 100)}% of the deep water, #{count.(grass)} grass and #{count.(coral)} coral smoke passed"
)
