# Visits every realm of the real game along the route in docs/world-generation.md. Works in
# the packaged engine too, and fails if a realm or what makes it a place of its own is missing.
alias Wyram.Engine.{ChunkData, Characters, Native, PluginManager, World, WorldGenerator}

2026 = PluginManager.world().metadata.seed
%{resource: resource} = World.generation()
biomes = WorldGenerator.normalize(PluginManager.worldgen()).biomes
blocks = PluginManager.blocks()

# The player stands at a place, in the air of its realm, with the blocks of its biome around.
visit = fn name, realm, {x, y, z}, wanted ->
  # Plants may stand there, so look for the first free place above.
  stood =
    Enum.any?(0..15, &(Characters.teleport(x + 0.5, y + &1 + 1.2, z + 0.5, 0.0, 0.0) == :ok))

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

visit.("woodland", :surface, {672, 12, 672}, ~w(grass wood leaves root))
visit.("desert", :surface, {900, 40, 860}, ~w(sand cactus ochre))
visit.("crystal dark", :underworld, {863, -200, 1054}, ~w(dark_rock blue_crystal))
visit.("sealed cavern", :underworld, {863, -293, 1054}, ~w(dark_rock violet_vein))
visit.("hall with remains", :underworld, {560, -481, -240}, ~w(dark_rock bone))
visit.("kelp forest", :ocean, {850, -8, 462}, ~w(kelp#in_wyram:water))
visit.("islands", :skies, {168, 572, 560}, ~w(grass brook))

# The remains along the walk, one of each generation and both kinds of old trees.
visit.("youngest colossus", :surface, {371, 33, 1056}, ~w(bright_bone))
visit.("colossus of the second generation", :surface, {760, 48, 840}, ~w(bone))
visit.("piece of an old colossus", :surface, {-1521, 88, -760}, ~w(weathered_bone))
visit.("trunk turned to stone", :surface, {-842, 27, -2470}, ~w(petrified_bark petrified_wood))
visit.("hollow giant", :surface, {1536, 53, -200}, ~w(dead_wood))
