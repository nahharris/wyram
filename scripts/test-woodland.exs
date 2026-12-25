# In a new world all land is woodland, also where the red desert used to begin. What the
# other realms hold, and the shape of the land, must not change with it.
alias Wyram.Block.{Ref, Submerged}
alias Wyram.Engine.{Native, PluginManager, World, WorldGenerator}
alias Wyram.Test.LegacySurface
alias Wyram.WorldGen.Config

Code.require_file("legacy-surface.exs", __DIR__)

blocks = PluginManager.blocks()
config = WorldGenerator.normalize(PluginManager.worldgen())
description = WorldGenerator.describe(config, nil, blocks)
former = LegacySurface.restore(config)
former_description = WorldGenerator.describe(former, nil, blocks)

# The world being played is new, so it got these very settings.
true = PluginManager.world().metadata.generator == description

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

~w(wyram:grass wyram:forest_loam wyram:granite wyram:water) =
  Enum.map([woodland.surface, woodland.soil, woodland.rock, woodland.water], name)

[%{kind: :tree} = tree, %{kind: :boulder} = boulder] = woodland.features

~w(wyram:mantle_oak_log wyram:mantle_oak_leaves wyram:mantle_oak_root wyram:mantle_oak_branch) =
  Enum.map([tree.block, tree.accent, tree.root, tree.branch], name)

~w(wyram:granite wyram:granite) = Enum.map([boulder.block, boulder.accent], name)

# They stand exactly where and as large as before.
[former_woods] = for %{id: "wyram:woodland"} = biome <- former.biomes, do: biome
placement = fn feature -> Map.drop(feature, [:block, :accent, :root, :branch]) end
true = Enum.map(woodland.features, placement) == Enum.map(former_woods.features, placement)

# Nothing refers to a block that is missing, or to one of the desert.
desert_blocks = for id <- ~w(sand red_rock ochre ironstone cactus), do: "wyram:" <> id
names = for %Ref{} = ref <- Config.references(config), uniq: true, do: name.(ref)
[] = Enum.reject(names, &is_map_key(blocks, &1))
[] = Enum.filter(desert_blocks, &(&1 in names))

# Weather and air are listed once for each biome that is left.
game = World.generation()
true = length(game.weather) == length(config.biomes)
true = length(game.air) == length(config.biomes)

land = fn config, column -> Enum.at(config.biomes, column.land).id end

# Every world starts on dry ground in the woodland. So does the place where the same seed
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
IO.inspect(counts, label: "Former dry starts in 128 worlds, now all woodland")
true = counts["wyram:red_desert"] in 10..118 and counts["wyram:woodland"] in 10..118

# The same holds far from the start. The sea, the underworld and the skies stay as they were.
{:ok, new} = WorldGenerator.open(description, 2026)
{:ok, old} = WorldGenerator.open(former_description, 2026)
places = for z <- -2048..2048//128, x <- -2048..2048//128, do: {x, z}
{:ok, columns} = Native.sample_world(new.resource, places)
{:ok, before} = Native.sample_world(old.resource, places)
other = fn config, index -> index && Enum.at(config.biomes, index).id end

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
true = Enum.any?(sky, fn {_, data} -> byte_size(data) > 2 end)

# Where dunes and mesas lay, the ground is now made of the woodland alone, and oaks grow.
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
  ~w(grass forest_loam granite mantle_oak_log mantle_oak_leaves mantle_oak_root mantle_oak_branch)

[] = Enum.reject(wanted, &(blocks["wyram:" <> &1] in found))

# The builder can place the very same materials away from the forest.
for {name, x} <- Enum.with_index(wanted, 3230) do
  id = Map.fetch!(PluginManager.placeable(), "wyram:" <> name)
  ^id = Map.fetch!(blocks, "wyram:" <> name)
  {:ok, _} = World.set_block(x, 300, 3210, id)
  ^id = World.get_block(x, 300, 3210)
end

IO.puts("Woodland on all land, with the other realms unchanged, smoke passed")
