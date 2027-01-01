# The packaged game checks these sites in a new save and after reopening.
alias Wyram.Engine.{Atmosphere, Native, PluginManager, Sky, Weathering, World, WorldGenerator}

"hydrology-survey" = System.fetch_env!("WYRAM_WORLD")
%{seed: 2026} = g = World.generation()
blocks = PluginManager.blocks()
ids = Weathering.palette(blocks)

at = fn g, p ->
  {:ok, [site]} = Native.sample_world(g.resource, [p])
  site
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
    {[_], next} = Weathering.resolve([contact], ids, memory, second)
    ^source = World.get_block(x, y, z)
    ^expected = World.get_block(x, y + 1, z)
    next
end

IO.puts(
  "Hydrology survey passed from buried wood to the shelf, including a controlled freeze and thaw"
)
