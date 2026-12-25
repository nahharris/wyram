alias Wyram.Engine.{Native, PluginManager, World, WorldGenerator}
alias Wyram.WorldGen.{Hall, Structure}

config = WorldGenerator.normalize(PluginManager.worldgen())
context = World.generation()
blocks = PluginManager.blocks()
bone = Map.fetch!(blocks, "wyram:bone")
false = Map.has_key?(blocks, "wyram:horn")

# Survey one generation at a time. All poses and breeds compete for its sites.
surveys =
  for {salt, distance, name, extent} <- [
        {500, 3000, "wyram:weathered_bone", 32_768},
        {501, 1300, "wyram:bone", 32_768},
        {502, 500, "wyram:bright_bone", 16_384}
      ],
      into: %{} do
    biomes =
      for biome <- config.biomes do
        %{biome | structures: Enum.filter(biome.structures, &(&1.salt == salt))}
      end

    wood = Enum.find(biomes, &(&1.id == "wyram:woodland"))
    desert = Enum.find(biomes, &(&1.id == "wyram:red_desert"))
    [%Structure{distance: ^distance, preference: 1.0} = remains] = desert.structures
    true = wood.structures == [%{remains | preference: 0.15}]

    # The same remains lie in every realm: most below the ground, strays in the sea, and
    # on islands only those that are small enough.
    [deep] = Enum.filter(biomes, &(&1.realm == :underworld))
    [%Structure{hall: %Hall{open: open, partly: partly}} = below] = deep.structures
    true = %{below | hall: nil} == remains and open + partly > 0.7 and open + partly < 1
    seas = Enum.filter(biomes, &(&1.realm == :ocean))

    true =
      length(seas) == 2 and Enum.all?(seas, &(&1.structures == [%{remains | preference: 0.03}]))

    [sky] = Enum.filter(biomes, &(&1.realm == :skies))
    true = sky.structures == if(salt == 502, do: [%{remains | preference: 0.5}], else: [])

    # Distances count for each realm on its own, so each is surveyed without the others.
    only = fn realm ->
      for biome <- biomes do
        if biome.realm == realm, do: biome, else: %{biome | structures: []}
      end
    end

    biomes = only.(:surface)
    wood = Enum.find(biomes, &(&1.id == "wyram:woodland"))
    desert = Enum.find(biomes, &(&1.id == "wyram:red_desert"))

    # Each breed gets the same number of equally likely slots as the grazer.
    per_breed = if salt == 501, do: 3, else: 4
    choices = Structure.choices(remains)
    true = length(Enum.uniq(choices)) == 3 * per_breed
    grazer = %{remains | alternatives: Enum.take(remains.alternatives, per_breed - 1)}
    true = Structure.reach(remains) == Structure.reach(grazer)

    # A wider slope sample could move a winner even with the same salt.
    original =
      for biome <- biomes do
        structures = for site <- biome.structures, do: %{grazer | preference: site.preference}
        %{biome | structures: structures}
      end

    {:ok, before} =
      WorldGenerator.compile(%{config | biomes: original}, context.seed, nil, blocks)

    true = Structure.reach(remains) <= 256
    true = if salt == 500, do: remains.wear > 0, else: remains.wear == 0
    id = Map.fetch!(blocks, name)
    {:ok, one} = WorldGenerator.compile(%{config | biomes: biomes}, context.seed, nil, blocks)

    anchors =
      for x <- -extent..(extent - 1)//16_384, z <- -extent..(extent - 1)//16_384, reduce: [] do
        acc ->
          {:ok, found} = Native.structure_anchors(one.resource, {x, z}, {x + 16_383, z + 16_383})

          {:ok, ^found} =
            Native.structure_anchors(before.resource, {x, z}, {x + 16_383, z + 16_383})

          found ++ acc
      end

    {:ok, sites} = Native.sample_world(one.resource, for({x, _, z} <- anchors, do: {x, z}))
    counts = Enum.frequencies_by(sites, &Enum.at(biomes, &1.land).id)
    true = Map.fetch!(counts, desert.id) > Map.fetch!(counts, wood.id)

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

        nearest =
          for {x, _, z} = p <- found, max(abs(x), abs(z)) < extent - 2 * distance do
            distances = for {a, _, b} = q <- found, p != q, do: (x - a) ** 2 + (z - b) ** 2
            :math.sqrt(Enum.min(distances, fn -> 0 end))
          end

        mean = if nearest == [], do: nil, else: round(Enum.sum(nearest) / length(nearest))
        IO.puts("#{name} in the #{realm}: #{length(found)} sites, mean #{inspect(mean)}")
        {realm, {length(found), mean}}
      end

    # Below the ground they lie as close together as the generation says. The sea and
    # the islands have a few strays, each further from the next.
    {below, apart} = elsewhere.underworld
    true = below > length(anchors) and abs(apart - distance) < distance / 10
    {sunk, far} = elsewhere.ocean
    true = sunk > 0 and sunk * 3 < below and far > distance
    {high, further} = elsewhere.skies

    true =
      if(salt == 502, do: high > 0 and high * 3 < below and further > distance, else: high == 0)

    # The full world actually places this material around the surveyed site.
    {x, y, z} = anchor = Enum.min_by(anchors, fn {x, _, z} -> x * x + z * z end)

    keys =
      for dy <- -3..5,
          do: {Integer.floor_div(x, 16), Integer.floor_div(y, 16) + dy, Integer.floor_div(z, 16)}

    true =
      Enum.any?(WorldGenerator.chunks(context, keys), fn {_, data} ->
        id in for <<block::little-16 <- data>>, do: block
      end)

    {salt, anchor}
  end

# Region streaming and direct generation in reverse order must produce the
# very same bones, even when a joint straddles a region boundary.
{ax, ay, az} = surveys[501]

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
