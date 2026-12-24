alias Wyram.Engine.{Native, PluginManager, World, WorldGenerator}
alias Wyram.WorldGen.Structure

# The same population supplies all poses. Count neighbors in the interior so a
# skeleton just outside the survey isn't mistaken for a long stretch of empty land.
surface = Enum.filter(PluginManager.worldgen().biomes, &(&1.realm == :surface))
wood = Enum.find(surface, &(&1.id == "wyram:woodland"))
desert = Enum.find(surface, &(&1.id == "wyram:red_desert"))
[%Structure{salt: salt, distance: 1300, alternatives: [_, _], preference: 0.15}] = wood.structures

[%Structure{salt: ^salt, distance: 1300, alternatives: [_, _], preference: 1.0}] =
  desert.structures

bone = Map.fetch!(PluginManager.blocks(), "wyram:bone")
false = Map.has_key?(PluginManager.blocks(), "wyram:horn")

context = World.generation()

anchors =
  for i <- -2..1, j <- -2..1, reduce: [] do
    acc ->
      x = i * 16_384
      z = j * 16_384
      {:ok, found} = Native.structure_anchors(context.resource, {x, z}, {x + 16_383, z + 16_383})
      found ++ acc
  end

biomes = WorldGenerator.normalize(PluginManager.worldgen()).biomes
{:ok, sites} = Native.sample_world(context.resource, for({x, _, z} <- anchors, do: {x, z}))
counts = Enum.frequencies_by(sites, &Enum.at(biomes, &1.land).id)
IO.inspect(counts, label: "Sixpeak sites by biome")
true = Map.fetch!(counts, desert.id) > Map.fetch!(counts, wood.id)

nearest =
  for {x, _, z} = p <- anchors, max(abs(x), abs(z)) < 28_000 do
    distances = for {a, _, b} = q <- anchors, p != q, do: (x - a) ** 2 + (z - b) ** 2
    :math.sqrt(Enum.min(distances))
  end

mean = Enum.sum(nearest) / length(nearest)

IO.puts(
  "Sixpeak survey of #{length(nearest)} remains, mean nearest neighbor #{round(mean)} blocks"
)

true = length(nearest) > 500 and abs(mean - 1300) < 130

# Region streaming and direct generation in reverse order must produce the
# very same bones, even when a joint straddles a region boundary.
{ax, ay, az} = Enum.min_by(anchors, fn {x, _, z} -> x * x + z * z end)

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
