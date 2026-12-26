alias Wyram.Engine.{ChunkData, Native, PluginManager, World, WorldGenerator}
alias Wyram.Test.LegacySurface
alias Wyram.WorldGen.{Hall, Structure}

Code.require_file("legacy-surface.exs", __DIR__)

config = WorldGenerator.normalize(PluginManager.worldgen())
context = World.generation()
blocks = PluginManager.blocks()
bone = Map.fetch!(blocks, "wyram:bone")
false = Map.has_key?(blocks, "wyram:horn")

# Keep all other populations in both worlds for the exposure survey.
previous = %{config | biomes: Enum.map(config.biomes, &LegacySurface.earlier_burial/1)}
{:ok, previous_world} = WorldGenerator.compile(previous, context.seed, nil, blocks)

# An exposed site has bone above the local ground with air directly over it.
# Sample only the anchor's 16 by 16 footprint and five vertical chunks.
exposed = fn world, sample, id ->
  bone = <<id::little-16>>

  for {x, y, z} = site <- sample, reduce: MapSet.new() do
    seen ->
      [cx, cy, cz] = Enum.map([x, y, z], &Integer.floor_div(&1, 16))
      places = for dz <- 0..15, dx <- 0..15, do: {cx * 16 + dx, cz * 16 + dz}
      {:ok, columns} = Native.sample_world(world.resource, places)
      heights = List.to_tuple(Enum.map(columns, & &1.height))
      keys = for dy <- -1..3, do: {cx, cy + dy, cz}

      stack =
        for {_, data} <- WorldGenerator.chunks(world, keys), into: <<>>, do: ChunkData.full(data)

      # Two bytes per block. One layer spans 256 columns, including across chunk seams.
      exposed? =
        Enum.any?(0..(div(byte_size(stack), 2) - 256 - 1), fn i ->
          binary_part(stack, i * 2, 2) == bone and
            (cy - 1) * 16 + div(i, 256) > elem(heights, rem(i, 256)) and
            binary_part(stack, (i + 256) * 2, 2) == <<0, 0>>
        end)

      if exposed?, do: MapSet.put(seen, site), else: seen
  end
end

# Survey one generation at a time. All poses and breeds compete for its sites.
surveys =
  for {salt, distance, stray_distance, name, extent} <- [
        {500, 1700, 3000, "wyram:weathered_bone", 81_920},
        {501, 850, 1300, "wyram:bone", 32_768},
        {502, 500, 500, "wyram:bright_bone", 16_384}
      ],
      into: %{} do
    biomes =
      for biome <- config.biomes do
        %{biome | structures: Enum.filter(biome.structures, &(&1.salt == salt))}
      end

    wood = Enum.find(biomes, &(&1.id == "wyram:woodland"))
    [%Structure{distance: ^distance, preference: 0.30} = remains] = wood.structures
    bare = %{remains | distance: stray_distance, soil_cover: 0.0, sprout: nil}
    true = remains.soil_cover == %{500 => 0.56, 501 => 0.37, 502 => 0.0}[salt]

    if salt == 502 do
      true = is_nil(remains.sprout)
    else
      "mantle_oak_leaves" = remains.sprout.local_id
    end

    # The same breeds have strays in other realms. A hall or an island has
    # its own floor. Only the sea has water around the finer young bones.
    true = remains.burial == %{500 => {0.30, 14}, 501 => {0.27, 7}, 502 => {0.23, 3}}[salt]
    [deep] = Enum.filter(biomes, &(&1.realm == :underworld))
    [%Structure{hall: %Hall{open: open, partly: partly}} = below] = deep.structures
    true = below == %{bare | hall: below.hall, preference: 0.005, burial: nil}
    true = open > 0 and partly > 0 and open + partly < 0.5
    seas = Enum.filter(biomes, &(&1.realm == :ocean))

    [first, second] = seas
    [sunk] = first.structures
    true = sunk.distance == stray_distance
    true = first.structures == second.structures
    true = sunk.burial == %{500 => {0.72, 14}, 501 => {0.66, 7}, 502 => {0.60, 3}}[salt]
    [former] = LegacySurface.earlier_burial(wood).structures
    true = sunk.burial == former.burial and sunk.preference == 0.04
    true = Structure.reach(sunk) == Structure.reach(remains)
    {least, most} = sunk.water_depth

    [sky] = Enum.filter(biomes, &(&1.realm == :skies))

    true =
      sky.structures ==
        if(salt == 502, do: [%{remains | preference: 0.15, burial: nil}], else: [])

    # Distances count for each realm on its own, so each is surveyed without the others.
    only = fn realm ->
      for biome <- biomes do
        if biome.realm == realm, do: biome, else: %{biome | structures: []}
      end
    end

    biomes = only.(:surface)

    # Each breed gets the same number of equally likely slots as the grazer.
    per_breed = if salt == 501, do: 3, else: 4
    choices = Structure.choices(remains)
    true = length(Enum.uniq(choices)) == 3 * per_breed
    grazer = %{remains | alternatives: Enum.take(remains.alternatives, per_breed - 1)}
    true = Structure.reach(remains) == Structure.reach(grazer)

    # A wider slope sample could move a winner even with the same salt.
    original =
      for biome <- biomes do
        structures = for site <- biome.structures, do: %{site | alternatives: grazer.alternatives}
        %{biome | structures: structures}
      end

    {:ok, before} =
      WorldGenerator.compile(%{config | biomes: original}, context.seed, nil, blocks)

    true = Structure.reach(remains) <= 256
    true = remains.wear == %{500 => 1.0, 501 => 0.32, 502 => 0.0}[salt]
    id = Map.fetch!(blocks, name)
    {:ok, one} = WorldGenerator.compile(%{config | biomes: biomes}, context.seed, nil, blocks)

    earlier = Enum.map(biomes, &LegacySurface.earlier_burial/1)
    {:ok, old} = WorldGenerator.compile(%{config | biomes: earlier}, context.seed, nil, blocks)

    anchors =
      for x <- -extent..(extent - 1)//16_384, z <- -extent..(extent - 1)//16_384, reduce: [] do
        acc ->
          {:ok, found} = Native.structure_anchors(one.resource, {x, z}, {x + 16_383, z + 16_383})

          {:ok, ^found} =
            Native.structure_anchors(before.resource, {x, z}, {x + 16_383, z + 16_383})

          {:ok, ^found} = Native.structure_anchors(old.resource, {x, z}, {x + 16_383, z + 16_383})
          found ++ acc
      end

    # The denser G1 grid spans more than one field sample batch in this survey.
    sites =
      anchors
      |> Enum.chunk_every(4096)
      |> Enum.flat_map(fn batch ->
        {:ok, columns} = Native.sample_world(one.resource, for({x, _, z} <- batch, do: {x, z}))
        columns
      end)

    counts = Enum.frequencies_by(sites, &Enum.at(biomes, &1.land).id)
    # One shared population reaches all twenty families, without ocean sites.
    surface = for b <- biomes, b.realm == :surface, do: b.id
    true = Enum.sort(Map.keys(counts)) == Enum.sort(surface)

    # Spread four probes across each family. Only burial differs between these worlds.
    sample =
      Enum.zip(anchors, sites)
      |> Enum.group_by(fn {_, column} -> column.land end, &elem(&1, 0))
      |> Enum.flat_map(fn {_, group} ->
        group |> Enum.take_every(div(length(group), 4)) |> Enum.take(4)
      end)

    80 = length(sample)
    was = exposed.(previous_world, sample, id)
    now = exposed.(context, sample, id)
    IO.puts("#{name} exposed at #{MapSet.size(was)} -> #{MapSet.size(now)} of 80 sampled sites")
    true = MapSet.subset?(was, now) and MapSet.size(now) > MapSet.size(was)

    # Count interior neighbors so a find just outside the survey isn't missed.
    nearest =
      for {x, _, z} = p <- anchors, max(abs(x), abs(z)) < extent - 2 * distance do
        distances = for {a, _, b} = q <- anchors, p != q, do: (x - a) ** 2 + (z - b) ** 2
        :math.sqrt(Enum.min(distances))
      end

    mean = Enum.sum(nearest) / length(nearest)
    IO.puts("#{name}: #{inspect(counts)}, #{length(nearest)} interior sites, mean #{round(mean)}")
    true = length(nearest) > if(salt == 500, do: 100, else: 500)
    true = abs(mean - distance) < distance / 10

    elsewhere =
      for realm <- [:underworld, :ocean, :skies], into: %{} do
        {:ok, one} =
          WorldGenerator.compile(%{config | biomes: only.(realm)}, context.seed, nil, blocks)

        found =
          for x <- -extent..(extent - 1)//16_384, z <- -extent..(extent - 1)//16_384 do
            {:ok, found} =
              Native.structure_anchors(one.resource, {x, z}, {x + 16_383, z + 16_383})

            found
          end

        found = List.flatten(found)

        if realm == :ocean do
          {:ok, beds} = Native.sample_world(one.resource, for({x, _, z} <- found, do: {x, z}))
          true = Enum.all?(beds, &((config.sea_level - &1.height) in least..most))
        end

        nearest =
          for {x, _, z} = p <- found, max(abs(x), abs(z)) < extent - 2 * stray_distance do
            distances = for {a, _, b} = q <- found, p != q, do: (x - a) ** 2 + (z - b) ** 2
            :math.sqrt(Enum.min(distances, fn -> 0 end))
          end

        mean = if nearest == [], do: nil, else: round(Enum.sum(nearest) / length(nearest))
        IO.puts("#{name} in the #{realm}: #{length(found)} sites, mean #{inspect(mean)}")
        {realm, {length(found), mean}}
      end

    # Count the actual winners after all 32 tries per square. The surface
    # must have more Crownbacks than the other three realms combined.
    {below, apart} = elsewhere.underworld
    {at_sea, far} = elsewhere.ocean
    {high, further} = elsewhere.skies
    true = below > 0 and apart > stray_distance and at_sea > 0 and far > stray_distance
    true = if(salt == 502, do: high > 0 and further > distance, else: high == 0)
    true = length(anchors) > below + at_sea + high

    # The full world actually places this material around the surveyed site.
    {x, y, z} = Enum.min_by(anchors, fn {x, _, z} -> x * x + z * z end)

    keys =
      for dx <- -2..2,
          dz <- -2..2,
          dy <- -4..5,
          do:
            {Integer.floor_div(x, 16) + dx, Integer.floor_div(y, 16) + dy,
             Integer.floor_div(z, 16) + dz}

    true =
      Enum.any?(WorldGenerator.chunks(context, keys), fn {_, data} ->
        id in for <<block::little-16 <- data>>, do: block
      end)

    {salt, anchors}
  end

# Region streaming and direct generation in reverse order must produce the
# very same bones. This exposed G2 spans six regions on seed 2026.
{ax, ay, az} = joint = {711, 32, 2086}
true = joint in surveys[501]

keys =
  for x <- -12..12, z <- -12..12, y <- -1..5 do
    {Integer.floor_div(ax, 16) + x, Integer.floor_div(ay, 16) + y, Integer.floor_div(az, 16) + z}
  end

chunks = keys |> Enum.chunk_every(256) |> Enum.flat_map(&World.get_chunks/1)

found =
  Map.new(
    Enum.filter(chunks, fn {_, data} ->
      bone in for <<id::little-16 <- data>>, do: id
    end)
  )

regions =
  found
  |> Map.keys()
  |> Enum.uniq_by(fn {x, _, z} -> {Integer.floor_div(x, 4), Integer.floor_div(z, 4)} end)

true = length(regions) >= 4

reverse =
  chunks |> Enum.map(&elem(&1, 0)) |> Enum.reverse() |> Enum.filter(&Map.has_key?(found, &1))

^found = WorldGenerator.chunks(context, reverse) |> Map.new()

{cx, cy, cz} = key = hd(regions)
blocks = for <<id::little-16 <- found[key]>>, do: id
at = Enum.find_index(blocks, &(&1 == bone))
{x, y, z} = {cx * 16 + rem(at, 16), cy * 16 + div(at, 256), cz * 16 + rem(div(at, 16), 16)}
^bone = World.get_block(x, y, z)
{:ok, _} = World.set_block(x, y, z, 0)
0 = World.get_block(x, y, z)
{:ok, _} = World.set_block(x, y, z, bone)
^bone = World.get_block(x, y, z)
