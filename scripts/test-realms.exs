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

# The older limestone is ten blocks lower across the fault. An undisturbed
# younger sandstone bed crosses its buried tip, including the middle.
for {z, profile, base, top} <- [{-1238, :riverlands, 33, 35}, {-1130, :woodland, 23, 27}] do
  {:ok, [column]} = Native.sample_world(resource, [{3743, z}])
  ^profile = Enum.at(biomes, column.land).grove.profile
  ^top = column.height

  for y <- base..top do
    true = World.get_block(3743, y, z) == blocks["wyram:limestone"]
  end

  limestone = World.get_block(3743, top, z)
  feet = [3743.5, top + 1.0, z + 1.5]

  player =
    Map.merge(Characters.snapshot(), %{
      id: "player",
      x: hd(feet),
      y: top + 2.2,
      z: List.last(feet),
      feet: feet,
      velocity: [0.0, 0.0, 0.0]
    })

  {:ok, _} = Wyram.Engine.PlayerEdit.request({3743, top, z}, 0, [player])
  0 = World.get_block(3743, top, z)
  {:ok, _} = Wyram.Engine.PlayerEdit.request({3743, top, z}, limestone, [player])
  ^limestone = World.get_block(3743, top, z)
end

# Follow the measured descent with the game's walking and collision rules.
alias Wyram.Character.{Input, State, Step}
[dwarf | _] = PluginManager.character_definitions()
start = State.new(%{dwarf | position: {3743.5, 36.0, -1237.5}})
walk = %{Input.idle() | forward: 1.0, yaw: :math.pi()}

finish =
  Enum.reduce_while(1..500, start, fn _, body ->
    {:ok, %{"player" => next}} = Step.advance([{"player", body, walk}], &Collision.sweep/1)
    false = next.unavailable
    :walk = next.mode
    if elem(next.position, 2) >= -1206.5, do: {:halt, next}, else: {:cont, next}
  end)

IO.inspect(finish.position, label: "Rift walk")
{_, fy, fz} = finish.position
true = fz >= -1206.5 and fy < 25.0

for z <- -1210..-1130 do
  true = World.get_block(3840, 42, z) == blocks["wyram:sandstone"]
end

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
rocks = PluginManager.worldgen().geology
148 = length(Enum.uniq(rocks))

~w(petrified_archwood_bark petrified_archwood_wood bubble_ice) =
  Enum.map(Enum.drop(rocks, 145), & &1.local_id)

# Check the boundaries of the palette sections used by the native and Wasm readers.
~w(granite sandstone white_quartzite rock_salt malachite clear_quartz slate_chips granite_gravel veiled_granite sky_slate) =
  for i <- [0, 33, 64, 88, 94, 102, 119, 127, 133, 144], do: Enum.at(rocks, i).local_id

for ref <- rocks do
  name = Ref.canonical_id(ref)
  id = Map.fetch!(blocks, name)
  ^id = Map.fetch!(placeable, name)
  true = Map.has_key?(icons, id)
end

families = Enum.filter(biomes, &(&1.realm == :surface))

# This is the order the native generator expects in each local palette.
palettes = [
  boughlands: ~w(woven_bough fork_humus basket_moss sun_orchid fallfruit tree_fern),
  chalice_fields: ~w(chalice_stem red_petal chalice_husk night_petal chalice_bud petal_fall),
  cloud_forests: ~w(basalt peat cloud_lichen wet_moss orchid_mat mist_thread),
  coasts: ~w(ice pumice moon_shell black_sand flood_silt chalk),
  firelands: ~w(basalt red_cinder black_sand steamstone ember_crust tree_fern),
  glass_reefs:
    ~w(pale_siltstone amber_sailglass green_sailglass frosted_sailglass glass_chips lee_broom),
  grasslands: ~w(prairie_loam prairie_loam_grass dry_grass red_poppy blue_flax rainkeeper_leaf),
  high_ranges: ~w(ridge_slate marble alpine_turf packed_snow moraine_gravel willow_carpet),
  icefields: ~w(packed_snow ice bubble_ice ash_ice moraine_gravel noon_ice),
  needlewoods: ~w(needle_litter snow_crust fireweed bell_cone charred_wood peat),
  rainforests: ~w(flood_silt flood_silt_grass tree_fern curtain_vine scarlet_palm_fruit sky_leaf),
  red_desert: ~w(dry_grass hook_scrub ochre ironstone ribbon_stone cactus),
  riverlands: ~w(flood_silt flood_silt_grass river_gravel quartz_sand red_osier river_mint),
  salt_basins: ~w(salt_crust rose_salt quartz_sand flood_silt salt_grass red_samphire),
  sinklands: ~w(chalk limestone_gravel flowstone spring_moss birds_nest_fern tree_fern),
  thornlands: ~w(sand sandstone_gravel hook_scrub candle_thorn dry_grass compass_briar),
  tundra: ~w(peat snow_crust frost_cotton crust_lichen willow_carpet sun_cup),
  wetlands: ~w(peat flood_silt fen_mat cane marsh_marigold cottongrass),
  winter_gardens: ~w(roof_ice steamstone winter_bloom ice_blossom spring_moss tree_fern),
  woodland: []
]

true = Enum.map(families, & &1.grove.profile) == Keyword.keys(palettes)

true = length(game.weather) == length(biomes)
true = length(game.air) == length(biomes)
20 = length(Enum.uniq_by(families, & &1.climate))
20 = length(Enum.uniq_by(families, & &1.weather))

# The route samples a place with clear footing and identifiable local materials
# in each family. The native column, the weather table and the catalog must agree.
route = [
  needlewoods: {{288, 58, 1440}, ~w(black_spruce_log flag_pine_log needle_litter fireweed)},
  tundra: {{1056, 52, 416}, ~w(crust_lichen heath_turf frost_cotton willow_carpet)},
  icefields: {{-5344, 122, 5792}, ~w(bubble_ice ice packed_snow ash_ice)},
  rainforests:
    {{-2272, 27, 5536}, ~w(wall_ceiba_log red_palm_log curtain_vine scarlet_palm_fruit)},
  thornlands:
    {{-2272, 155, -5728}, ~w(umbrella_tree_log bottle_tree_log candle_thorn hook_scrub)},
  red_desert: {{-3168, 68, -5344}, ~w(sand cactus ironstone sandstone_gravel)},
  salt_basins: {{5392, 23, 19716}, ~w(quartz_sand smoke_tamarisk_log salt_grass)},
  firelands: {{800, 27, 7328}, ~w(basalt black_sand red_cinder kilnwood_log)},
  high_ranges: {{-7776, 457, -96}, ~w(marble alpine_turf moraine_gravel packed_snow)},
  cloud_forests: {{1184, 163, 2848}, ~w(comb_yew_log crook_laurel_log cloud_lichen orchid_mat)},
  chalice_fields: {{4768, 121, -5216}, ~w(chalice_husk chalice_stem red_petal petal_fall)},
  glass_reefs: {{-96, 42, -6880}, ~w(frosted_sailglass green_sailglass glass_chips lee_broom)},
  winter_gardens: {{-1120, 84, -96}, ~w(roof_ice pane_plum_log winter_bloom spring_moss)},
  coasts: {{-2528, 6, -2528}, ~w(quartz_sand shell_sand flag_pine_log)},
  wetlands: {{608, 18, 1408}, ~w(fen_mat peat flood_silt water)},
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
  {710, 15, 835},
  ~w(heath_turf frozen_loam granite black_spruce_log black_spruce_leaves)
)

visit.(
  "Upper Pasture",
  :surface,
  {412, 94, 2366},
  ~w(woven_bough fork_humus forest_loam_grass white_birch_log sun_orchid)
)

visit.("riverbank remains", :surface, {3178, 10, 1705}, ~w(bright_bone water))

visit.("crystal dark", :underworld, {863, -200, 1054}, ~w(dark_rock blue_crystal))
visit.("sealed cavern", :underworld, {863, -293, 1054}, ~w(dark_rock violet_vein))
visit.("hall with remains", :underworld, {2251, -492, -4153}, ~w(dark_rock bone))
visit.("kelp forest", :ocean, {850, -8, 462}, ~w(kelp#in_wyram:water))
visit.("islands", :skies, {168, 572, 560}, ~w(grass brook))

# The remains along the walk, one of each generation and both kinds of old trees.
visit.(
  "youngest colossus",
  :surface,
  {-2590, 63, -1763},
  ~w(bright_bone bright_bone_shaft bright_bone_slender bright_bone_tip)
)

visit.("colossus of the second generation", :surface, {701, 59, 2113}, ~w(bone))
visit.("piece of an old colossus", :surface, {-1027, 14, -3126}, ~w(weathered_bone))

visit.(
  "coastal skeleton",
  :ocean,
  {-1277, -30, 2516},
  ~w(bright_bone bright_bone_shaft#in_wyram:water)
)

visit.(
  "trunk turned to stone",
  :surface,
  {-3105, 40, -3362},
  ~w(petrified_broadmast_bark petrified_broadmast_wood forest_loam_grass mantle_oak_leaves)
)

visit.(
  "hollow giant",
  :surface,
  {1771, 58, -397},
  ~w(weathered_archwood archwood_root needle_litter)
)
