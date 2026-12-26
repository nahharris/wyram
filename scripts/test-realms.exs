# Visits every realm of the real game along the route in docs/world-generation.md. Works in
# the packaged engine too, and fails if a realm or what makes it a place of its own is missing.
alias Wyram.Block.Ref
alias Wyram.Character.Contact

alias Wyram.Engine.{
  Characters,
  ChunkData,
  Collision,
  Native,
  PluginManager,
  Sky,
  World,
  WorldGenerator
}

2026 = PluginManager.world().metadata.seed
%{resource: resource} = game = World.generation()
biomes = WorldGenerator.normalize(PluginManager.worldgen()).biomes
blocks = PluginManager.blocks()

# The player stands at a place, in the air of its realm, with the blocks of its biome around.
visit = fn name, realm, {x, y, z}, wanted ->
  # Ask the same clearance question in one batch. This also works in the
  # installed engine, where there is no development teleport command.
  body = Characters.snapshot()
  still = {0.0, 0.0, 0.0}

  candidates =
    for dy <- 0..15 do
      {{x + 0.5, y + dy + 1.2 - body.eye_height, z + 0.5}, still, body.radius, body.height}
    end

  {:ok, contacts} = Collision.sweep(candidates)
  stood = Enum.any?(contacts, &Contact.clear?(Contact.new(&1, still)))

  if not stood, do: raise("#{name}: no room for a player at #{x}, #{y}, #{z}")

  shares = Enum.zip(biomes, Native.air_at(resource, {x, y, z}))
  share = Enum.sum(for {%{realm: ^realm}, share} <- shares, do: share)
  if share < 0.9, do: raise("#{name}: only #{share} of the air is that of the realm #{realm}")

  [cx, cy, cz] = Enum.map([x, y, z], &Integer.floor_div(&1, 16))
  keys = for dx <- -2..2, dy <- -1..1, dz <- -2..2, do: {cx + dx, cy + dy, cz + dz}

  near =
    for {_, data} <- keys |> Enum.chunk_every(16) |> Enum.flat_map(&World.get_chunks/1),
        <<id::little-16 <- ChunkData.full(data)>>,
        uniq: true,
        do: id

  for block <- wanted, Map.fetch!(blocks, "wyram:" <> block) not in near do
    raise "#{name}: no #{block} near #{x}, #{y}, #{z}"
  end

  IO.puts("Visited the #{name}")
end

placeable = PluginManager.placeable()
icons = PluginManager.block_icons()
families = Enum.filter(biomes, &(&1.realm == :surface))

# This is the order the native generator expects in each local palette.
palettes = [
  boughlands: ~w(woven_bough fork_humus basket_moss sun_orchid fallfruit tree_fern),
  grasslands: ~w(prairie_loam prairie_loam_grass dry_grass red_poppy blue_flax rainkeeper_leaf),
  needlewoods: ~w(needle_litter snow_crust fireweed bell_cone charred_wood peat),
  riverlands: ~w(flood_silt flood_silt_grass river_gravel quartz_sand red_osier river_mint),
  sinklands: ~w(chalk limestone_gravel flowstone spring_moss birds_nest_fern tree_fern),
  wetlands: ~w(peat flood_silt fen_mat cane marsh_marigold cottongrass),
  woodland: []
]

true = Enum.map(families, & &1.grove.profile) == Keyword.keys(palettes)

true = length(game.weather) == length(biomes)
true = length(game.air) == length(biomes)
7 = length(Enum.uniq_by(families, & &1.climate))
7 = length(Enum.uniq_by(families, & &1.weather))

# The route samples a place with clear footing and identifiable local materials
# in each family. The native column, the weather table and the catalog must agree.
route = [
  needlewoods: {{672, 12, 672}, ~w(black_spruce_log amber_larch_log needle_litter reed)},
  wetlands: {{576, 4, 1440}, ~w(fen_mat peat flood_silt water)},
  riverlands: {{594, 2, 1728}, ~w(flood_silt river_mint water)},
  woodland:
    {{1152, 81, 1728}, ~w(mantle_oak_root mantle_oak_log mantle_oak_leaves red_clay_grass)},
  boughlands:
    {{288, 54, 2304},
     ~w(ladder_fig_log drop_pear_log tree_fern basket_moss sun_orchid woven_bough fork_humus)},
  sinklands: {{2304, 37, 2592}, ~w(well_fig_log birds_nest_fern tree_fern)},
  grasslands: {{-2016, 26, -5184}, ~w(prairie_loam prairie_loam_grass dry_grass)}
]

places = for {_, {{x, _, z}, _}} <- route, do: {x, z}
{:ok, columns} = Native.sample_world(resource, places)
true = Enum.sort(Keyword.keys(route)) == Keyword.keys(palettes)

for {{profile, {{_, y, _} = at, wanted}}, column} <- Enum.zip(route, columns) do
  index = column.land
  biome = Enum.fetch!(biomes, index)
  true = column.height == y - 1
  true = biome.id == "wyram:#{profile}" and biome.grove.profile == profile
  true = Enum.at(game.weather, index) == Map.from_struct(biome.weather)
  true = Enum.at(game.air, index).haze == biome.air.haze
  true = Ref.canonical_id(biome.water) == "wyram:water"
  true = Enum.map(biome.grove.local, & &1.local_id) == palettes[profile]

  case profile do
    :woodland -> :ok
    :boughlands -> [%{salt: 516}] = biome.structures
    _ -> [] = biome.structures
  end

  for ref <- biome.grove.local do
    name = Ref.canonical_id(ref)
    id = Map.fetch!(blocks, name)
    ^id = Map.fetch!(placeable, name)
    true = Map.has_key?(icons, id)
  end

  shares = Native.air_at(resource, at)
  true = length(shares) == length(biomes)
  true = abs(Enum.sum(shares) - 1) < 1.0e-9
  true = Enum.at(shares, index) == Enum.max(shares)
  %{rain: rain, fog: fog, haze: haze} = Sky.at(at)
  true = rain >= 0 and rain <= 1 and fog >= 0 and fog <= 1 and haze > 0
  visit.(profile, :surface, at, wanted)
end

visit.(
  "former mesa",
  :surface,
  {800, 36, 835},
  ~w(forest_loam_grass forest_loam granite black_spruce_log black_spruce_leaves)
)

visit.(
  "Upper Pasture",
  :surface,
  {412, 94, 2366},
  ~w(woven_bough fork_humus forest_loam_grass white_birch_log sun_orchid)
)

visit.("riverbank remains", :surface, {854, 3, 1666}, ~w(bright_bone water))

visit.("crystal dark", :underworld, {863, -200, 1054}, ~w(dark_rock blue_crystal))
visit.("sealed cavern", :underworld, {863, -293, 1054}, ~w(dark_rock violet_vein))
visit.("hall with remains", :underworld, {2251, -492, -4153}, ~w(dark_rock bone))
visit.("kelp forest", :ocean, {850, -8, 462}, ~w(kelp#in_wyram:water))
visit.("islands", :skies, {168, 572, 560}, ~w(grass brook))

# The remains along the walk, one of each generation and both kinds of old trees.
visit.(
  "youngest colossus",
  :surface,
  {371, 33, 1056},
  ~w(bright_bone bright_bone_shaft bright_bone_slender bright_bone_tip)
)

visit.("colossus of the second generation", :surface, {1238, 38, -600}, ~w(bone))
visit.("piece of an old colossus", :surface, {-1727, 119, 416}, ~w(weathered_bone))

visit.(
  "coastal skeleton",
  :ocean,
  {-1277, -30, 2516},
  ~w(bright_bone bright_bone_shaft#in_wyram:water)
)

visit.(
  "trunk turned to stone",
  :surface,
  {-749, 90, 2691},
  ~w(petrified_broadmast_bark petrified_broadmast_wood red_clay_grass mantle_oak_leaves)
)

visit.(
  "hollow giant",
  :surface,
  {233, 12, 898},
  ~w(weathered_archwood archwood_root needle_litter)
)
