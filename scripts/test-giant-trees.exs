alias Wyram.Engine.{Native, PluginManager, World, WorldGenerator}

Code.require_file("legacy-surface.exs", __DIR__)

installed = WorldGenerator.normalize(PluginManager.worldgen())
config = Wyram.Test.LegacySurface.woodland(installed)
blocks = PluginManager.blocks()
{:ok, context} = WorldGenerator.compile(config, World.generation().seed, nil, blocks)
woods = Enum.find(config.biomes, &(&1.id == "wyram:woodland"))

# Keep the first Woodland build's terrain and climate. Without the grove, every
# root, log and leaf in a chunk must belong to the giant itself.
alone = fn tree ->
  biomes =
    for b <- config.biomes do
      %{b | features: [], grove: nil, structures: if(b == woods, do: [tree], else: [])}
    end

  {:ok, world} = WorldGenerator.compile(%{config | biomes: biomes}, context.seed, nil, blocks)
  {:ok, sites} = Native.structure_anchors(world.resource, {-8192, -8192}, {8191, 8191})

  nearest =
    for {x, _, z} = p <- sites, max(abs(x), abs(z)) < 8192 - 2 * tree.distance do
      distances = for {a, _, b} = q <- sites, p != q, do: (x - a) ** 2 + (z - b) ** 2
      :math.sqrt(Enum.min(distances))
    end

  mean = Enum.sum(nearest) / length(nearest)
  true = abs(mean - tree.distance) < tree.distance * 0.15
  {world, Enum.sort_by(sites, fn {x, _, z} -> x * x + z * z end)}
end

around = fn world, {x, y, z}, radius, height ->
  keys =
    for cx <- -radius..radius, cz <- -radius..radius, cy <- -1..height do
      {Integer.floor_div(x, 16) + cx, Integer.floor_div(y, 16) + cy,
       Integer.floor_div(z, 16) + cz}
    end

  chunks = WorldGenerator.chunks(world, keys) |> Map.new()
  ^chunks = WorldGenerator.chunks(world, Enum.reverse(keys)) |> Map.new()
  chunks
end

id = fn name -> Map.fetch!(blocks, "wyram:" <> name) end
species = ~w(archwood wellheart broadmast)
shells = Enum.map(species, &id.("weathered_" <> &1))
grass = id.("forest_loam_grass")
oak = id.("mantle_oak_log")
oak_leaves = id.("mantle_oak_leaves")

[living] = Enum.filter(woods.structures, &(&1.salt == 512))
{young, [place | _]} = alone.(living)
{_, ground, _} = place
chunks = around.(young, place, 2, 5)

count = fn chunks, id, low, high ->
  for {{_, cy, _}, data} <- chunks,
      {block, index} <- Enum.with_index(for(<<b::little-16 <- data>>, do: b)),
      block == id,
      (cy * 16 + div(index, 256)) in low..high,
      reduce: 0 do
    n -> n + 1
  end
end

[kind] =
  Enum.filter(species, &(count.(chunks, id.(&1 <> "_log"), ground + 23, ground + 40) > 300))

[wood, root, branch, leaves] =
  for part <- ~w(log root branch leaves), do: id.(kind <> "_" <> part)

true = count.(chunks, root, ground - 8, ground + 8) > 20
true = count.(chunks, wood, ground + 23, ground + 40) > 300
true = count.(chunks, branch, ground + 23, ground + 80) > 20
true = count.(chunks, leaves, ground + 40, ground + 80) > 5000

[hollow] = Enum.filter(woods.structures, &(&1.salt == 511))
distances = Enum.map(woods.structures, & &1.distance)
true = Enum.uniq(distances) == distances
true = living.distance < hollow.distance and hollow.distance < 2400

# The shipped relief, shelf and roughness put the highest ground below
# 290. A dry site's center is above sea level. See Hollow.lean.
true = config.relief == 140 and config.terrain == %Wyram.WorldGen.Terrain{}

for biome <- installed.biomes, biome.realm == :surface do
  true = biome.elevation_offset == 0
  true = is_nil(biome.mesas) or biome.mesas.height < 290
end

Code.require_file("test-hollow-forms.exs", __DIR__)
HollowForms.check(hollow)
HollowForms.living(living)

{old, [home, inland | _]} = alone.(hollow)
{_, ground, _} = home
chunks = around.(old, home, 3, 8)
[dead] = Enum.filter(shells, &(count.(chunks, &1, ground + 30, ground + 65) > 5000))
true = count.(chunks, grass, ground + 28, ground + 115) > 50
true = count.(chunks, oak, ground + 28, ground + 115) > 50
true = count.(chunks, oak_leaves, ground + 28, ground + 125) > 500

# The old crown still reaches out over the forest, even above the little
# trees on its lower shoulders. A tall straight tube cannot satisfy this.
{hx, _, hz} = home

high_limbs =
  for {{cx, cy, cz}, data} <- chunks,
      cy * 16 + 15 >= ground + 70,
      {^dead, i} <- Enum.with_index(for(<<b::little-16 <- data>>, do: b)),
      cy * 16 + div(i, 256) >= ground + 70,
      x = cx * 16 + rem(i, 16) - hx,
      z = cz * 16 + rem(div(i, 16), 16) - hz,
      x * x + z * z > 30 * 30,
      reduce: 0 do
    n -> n + 1
  end

true = high_limbs > 100

# Read the center sample and its neighbors from the public distant tile.
# Each column has a run count followed by {inclusive top, block} pairs.
column = fn column, bytes, index ->
  <<n::little-16, runs::binary-size(n * 4), rest::binary>> = bytes

  if index == 0 do
    for <<top::little-signed-16, id::little-16 <- runs>>, do: {top, id}
  else
    column.(column, rest, index - 1)
  end
end

for {world, {x, y, z}, bark} <- [{old, home, dead}, {young, place, wood}],
    cell <- [2, 4, 8, 16] do
  cx = Integer.floor_div(x, cell)
  cz = Integer.floor_div(z, cell)
  key = {Integer.floor_div(cx, 32), Integer.floor_div(cz, 32)}

  {:ok, [{^key, <<_::16, bytes::binary>>}]} =
    Native.distant_tiles(world.resource, cell, [key], [], [])

  center = (Integer.mod(cz, 32) + 1) * 34 + Integer.mod(cx, 32) + 1
  runs = column.(column, bytes, center)
  at = fn runs, h -> Enum.find_value(runs, 0, fn {top, id} -> if top >= h, do: id end) end

  if bark == dead do
    # A missing tree would also leave the shaft open.
    true =
      Enum.any?(0..33, fn row ->
        # Sample across the tile through the shaft in both directions.
        hits =
          for index <- [34 * row + rem(center, 34), 34 * div(center, 34) + row],
              {top, ^dead} <- column.(column, bytes, index),
              top > y + 38,
              do: top

        hits != []
      end)

    true = Enum.all?((y + 12)..(y + 150), &(at.(runs, &1) == 0))
  else
    true = Enum.any?((y + 35)..(y + 90), &(at.(runs, &1) == leaves))
  end
end

# These fixed crossings are from the first Woodland build. Read the same
# generator as the isolated sites above, including when sweeping the player.
chunk = &Integer.floor_div(&1, 16)

read = fn chunks, x, y, z ->
  bytes = Map.fetch!(chunks, {chunk.(x), chunk.(y), chunk.(z)})

  {:ok, block} =
    Native.read_block(bytes, Integer.mod(x, 16), Integer.mod(y, 16), Integer.mod(z, 16))

  block
end

# Two unobstructed walks below arches. A continuous floor keeps the sweep
# from passing across a hole in midair.
body = hd(PluginManager.character_definitions()).body
{height, _} = body.postures.stand
true = body.radius <= 0.375 and height <= 1.375

for {x, y, z, steps, material} <- [
      {-2489, 4, -2359, 20, id.("weathered_wellheart")},
      {-342, 57, 1348, 28, id.("wellheart_log")}
    ] do
  keys =
    for cx <- chunk.(x - 1)..chunk.(x + 1),
        cy <- chunk.(y - 1)..chunk.(y + 35),
        cz <- chunk.(z - steps - 1)..chunk.(z + 1),
        do: {cx, cy, cz}

  arch = WorldGenerator.chunks(context, keys)
  chunks = Map.new(arch)

  for dz <- 0..steps do
    true = read.(chunks, x, y - 1, z - dz) != 0
  end

  walks =
    for dz <- 0..(steps - 1) do
      {{x + 0.5, y + 0.125, z - dz + 0.5}, {0.0, 0.0, -1.0}, body.radius, height}
    end

  {:ok, results} = Wyram.Engine.Collision.sweep(arch, walks, PluginManager.collision())

  for {result, dz} <- Enum.with_index(results, 1) do
    finish = {x + 0.5, y + 0.125, z - dz + 0.5}
    {^finish, {false, false, false}, false, _} = result
  end

  true =
    Enum.any?(0..steps, fn dz ->
      Enum.any?((y + 2)..(y + 35), &(read.(chunks, x, &1, z - dz) == material))
    end)
end

# A woodland crown actually intersects the wall. It survives in the
# opening, but the wall wins where the living leaves would cross it.
biomes = for b <- config.biomes, do: %{b | structures: []}
{:ok, bare} = WorldGenerator.compile(%{config | biomes: biomes}, context.seed, nil, blocks)

foliage =
  for tree <- woods.features,
      tree.root != nil,
      do: Map.fetch!(blocks, Wyram.Block.Ref.canonical_id(tree.accent))

keys = for x <- 13..16, z <- 54..57, y <- 0..1, do: {x, y, z}
with_giant = Map.new(WorldGenerator.chunks(context, keys))

changes =
  for {key, data} <- WorldGenerator.chunks(bare, keys),
      {leaf, i} <- Enum.with_index(for(<<b::little-16 <- data>>, do: b)),
      leaf in foliage,
      uniq: true do
    {:ok, now} = Native.read_block(with_giant[key], rem(i, 16), div(i, 256), rem(div(i, 16), 16))
    if now == leaf, do: :survives, else: now
  end

true = dead in changes and :survives in changes

# On a slope, the shell and the living trunk continue through the ground
# on both sides. Use the inland shell. At the coastal site this ring
# crosses a two-block opening with the arch three blocks above the grass.
for {world, {x, _, z}, materials, radius} <- [
      {old, inland, shells, 18},
      {young, place, [wood], 4}
    ] do
  positions =
    for i <- 0..15,
        angle = :math.pi() * i / 8,
        do: {x + round(radius * :math.cos(angle)), z + round(radius * :math.sin(angle))}

  {:ok, columns} = Native.sample_world(world.resource, positions)

  keys =
    for {{px, pz}, col} <- Enum.zip(positions, columns),
        dy <- -1..3,
        uniq: true,
        do: {chunk.(px), chunk.(col.height + dy), chunk.(pz)}

  ring = Map.new(WorldGenerator.chunks(context, keys))

  heights =
    for {{px, pz}, col} <- Enum.zip(positions, columns),
        bark = read.(ring, px, col.height + 3, pz),
        bark in materials do
      for dy <- -1..2, do: ^bark = read.(ring, px, col.height + dy, pz)
      col.height
    end

  true = length(heights) >= 4 and Enum.max(heights) > Enum.min(heights)
end

# A Crownback crosses a hollow at this site. The earlier population keeps
# its bone even where the shell alone would have placed dead wood.
[{_, shell}] = WorldGenerator.chunks(old, [{539, 2, 1177}])
{:ok, crossing} = Native.read_block(shell, 13, 13, 5)
true = crossing in shells
both = Map.new(WorldGenerator.chunks(context, [{539, 2, 1177}]))
true = read.(both, 8637, 45, 18_837) == Map.fetch!(blocks, "wyram:bone")
