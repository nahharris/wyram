# The break of every standing trunk in every site, and the order of its layers.
# This needs only the plugin API and the builder, so the proof audit runs it
# against the same code as the Windows suite. Runs.lean has the general rules
# that these numbers are put into.
alias Wyram.StoneTrunks
alias Wyram.WorldGen.Structure

[trunks] = StoneTrunks.woodland()
{smallest, largest} = trunks.scale
recipes = StoneTrunks.recipes()
sites = for parts <- Structure.choices(trunks), do: Structure.segments(%{trunks | parts: parts})
true = length(sites) == 10 and length(recipes) == 10

# The bark, the pale wood, the rings and the heart of each species, and the
# species of each site. The audit loads no blocks, so these are only names.
stones = %{
  archwood: [
    Wyram.Blocks.PetrifiedArchwoodBark,
    Wyram.Blocks.PetrifiedArchwoodWood,
    Wyram.Blocks.PetrifiedRing,
    Wyram.Blocks.PetrifiedArchwoodHeart
  ],
  wellheart: [
    Wyram.Blocks.PetrifiedWellheartBark,
    Wyram.Blocks.PetrifiedWellheartWood,
    Wyram.Blocks.PetrifiedRing,
    Wyram.Blocks.PetrifiedWellheartHeart
  ],
  broadmast: [
    Wyram.Blocks.PetrifiedBroadmastBark,
    Wyram.Blocks.PetrifiedBroadmastWood,
    Wyram.Blocks.PetrifiedRing,
    Wyram.Blocks.PetrifiedHeart
  ]
}

species =
  ~w(archwood wellheart broadmast archwood wellheart wellheart broadmast archwood broadmast archwood)a

true = length(species) == length(sites)
true = trunks.follow_ground and trunks.wear >= 0 and trunks.wear <= 1

# Distant terrain draws a solid part at least half the diagonal of a cell in
# radius. This content check covers the first four rings, through 16 blocks.
# A cut is never drawn wider. Ring five can hide a narrower break.
widened = 16 * :math.sqrt(0.5)
# The ground below the top of a leaning trunk may lie this far below the
# ground at its foot. An upright trunk moves as a whole.
drop = 32

# How far from its top a layer is drawn, at the height of that top or above.
# `side` and `rise` are the width and the height of its axis.
need = fn {low, high}, side, rise, scale ->
  true = low >= high and high > 0
  drawn = fn radius -> max(radius * scale, widened) end

  if side == 0 do
    # Above the top of an upright axis, the top is its nearest point.
    true = rise > 0
    drawn.(high)
  else
    {side, rise} = {side * scale, rise * scale - drop}
    true = rise > 0
    long = :math.sqrt(side * side + rise * rise)
    # A place that is no lower than the top and at most the radius away from
    # the axis lies beside its uppermost part: this share of it at most.
    back = drawn.(low) * side / (rise * long)
    true = back < 1
    drawn.(high + (low - high) * back) * :math.sqrt(1 + side * side / (rise * rise))
  end
end

results =
  for {site, recipe, kind} <- Enum.zip([sites, recipes, species]) do
    indexed = Enum.with_index(site)
    [bark, wood, ring, heart] = stone = Map.fetch!(stones, kind)

    # Every piece of a site, also its slabs and chips, is of its one species.
    found = for {_, _, _, block} <- site, block != nil, uniq: true, do: block
    true = Enum.sort(found) == Enum.sort(stone)

    standing =
      indexed
      |> Enum.filter(fn {{_, _, _, block}, _} -> block end)
      |> Enum.group_by(fn {{from, to, _, _}, _} -> {from, to} end)
      |> Enum.filter(fn {{{_, low, _}, {_, high, _}}, _} -> high - low >= 12 end)

    # Every trunk that stands, also the stump of a fallen one.
    true = length(standing) == Enum.count(recipe, &(elem(&1, 0) in [:standing, :beside, :fallen]))

    for {{{fx, fy, fz}, {tx, ty, tz} = top}, layers} <- standing do
      true = Enum.all?([fx, fy, fz, tx, ty, tz], &is_integer/1)
      blocks = for {{_, _, _, block}, _} <- layers, do: block
      true = hd(blocks) == bark
      true = List.last(blocks) == heart
      true = Enum.all?(Enum.slice(blocks, 1..-2//1), &(&1 in [wood, ring]))

      # One cut begins at the top of the trunk and tapers to nothing below it.
      [{{^top, {bx, by, bz}, {wide, narrow}, nil}, at}] =
        Enum.filter(indexed, fn {{from, _, _, block}, _} -> from == top and block == nil end)

      # Both ends lie in one column. One ground height moves both, so the
      # face stays level and looks up on any slope.
      true = bx === tx and bz === tz and by < ty and ty - by < 0.02 and narrow == 0
      # It comes after every layer of the trunk.
      true = at > Enum.max(for {_, index} <- layers, do: index)

      side = :math.sqrt((tx - fx) ** 2 + (tz - fz) ** 2)

      # It reaches around the rounded end of every layer, at every size and
      # however wide the first four rings draw that layer.
      spare =
        for {{_, _, radius, _}, _} <- layers, scale <- [smallest, largest] do
          wide * scale - need.(radius, side, ty - fy, scale)
        end

      true = Enum.min(spare) > 0.05

      # The layers lie inside one another at both ends of the trunk.
      steps =
        for [{{_, _, {a, b}, _}, i}, {{_, _, {c, d}, _}, j}] <-
              Enum.chunk_every(layers, 2, 1, :discard) do
          true = i < j
          min(a - c, b - d)
        end

      true = Enum.min(steps) > 0
      {if(side == 0, do: :upright, else: :leaning), Enum.min(spare), Enum.min(steps) * smallest}
    end
  end
  |> List.flatten()

counts = Enum.frequencies_by(results, &elem(&1, 0))
spare = results |> Enum.map(&elem(&1, 1)) |> Enum.min() |> Float.round(3)
step = results |> Enum.map(&elem(&1, 2)) |> Enum.min() |> Float.round(3)

IO.puts(
  "stone trunk breaks: #{counts.upright} upright and #{counts.leaning} leaning in #{length(sites)} sites, " <>
    "least spare reach #{spare}, thinnest layer #{step}"
)

true = counts.upright == 31 and counts.leaning == 2
