# The packaged game checks these sites in a new save and after reopening.
alias Wyram.Engine.{
  Atmosphere,
  LiquidFlow,
  Native,
  PluginManager,
  Sky,
  Weathering,
  World,
  WorldGenerator
}

"hydrology-survey" = System.fetch_env!("WYRAM_WORLD")
%{seed: 2026} = g = World.generation()
blocks = PluginManager.blocks()
ids = Weathering.palette(blocks)

at = fn g, p ->
  {:ok, [site]} = Native.sample_world(g.resource, [p])
  site
end

# Before any edit, the ford has a taper and the six-block outlet has
# a continuous falling column. The lower sources must remain sources.
water = ids.water
flow = fn level -> Map.fetch!(blocks, "wyram:water#flow_#{level}") end
falling = Map.fetch!(blocks, "wyram:water#falling")
^water = World.get_block(-1529, 24, 6648)

for distance <- 1..3 do
  expected = flow.(distance)
  ^expected = World.get_block(-1529, 24, 6648 + distance)
  ^water = World.get_block(-1529, 23, 6648 + distance)
end

lip = flow.(1)
^lip = World.get_block(-1496, 6, 6818)
for y <- 1..5, do: ^falling = World.get_block(-1496, y, 6818)
^water = World.get_block(-1496, 0, 6818)
^lip = World.get_block(-1496, 1, 6819)

# Compare the generated result with the same rule that wakes after an
# edit. Checking air as well as water catches a gap above a second drop.
liquids = PluginManager.liquids()

for {cx, cz, low, high} <- [{-1496, 6818, 0, 10}, {-1529, 6648, 22, 27}] do
  neighborhood =
    for x <- (cx - 12)..(cx + 12), z <- (cz - 8)..(cz + 12), y <- low..high, do: {x, y, z}

  cells =
    neighborhood
    |> Enum.chunk_every(1024)
    |> Enum.map(&World.get_blocks/1)
    |> Enum.reduce(%{}, &Map.merge/2)

  for x <- (cx - 11)..(cx + 11), z <- (cz - 7)..(cz + 11), y <- (low + 1)..(high - 1) do
    sides =
      for {a, b} <- [{x - 1, z}, {x + 1, z}, {x, z - 1}, {x, z + 1}] do
        {Map.fetch!(cells, {a, y, b}), Map.fetch!(cells, {a, y - 1, b})}
      end

    id = Map.fetch!(cells, {x, y, z})
    next = LiquidFlow.next(id, Map.fetch!(cells, {x, y + 1, z}), sides, liquids)
    if id != next, do: raise("unsettled river at #{inspect({x, y, z})}: #{id} becomes #{next}")
  end
end

# Each record must be backed by the requested block in a loaded region.
for {x, y, z, fact, name} <- [
      {-1607, 18, 6629, :trunk, "petrified_archwood_wood"},
      {-1588, 30, 6557, :marsh, "water"},
      {2543, 294, 24558, :glacier, "bubble_ice"},
      {-6356, 116, 6259, :closed, "water"},
      {-7217, -13, -4790, :aquifer, "water"},
      {19546, 78, 1544, :underground, "water"},
      {15610, 87, -4173, :fall, "water"},
      {-3402, 1, 14, :delta, "water"},
      {2346, 0, -4833, :estuary, "water"}
    ] do
  site = at.(g, {x, z})
  value = Map.fetch!(site.drainage, fact)

  true =
    case fact do
      :trunk ->
        {a, b} = value
        y in a..b

      :glacier ->
        value and site.height == y

      mode when mode in [:underground, :aquifer] ->
        value == y

      _ ->
        value and site.drainage.level == y
    end

  id = Map.fetch!(blocks, "wyram:" <> name)
  ^id = World.get_block(x, y, z)
  true = byte_size(Jason.encode!(Sky.packet({x, y + 2, z}))) < 8192
end

# Hold the climate, relief and drainage graph fixed. Without the resistant
# wood the gravel bed is wet and the present spillway is dry.
config = WorldGenerator.normalize(PluginManager.worldgen())

{:ok, bare} =
  WorldGenerator.compile(%{config | geology: Enum.take(config.geology, 145)}, g.seed, nil, blocks)

# Translating the sea datum moves both the river and the buried wood.
{:ok, raised} = WorldGenerator.compile(%{config | sea_level: 12}, g.seed, nil, blocks)
{21, 39} = at.(raised, {-1607, 6629}).drainage.trunk
42 = at.(raised, {-1588, 6557}).drainage.level

# Plate III.9 compares banks at ten-block intervals. Depth here counts water
# blocks down to the bed, independent of the viewing direction.
section = fn gen, z ->
  positions = for x <- -1680..-1500, do: {x, z}
  {:ok, columns} = Native.sample_world(gen.resource, positions)

  wet =
    for {{x, _}, c} <- Enum.zip(positions, columns), c.drainage.level, do: {x, c.drainage.depth}

  {left, _} = hd(wet)
  {right, _} = List.last(wet)
  true = length(wet) == right - left + 1
  {left, length(wet), Enum.max(Enum.map(wet, &elem(&1, 1)))}
end

{-1599, 55, 9} = section.(g, 6560)
{-1603, 13, 3} = section.(bare, 6560)
{-1530, 6, 1} = section.(g, 6650)
{-1578, 7, 3} = section.(bare, 6650)

former = {-1575, 6620}
bend = {-1525, 6620}
%{level: nil, abandoned: true} = at.(g, former).drainage
27 = at.(bare, former).drainage.level
25 = at.(g, bend).drainage.level
nil = at.(bare, bend).drainage.level

for p <- [{-1624, 6500}, {-1520, 6710}] do
  level = at.(g, p).drainage.level
  true = is_integer(level)
  ^level = at.(bare, p).drainage.level
end

# The sampled junction below the ford gathers a tributary. Only the
# marine outlet enters the Ocean. A water surface at 116 stays inland.
%{level: 30, supply: upstream, downstream: join} = at.(g, {-1588, 6557}).drainage
%{level: 20, supply: downstream, downstream: mouth} = at.(g, join).drainage
true = downstream > upstream
%{ocean: true, level: 0, downstream: nil} = at.(g, mouth).drainage
%{closed: true, ocean: false, downstream: nil} = at.(g, {-6356, 6259}).drainage

# Four sampling points around the same water must retain their palette
# values when the world lattice is viewed from the other side of the valley.
sample = fn eye ->
  packet = Sky.packet(eye)
  [a, b] = packet.weather_origin

  for z <- [6528, 6624], x <- [-1632, -1536] do
    i = (div(z - b, 96) + 12) * 32 + div(x - a, 96) + 12
    Enum.fetch!(packet.water_grid, :binary.at(packet.water_indices, i) - ?A)
  end
end

colors = sample.({-1588, 33, 6557})
^colors = sample.({-820, 100, 6557})
^colors = sample.({-2300, 100, 6557})

# Hold the air cold on a shallow shore, then warm. Check physical handles
# through the same stamped, region-owned write as a live sweep.
{x, y, z} = {-6356, 116, 6259}
source = ids.water
# Load both sides of the chunk boundary for the depth reading.
true = World.get_block(x, y - 5, z) != source
0 = World.get_block(x, y + 1, z)
w = Atmosphere.at(g, {x, y, z}, 480, nil)

steps = [
  {0, -18, ids.forming},
  {28, -18, ids.forming},
  {56, -18, ids.forming},
  {84, -18, ids.forming},
  {112, -18, ids.forming},
  {140, -18, ids.solid},
  {168, 12, ids.cracked},
  {196, 12, ids.cracked},
  {224, 12, 0}
]

for {second, degrees, expected} <- steps, reduce: %{} do
  memory ->
    contact = {{x, y, z}, %{w | ground_temperature: degrees}, false}
    {[reading], next} = Weathering.resolve([contact], ids, memory, second)
    true = reading.ice_crack == (second == 168)
    ^source = World.get_block(x, y, z)
    ^expected = World.get_block(x, y + 1, z)
    next
end

IO.puts(
  "Hydrology survey passed from buried wood to the shelf, including a controlled freeze and thaw"
)
