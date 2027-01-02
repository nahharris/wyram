# The first Woodland build replaced the red desert. Opening those settings must still give
# the original woodland across all land, with the other realms unchanged.
alias Wyram.Block.{Ref, Submerged}
alias Wyram.Engine.{Native, PluginManager, World, WorldGenerator}
alias Wyram.Test.LegacySurface
alias Wyram.WorldGen.Config

Code.require_file("legacy-surface.exs", __DIR__)

blocks = PluginManager.blocks()
installed = WorldGenerator.normalize(PluginManager.worldgen())
config = LegacySurface.woodland(installed)
description = WorldGenerator.describe(config, nil, blocks)
former = LegacySurface.restore(config)
former_description = WorldGenerator.describe(former, nil, blocks)

# The saved six-element grove predates the separate profile key.
[wire | _] = description.settings.biomes
6 = tuple_size(wire.grove)
false = Map.has_key?(wire, :grove_profile)
true = PluginManager.world().metadata.generator == WorldGenerator.describe(installed, nil, blocks)

[
  surface: "wyram:woodland",
  ocean: "wyram:kelp_forest",
  ocean: "wyram:open_sea",
  underworld: "wyram:crystal_dark",
  skies: "wyram:high_meadows"
] = Enum.map(config.biomes, &{&1.realm, &1.id})

# The land has a wood, a soil and a rock of its own.
name = fn place -> Submerged.canonical_id(place) end
[woodland | _] = config.biomes

~w(wyram:forest_loam_grass wyram:forest_loam wyram:granite wyram:water) =
  Enum.map([woodland.surface, woodland.soil, woodland.rock, woodland.water], name)

{trees, [boulder]} = Enum.split_with(woodland.features, &(&1.kind != :boulder))
[%{kind: :spreading_tree} = tree | _] = trees
true = length(trees) == 7
[17] = Enum.uniq(Enum.map(trees, & &1.spacing))

~w(wyram:mantle_oak_log wyram:mantle_oak_leaves wyram:mantle_oak_root wyram:mantle_oak_branch) =
  Enum.map([tree.block, tree.accent, tree.root, tree.branch], name)

~w(wyram:granite wyram:granite) = Enum.map([boulder.block, boulder.accent], name)

textures = PluginManager.block_textures()
pixels = fn data -> for <<r, g, b <- Base.decode64!(data)>>, do: {r, g, b} end

# One flat cutout over the real floor. Each drawing leaves some ground exposed.
litter = Map.fetch!(blocks, "wyram:leaf_litter")
{^litter, 9, []} = List.keyfind(PluginManager.collision().connecting, litter, 0)
true = litter in PluginManager.noncolliding()

for [_, data] <- Map.fetch!(textures, litter).top do
  gaps = Enum.count(pixels.(data), &(&1 == {255, 0, 255}))
  true = gaps in 1..63
end

# A root has its own drawing, but the bark carries on down the column. The sides
# can mirror together. Turning just the root sideways would break the grain.
woods = ~w(mantle_oak white_birch copper_hazel flag_alder red_willow wing_maple seam_elm
           archwood wellheart broadmast)

other_woods =
  for {"wyram:" <> name, _} <- blocks, String.ends_with?(name, "_log") do
    String.replace_suffix(name, "_log", "")
  end

for wood <- Enum.uniq(woods ++ other_woods) do
  trunk = Map.fetch!(textures, Map.fetch!(blocks, "wyram:#{wood}_log"))
  root = Map.fetch!(textures, Map.fetch!(blocks, "wyram:#{wood}_root"))
  unless trunk.upright and root.upright, do: raise("Bark turns sideways on #{wood}")

  edge = fn face -> {Enum.take(face, 8), Enum.take(face, -8)} end
  sides = Enum.map(trunk.side, fn [_, data] -> pixels.(data) end)
  bark = sides |> List.flatten() |> MapSet.new()
  [rim] = sides |> Enum.map(edge) |> Enum.uniq()

  for [_, data] <- root.side do
    face = pixels.(data)

    unless edge.(face) == rim do
      raise "Root grain breaks at the edge of #{wood}"
    end

    # Leave room for a line of dried silt across an alder toe.
    accents = if wood == "flag_alder", do: 8, else: 0

    if Enum.count(face, &(not MapSet.member?(bark, &1))) > accents do
      raise "Root loses the bark colors of #{wood}"
    end
  end
end

# These surfaces expose the same material when cut or seen from below.
texture = fn name -> Map.fetch!(textures, Map.fetch!(blocks, "wyram:" <> name)) end
true = texture.("lantern_bark").top == texture.("mantle_oak_log").top
true = texture.("fen_mat").bottom == texture.("peat").top

# A grass cap keeps the soil's horizontal drawing and its exposed lower strata.
soils = ~w(forest_loam sandy_loam red_clay granite_gravel)

for soil <- soils ++ ~w(flood_silt prairie_loam) do
  cap = texture.(soil <> "_grass")
  base = texture.(soil)
  true = cap.bottom == base.top
  true = length(cap.side) == length(base.side)

  for pair <- Enum.zip(cap.side, base.side) do
    {[weight, above], [weight, below]} = pair
    face = pixels.(above)
    ground = pixels.(below)
    true = Enum.take(face, -24) == Enum.take(ground, -24)

    # In green turf we can also distinguish soil between the blades. Prairie grass is gold.
    if soil != "prairie_loam" do
      mineral =
        for {{r, g, b} = p, q} <- Enum.zip(face, ground), g <= r or g <= b do
          ^q = p
        end

      true = length(mineral) >= 24
    end
  end
end

# All atlas references resolve. Only the original Woodland fixture excludes the desert.
desert_blocks = for id <- ~w(sand red_rock ochre ironstone cactus), do: "wyram:" <> id
names = for %Ref{} = ref <- Config.references(installed), uniq: true, do: name.(ref)
[] = Enum.reject(names, &is_map_key(blocks, &1))
true = Enum.all?(desert_blocks, &(&1 in names))
forest_names = for %Ref{} = ref <- Config.references(config), do: name.(ref)
[] = Enum.filter(desert_blocks, &(&1 in forest_names))

land = fn config, column -> Enum.at(config.biomes, column.land).id end

# Each of these worlds starts on dry ground in the woodland. So does the place where the same seed
# started before, which was in the desert for many of them.
starts =
  for seed <- 1..128 do
    {:ok, %{resource: new}} = WorldGenerator.open(description, seed)
    {:ok, %{resource: old}} = WorldGenerator.open(former_description, seed)
    {x, y, z} = Native.generator_spawn(new)
    {fx, fy, fz} = Native.generator_spawn(old)
    {:ok, [ground, there]} = Native.sample_world(new, [{x, z}, {fx, fz}])
    {:ok, [before]} = Native.sample_world(old, [{fx, fz}])
    true = ground.height > config.sea_level and y > ground.height
    true = before.height > config.sea_level and fy > before.height
    "wyram:woodland" = land.(config, ground)
    "wyram:woodland" = land.(config, there)
    land.(former, before)
  end

counts = Enum.frequencies(starts)
IO.inspect(counts, label: "Mixed Surface starts in 128 worlds, all Woodland in the next build")
true = counts["wyram:red_desert"] in 10..118 and counts["wyram:woodland"] in 10..118

# The same holds far from the start. The sea, the underworld and the skies stay as they were.
{:ok, new} = WorldGenerator.open(description, 2026)
{:ok, old} = WorldGenerator.open(former_description, 2026)
places = for z <- -2048..2048//128, x <- -2048..2048//128, do: {x, z}
{:ok, columns} = Native.sample_world(new.resource, places)
{:ok, before} = Native.sample_world(old.resource, places)
{:ok, today} = Native.sample_world(World.generation().resource, places)
other = fn config, index -> index && Enum.at(config.biomes, index).id end

# The new valleys can change ground height, but the ocean and other realms stay put.
for {here, was} <- Enum.zip(today, columns) do
  true = here.climate == was.climate and here.roof == was.roof and here.island == was.island
  true = other.(installed, here.deep) == other.(config, was.deep)
  true = other.(installed, here.skies) == other.(config, was.skies)
  current = Enum.at(installed.biomes, here.land)

  if land.(config, was) == "wyram:woodland" do
    :surface = current.realm
  else
    true = current.id == land.(config, was) and here.height == was.height
  end
end

kinds =
  for {here, was} <- Enum.zip(columns, before) do
    true = here.climate == was.climate and here.roof == was.roof and here.island == was.island
    true = other.(config, here.deep) == other.(former, was.deep)
    true = other.(config, here.skies) == other.(former, was.skies)

    case land.(former, was) do
      "wyram:red_desert" ->
        "wyram:woodland" = land.(config, here)
        :desert

      same ->
        ^same = land.(config, here)
        true = here.height == was.height
        if same == "wyram:woodland", do: :woodland, else: :sea
    end
  end

[:desert, :sea, :woodland] = kinds |> Enum.uniq() |> Enum.sort()

# An island of the skies holds the same blocks.
islands = for x <- 9..12, y <- 34..37, z <- 33..36, do: {x, y, z}
sky = WorldGenerator.chunks(new, islands)
true = sky == WorldGenerator.chunks(old, islands)
# The later geological atlas changes only the island's stone into lifted rock.
lifted =
  PluginManager.worldgen().geology
  |> Enum.slice(133, 12)
  |> Enum.map(&Map.fetch!(blocks, name.(&1)))

stone = Map.fetch!(blocks, "wyram:stone")
today_sky = WorldGenerator.chunks(World.generation(), islands)
true = today_sky != sky

for {{key, old_data}, {other_key, new_data}} <- Enum.zip(sky, today_sky) do
  ^key = other_key
  old_ids = for <<id::little-16 <- Wyram.Engine.ChunkData.full(old_data)>>, do: id
  new_ids = for <<id::little-16 <- Wyram.Engine.ChunkData.full(new_data)>>, do: id

  for {old_id, new_id} <- Enum.zip(old_ids, new_ids) do
    if old_id == stone do
      true = new_id in lifted
    else
      ^old_id = new_id
    end
  end
end

true = Enum.any?(sky, fn {_, data} -> byte_size(data) > 2 end)

# Where dunes and mesas lay, the first Woodland build has only forest, and oaks grow.
margin = for x <- 600..960//16, z <- 680..980//16, do: {x, z}
{:ok, was} = Native.sample_world(old.resource, margin)
dunes = for {place, c} <- Enum.zip(margin, was), land.(former, c) == "wyram:red_desert", do: place
true = length(dunes) > 20
{:ok, grounds} = Native.sample_world(new.resource, dunes)

keys =
  for {{x, z}, %{height: height}} <- Enum.zip(dunes, grounds), dy <- -2..2 do
    {Integer.floor_div(x, 16), Integer.floor_div(height, 16) + dy, Integer.floor_div(z, 16)}
  end

found =
  for {_, data} <- WorldGenerator.chunks(new, keys),
      <<id::little-16 <- data>>,
      uniq: true,
      do: id

[] = Enum.filter(desert_blocks, &(blocks[&1] in found))

wanted =
  ~w(forest_loam_grass forest_loam granite mantle_oak_log mantle_oak_leaves mantle_oak_root mantle_oak_branch)

[] = Enum.reject(wanted, &(blocks["wyram:" <> &1] in found))

# Sample both sides of the chunk plane at ground level, including distant stands.
keys =
  for {{x, z}, %{height: y}} <- Enum.zip(places, columns),
      y > config.sea_level + 2,
      dy <- -1..1,
      do: {div(x, 16), Integer.floor_div(y, 16) + dy, div(z, 16)}

samples = keys |> Enum.chunk_every(128) |> Enum.flat_map(&WorldGenerator.chunks(new, &1))
present = MapSet.new(for {_, data} <- samples, <<id::little-16 <- data>>, do: id)

for species <- trees, ref <- [species.block, species.accent, species.root, species.branch] do
  true = MapSet.member?(present, Map.fetch!(blocks, name.(ref)))
end

caps = Map.new(soils, &{blocks["wyram:#{&1}_grass"], blocks["wyram:" <> &1]})

pairs =
  for {_, data} <- samples,
      {cap, i} <- Enum.with_index(for(<<b::little-16 <- data>>, do: b)),
      i >= 256,
      is_map_key(caps, cap),
      uniq: true do
    <<below::little-16>> = binary_part(data, (i - 256) * 2, 2)
    {cap, below}
  end

for {cap, soil} <- caps do
  true = {cap, soil} in pairs
  false = Enum.any?(pairs, fn {a, b} -> a == cap and b != soil and b in Map.values(caps) end)
end

# The builder can place the very same materials away from the forest.
for {name, x} <- Enum.with_index(wanted, 3230) do
  id = Map.fetch!(PluginManager.placeable(), "wyram:" <> name)
  ^id = Map.fetch!(blocks, "wyram:" <> name)
  {:ok, _} = World.set_block(x, 300, 3210, id)
  ^id = World.get_block(x, 300, 3210)
end

IO.puts("First Woodland build, with the other realms unchanged, smoke passed")
