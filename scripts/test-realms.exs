# Visits every realm of the real game along the route in docs/world-generation.md. Works in
# the packaged engine too, and fails if a realm or what makes it a place of its own is missing.
alias Wyram.Character.Contact

alias Wyram.Engine.{
  Characters,
  ChunkData,
  Collision,
  Native,
  PluginManager,
  World,
  WorldGenerator
}

2026 = PluginManager.world().metadata.seed
%{resource: resource} = World.generation()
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

visit.(
  "woodland",
  :surface,
  {672, 12, 672},
  ~w(forest_loam_grass red_clay_grass mantle_oak_log mantle_oak_leaves mantle_oak_root reed)
)

visit.(
  "former mesa",
  :surface,
  {800, 36, 835},
  ~w(forest_loam_grass forest_loam granite mantle_oak_log seam_elm_leaves)
)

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
  ~w(petrified_broadmast_bark petrified_broadmast_wood forest_loam_grass mantle_oak_leaves)
)

visit.("hollow giant", :surface, {233, 12, 898}, ~w(weathered_archwood rain_comb))
