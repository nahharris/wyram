alias Wyram.Engine.{Native, PluginManager, World, WorldGenerator}
alias Wyram.WorldGen.Structure

Code.require_file("test-stone-trunk-breaks.exs", __DIR__)

config = WorldGenerator.normalize(PluginManager.worldgen())
context = World.generation()
blocks = PluginManager.blocks()

[bark, wood, ring, heart] =
  stone =
  for name <- ~w(bark wood ring heart), do: Map.fetch!(blocks, "wyram:petrified_" <> name)

desert = Enum.find(config.biomes, &(&1.id == "wyram:red_desert"))
woods = Enum.find(config.biomes, &(&1.id == "wyram:woodland"))
[trunks] = Enum.filter(desert.structures, &(&1.salt == 510))
[colossi] = Enum.filter(desert.structures, &(&1.salt == 500))

# A population of its own, with strays in the woodland, and less worn than
# the colossi of the same generation.
[woodland] = Enum.filter(woods.structures, &(&1.salt == 510))
[woodland_bones] = Enum.filter(woods.structures, &(&1.salt == 500))

# The petrified grove sinks as a whole. The exposed pieces collect the
# same local soil and plants as G1 bones in each biome.
{_, cover} = trunks.burial
true = trunks.burial == colossi.burial
true = trunks.soil_cover == colossi.soil_cover and trunks.sprout == colossi.sprout

true =
  woodland == %{
    trunks
    | preference: 0.15,
      soil_cover: woodland_bones.soil_cover,
      sprout: woodland_bones.sprout
  }

for younger <- Enum.filter(woods.structures, &(&1.salt in [511, 512])) do
  true = younger.burial == nil and younger.soil_cover == 0.0 and younger.sprout == nil
end

true = trunks.preference == 1.0 and trunks.distance == 2400
true = trunks.distance not in for(other <- desert.structures, other != trunks, do: other.distance)
true = trunks.wear > 0 and trunks.wear < colossi.wear
true = Structure.reach(trunks) <= 256

# Several sites, and no two alike.
sites =
  for parts <- Structure.choices(trunks) do
    for {from, to, radius, block} <- Structure.segments(%{trunks | parts: parts}),
        do: {from, to, radius, block && Map.fetch!(blocks, Wyram.Block.Ref.canonical_id(block))}
  end

true = length(sites) >= 8 and sites == Enum.uniq(sites)
largest = elem(trunks.scale, 1)

for site <- sites do
  solid = Enum.filter(site, fn {_, _, _, block} -> block end)
  true = Enum.sort(Enum.uniq(for {_, _, _, block} <- solid, do: block)) == Enum.sort(stone)

  # A trunk is a stack of layers around one axis: bark, then wood and darker
  # rings in turn, then the heart. Whoever breaks or digs it meets them in
  # that order.
  trunks_of_site = solid |> Enum.group_by(fn {from, to, _, _} -> {from, to} end) |> Map.values()
  cores = Enum.filter(trunks_of_site, fn layers -> elem(List.last(layers), 3) == heart end)
  true = length(cores) >= 3

  for layers <- cores do
    [^bark, ^wood | inner] = for {_, _, _, block} <- layers, do: block
    true = List.last(inner) == heart
    true = Enum.all?(Enum.drop(inner, -1), &(&1 in [ring, wood]))
    true = Enum.dedup(inner) == inner
    radii = for {_, _, {a, b}, _} <- layers, do: max(a, b)
    true = radii == Enum.sort(radii, :desc) and Enum.uniq(radii) == radii
    # None is wider than 60 blocks.
    true = hd(radii) * largest <= 30
  end

  # Pieces lie beside what still stands.
  lying = fn {{_, a, _}, {_, b, _}} -> abs(a - b) < 12 end
  true = Enum.any?(cores, fn [{from, to, _, _} | _] -> lying.({from, to}) end)
end

widest =
  for site <- sites, {_, _, {a, b}, block} <- site, block, do: max(a, b) * largest

true = Enum.max(widest) == 30

# Most sites have a trunk that still stands high.
standing =
  Enum.count(sites, fn site ->
    Enum.any?(site, fn {{_, a, _}, {_, b, _}, _, block} -> block && max(a, b) * largest >= 60 end)
  end)

true = standing * 2 > length(sites)

# The trunks don't move a single colossus, and the other way round.
only = fn keep ->
  biomes =
    for biome <- config.biomes, do: %{biome | structures: Enum.filter(biome.structures, keep)}

  {:ok, world} = WorldGenerator.compile(%{config | biomes: biomes}, context.seed, nil, blocks)
  world.resource
end

survey = fn resource, extent ->
  for x <- -extent..(extent - 1)//16_384, z <- -extent..(extent - 1)//16_384, reduce: [] do
    acc ->
      {:ok, found} = Native.structure_anchors(resource, {x, z}, {x + 16_383, z + 16_383})
      found ++ acc
  end
end

alone = only.(&(&1.salt == 510))
anchors = survey.(alone, 32_768)
others = survey.(only.(&(&1.salt != 510)), 16_384)
inside = Enum.filter(anchors, fn {x, _, z} -> x in -16_384..16_383 and z in -16_384..16_383 end)
true = Enum.sort(survey.(context.resource, 16_384)) == Enum.sort(inside ++ others)

{:ok, grounds} = Native.sample_world(alone, for({x, _, z} <- anchors, do: {x, z}))
counts = Enum.frequencies_by(grounds, &Enum.at(config.biomes, &1.land).id)
true = Map.fetch!(counts, desert.id) > Map.fetch!(counts, woods.id)
true = Map.fetch!(counts, woods.id) > 0

nearest =
  for {x, _, z} = p <- anchors, max(abs(x), abs(z)) < 32_768 - 2 * trunks.distance do
    distances = for {a, _, b} = q <- anchors, p != q, do: (x - a) ** 2 + (z - b) ** 2
    :math.sqrt(Enum.min(distances))
  end

mean = Enum.sum(nearest) / length(nearest)
IO.puts("petrified trunks: #{inspect(counts)}, #{length(nearest)} interior, mean #{round(mean)}")
true = length(nearest) > 150
true = abs(mean - trunks.distance) < trunks.distance / 10

# At a biome edge, the same exposed grove holds two kinds of soil.
# A broken face high up on a ridge also catches soil above its cut.
for {x, y, z, base, layers} <- [
      {-3796, 50, -2734, bark, ~w(dirt grass leaves)},
      {-3798, 50, -2735, wood, ~w(red_rock sand cactus)},
      {-696, 217, -5835, bark, ~w(dirt grass leaves)}
    ] do
  ^base = World.get_block(x, y, z)

  for {name, dy} <- Enum.with_index(layers, 1) do
    true = World.get_block(x, y + dy, z) == Map.fetch!(blocks, "wyram:" <> name)
  end
end

# The nearest grove is buried. Find all four layers below ground and
# check they survive generating the chunks in reverse order.
{x, y, z} = Enum.min_by(anchors, fn {x, _, z} -> x * x + z * z end)

keys =
  for cx <- -4..4, cz <- -4..4, cy <- -5..1 do
    {Integer.floor_div(x, 16) + cx, Integer.floor_div(y, 16) + cy, Integer.floor_div(z, 16) + cz}
  end

found =
  keys
  |> World.get_chunks()
  |> Enum.filter(fn {_, data} -> byte_size(data) > 2 end)
  |> Enum.filter(fn {_, data} ->
    Enum.any?(for(<<id::little-16 <- data>>, do: id), &(&1 in stone))
  end)
  |> Map.new()

seen =
  found |> Map.values() |> Enum.flat_map(&for(<<id::little-16 <- &1>>, do: id)) |> Enum.uniq()

true = Enum.all?(stone, &(&1 in seen))

for {{_, cy, _}, data} <- found,
    {id, i} <- Enum.with_index(for(<<id::little-16 <- data>>, do: id)),
    id in stone do
  true = cy * 16 + div(i, 256) <= y - cover
end

reverse = found |> Map.keys() |> Enum.sort() |> Enum.reverse()
^found = WorldGenerator.chunks(context, reverse) |> Map.new()

# Each of them can be dug out and put back.
for id <- stone do
  {{cx, cy, cz}, data} =
    Enum.find(found, fn {_, data} -> id in for(<<block::little-16 <- data>>, do: block) end)

  at = Enum.find_index(for(<<block::little-16 <- data>>, do: block), &(&1 == id))
  {px, py, pz} = {cx * 16 + rem(at, 16), cy * 16 + div(at, 256), cz * 16 + rem(div(at, 16), 16)}
  ^id = World.get_block(px, py, pz)
  {:ok, _} = World.set_block(px, py, pz, 0)
  0 = World.get_block(px, py, pz)
  {:ok, _} = World.set_block(px, py, pz, id)
  ^id = World.get_block(px, py, pz)
end
