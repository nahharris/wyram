# Pieces of old Crownbacks that lie alone. A plate must not look like a boulder, and one can
# count the claws of a digger. Checked in generated blocks, on whatever ground they lie.
alias Wyram.Engine.{ChunkData, Native, PluginManager, World, WorldGenerator}
alias Wyram.WorldGen.Structure

Code.require_file("legacy-surface.exs", __DIR__)

# This survey removes every grove to isolate the bones. Use the original terrain
# so removing the groves cannot also remove the shared sites in neighboring biomes.
config = Wyram.Test.LegacySurface.woodland(PluginManager.worldgen())
blocks = PluginManager.blocks()
bone = Map.fetch!(blocks, "wyram:weathered_bone")
seed = World.generation().seed
woodland = Enum.find(config.biomes, &(&1.id == "wyram:woodland"))
[old] = Enum.filter(woodland.structures, &(&1.salt == 500))
[_, _, thigh, sixpeak, _, claws, _, furrowhorn, _, joint, _, windcomb] = Structure.choices(old)

# None may reach further or stand higher than the thigh and the rib arches do. Every site
# of this generation is chosen by those two.
rise = fn parts ->
  Structure.segments(%{old | parts: parts})
  |> Enum.flat_map(fn {{_, a, _}, {_, b, _}, {r, s}, _} -> [a + r, b + s] end)
  |> Enum.max()
end

thighs = %{old | parts: thigh, alternatives: []}
true = Structure.reach(old) == Structure.reach(thighs)
true = abs(Structure.reach(old) - 252.061264) < 0.000001
true = Enum.all?([sixpeak, claws, furrowhorn, windcomb, joint], &(rise.(&1) < 155))

cells = for y <- 0..15, z <- 0..15, x <- 0..15, do: {x, y, z}

# The bones of some sites, at the smallest size, which wears the most.
sites = fn parts, count ->
  # Isolate the silhouette on gentle ground. The separate placement survey
  # includes the buried finds and the steep banks that conceal these gaps.
  one = %{
    old
    | parts: parts,
      alternatives: [],
      scale: {0.4, 0.4},
      distance: 600,
      burial: nil,
      sprout: nil,
      soil_cover: 0.0,
      max_slope: 0.25
  }

  biomes =
    for biome <- config.biomes do
      here = if biome.id == woodland.id, do: [one], else: []
      %{biome | features: [], grove: nil, structures: here}
    end

  {:ok, world} = WorldGenerator.compile(%{config | biomes: biomes}, seed, nil, blocks)
  {:ok, anchors} = Native.structure_anchors(world.resource, {-8000, -8000}, {8000, 8000})
  reach = ceil(Structure.reach(one) / 16)
  high = ceil(rise.(parts) * 0.4 / 16) + 1

  anchors
  |> Enum.take_every(max(1, div(length(anchors), count)))
  |> Enum.take(count)
  |> Task.async_stream(
    fn {ax, ay, az} ->
      [cx, cy, cz] = Enum.map([ax, ay, az], &Integer.floor_div(&1, 16))

      keys =
        for x <- -reach..reach, y <- -2..high, z <- -reach..reach, do: {cx + x, cy + y, cz + z}

      chunks =
        Map.new(WorldGenerator.chunks(world, keys), fn {k, d} -> {k, ChunkData.full(d)} end)

      boned = for {key, data} <- chunks, bone in for(<<id::little-16 <- data>>, do: id), do: key
      # The ground below a bone may lie in the next chunk.
      near = Enum.uniq(boned ++ for({x, y, z} <- boned, do: {x, y - 1, z}))

      filled =
        for {x, y, z} = key <- near,
            data = chunks[key],
            {{i, j, k}, <<id::little-16>>} <-
              Enum.zip(cells, for(<<b::binary-2 <- data>>, do: b)),
            id != 0,
            into: %{},
            do: {{x * 16 + i, y * 16 + j, z * 16 + k}, id}

      {{ax, ay, az}, filled}
    end,
    timeout: 60_000
  )
  |> Enum.map(&elem(&1, 1))
end

# Bones with at least three blocks of air right below them, and land below that.
open_below = fn filled ->
  for {{x, y, z} = at, ^bone} <- filled,
      not Map.has_key?(filled, {x, y - 1, z}),
      not Map.has_key?(filled, {x, y - 2, z}),
      not Map.has_key?(filled, {x, y - 3, z}),
      uniq: true,
      do: at |> Tuple.delete_at(1)
end

# Separate pieces of bone in one level slice, without crumbs.
pieces = fn filled, level ->
  slice = for {{x, y, z}, ^bone} <- filled, y == level, into: MapSet.new(), do: {x, z}

  fill = fn fill, rest, out ->
    case Enum.take(rest, 1) do
      [] ->
        out

      [at] ->
        grow = fn grow, edge, seen ->
          next =
            for {x, z} <- edge,
                {i, k} <- [{1, 0}, {-1, 0}, {0, 1}, {0, -1}],
                p = {x + i, z + k},
                MapSet.member?(rest, p) and not MapSet.member?(seen, p),
                uniq: true,
                do: p

          if next == [], do: seen, else: grow.(grow, next, MapSet.union(seen, MapSet.new(next)))
        end

        part = grow.(grow, [at], MapSet.new([at]))
        fill.(fill, MapSet.difference(rest, part), [MapSet.size(part) | out])
    end
  end

  fill.(fill, slice, []) |> Enum.count(&(&1 >= 12))
end

bones = fn filled -> for {at, ^bone} <- filled, do: at end

shields =
  for {name, parts} <- [sixpeak: sixpeak, furrowhorn: furrowhorn, windcomb: windcomb] do
    found = sites.(parts, 8)

    good =
      Enum.count(found, fn {{_, ground, _}, filled} ->
        at = bones.(filled)
        area = at |> Enum.uniq_by(&Tuple.delete_at(&1, 1)) |> length()
        air = length(open_below.(filled))
        {low, high} = at |> Enum.map(&elem(&1, 1)) |> Enum.min_max()
        # Open below a third of what one sees from above, with its corners in the ground.
        air * 3 >= area and low < ground - 1 and high - ground > ground - low
      end)

    IO.puts("lone #{name} shield: open below on #{good} of #{length(found)} sites")
    {good, length(found)}
  end

found = sites.(claws, 12)

counted =
  Enum.count(found, fn {{_, ground, _}, filled} ->
    area = filled |> bones.() |> Enum.uniq_by(&Tuple.delete_at(&1, 1)) |> length()
    # A bent toe can meet a level twice, so three toes make three pieces or more.
    levels = Enum.count((ground + 2)..(ground + 30), &(pieces.(filled, &1) >= 3))
    levels >= 4 and length(open_below.(filled)) * 4 >= area
  end)

IO.puts("lone claws: three toes above ground on #{counted} of #{length(found)} sites")
true = Enum.all?(shields, fn {good, all} -> all == 8 and good * 4 >= all * 3 end)
true = length(found) == 12 and counted * 4 >= length(found) * 3

# The Needlewoods gravel cap on one claw runs across a vertical chunk seam.
2026 = seed

for {x, y, z, layers} <- [
      {-1776, 111, 453, ~w(weathered_bone granite_gravel granite_gravel_grass mantle_oak_leaves)},
      {-1740, 115, 463, ~w(weathered_bone granite_gravel granite_gravel_grass mantle_oak_leaves)}
    ] do
  for {name, dy} <- Enum.with_index(layers) do
    true = World.get_block(x, y + dy, z) == Map.fetch!(blocks, "wyram:" <> name)
  end
end
