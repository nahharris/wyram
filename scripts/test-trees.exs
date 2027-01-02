alias Wyram.Engine.{Collision, PluginManager, World, WorldGenerator}

Code.require_file("legacy-surface.exs", __DIR__)

blocks = PluginManager.blocks()
root = Map.fetch!(blocks, "wyram:mantle_oak_root")
branch = Map.fetch!(blocks, "wyram:mantle_oak_branch")
rules = PluginManager.collision().connecting

# The original Woodland still uses the same two blocks for generation and building.
config = Wyram.Test.LegacySurface.woodland(PluginManager.worldgen())
{:ok, forest} = WorldGenerator.compile(config, World.generation().seed, nil, blocks)
keys = for x <- 43..45, z <- 62..64, y <- 4..6, do: {x, y, z}
chunks = WorldGenerator.chunks(forest, keys)

ids =
  for {_, data} <- chunks,
      <<id::little-16 <- data>>,
      id in [root, branch],
      into: MapSet.new(),
      do: id

true = ids == MapSet.new([root, branch])

# In water or lava, a root or a branch holds the same blocks and is held like in air.
variants = fn thin -> [thin | Enum.map(~w(water lava), &"#{thin}#in_wyram:#{&1}")] end
fine = Enum.flat_map(~w(bright_bone_shaft bright_bone_slender bright_bone_tip), variants)

trees =
  ~w(mantle_oak white_birch copper_hazel flag_alder red_willow wing_maple seam_elm archwood
     wellheart broadmast umbrella_tree black_spruce amber_larch flag_pine knee_cypress
     well_fig ladder_fig drop_pear arch_mangrove bottle_tree comb_yew crook_laurel dwarf_willow
     gold_poplar kilnwood lid_myrtle pane_plum red_palm rope_juniper skirt_tupelo smoke_tamarisk wall_ceiba)

parts_for = fn part -> for tree <- trees, do: tree <> "_" <> part end

timber =
  ~w(wood dead_wood lantern_bark weathered_archwood weathered_wellheart weathered_broadmast
       woven_bough charred_wood) ++
    parts_for.("log") ++ parts_for.("bark")

ground =
  ~w(grass dirt forest_loam sand shell_sand silt stone granite bone bright_bone weathered_bone
            forest_loam_grass sandy_loam sandy_loam_grass red_clay red_clay_grass granite_gravel
            granite_gravel_grass woodland_turf cobbles slate limestone sandstone prairie_loam
            prairie_loam_grass peat flood_silt flood_silt_grass river_gravel quartz_sand
            fen_mat chalk limestone_gravel flowstone fork_humus alpine_turf basalt black_sand
            ember_crust frozen_loam heath_turf marble moraine_gravel packed_snow pale_siltstone
            pumice red_cinder ribbon_stone ridge_slate rose_salt salt_crust sandstone_gravel steamstone)

# The new collectible beds carry the same soil tag as the existing natural rocks.
# Old ironstone, petrified wood and glacier ice have no root sockets.
rocks =
  Enum.map(PluginManager.worldgen().geology, & &1.local_id) --
    ~w(ironstone petrified_archwood_bark petrified_archwood_wood bubble_ice)

ground = Enum.uniq(ground ++ rocks)

for {parts, names} <- [
      {["root" | parts_for.("root")], timber ++ ground ++ variants.("wet_mud") ++ fine},
      {["branch" | parts_for.("branch")], timber ++ ["leaves" | parts_for.("leaves")]}
    ] do
  states = Enum.flat_map(parts, variants)
  expected = Enum.sort(Enum.map(states ++ names, &Map.fetch!(blocks, "wyram:" <> &1)))

  for state <- states do
    {_, 4, holds} = List.keyfind(rules, Map.fetch!(blocks, "wyram:" <> state), 0)
    true = Enum.sort(holds) == expected
  end
end

# A young skeleton keeps its taper and its joints when flooded.
for {part, width} <- [{"shaft", 6}, {"slender", 4}, {"tip", 2}],
    state <- variants.("bright_bone_" <> part) do
  {_, ^width, holds} = List.keyfind(rules, Map.fetch!(blocks, "wyram:" <> state), 0)

  for other <- ~w(bright_bone bone weathered_bone dirt sand) ++ fine do
    true = Map.fetch!(blocks, "wyram:" <> other) in holds
  end
end

# The dwarf's left edge passes at 7/8, inside the cell but clear of the root.
# Build across a chunk boundary, then walk between the roots and land on a branch.
for x <- 14..18, {z, id} <- [{0, root}, {2, root}, {6, branch}] do
  {:ok, _} = World.set_block(x, 350, z, id)
end

body = hd(PluginManager.character_definitions()).body
{height, _} = body.postures.stand

{:ok,
 [
   {{17.5, 350.0, 1.25}, {false, false, false}, false, _},
   {{16.5, 350.75, 6.5}, {false, true, false}, false, _}
 ]} =
  Collision.sweep([
    {{14.5, 350.0, 1.25}, {3.0, 0.0, 0.0}, body.radius, height},
    {{16.5, 352.0, 6.5}, {0.0, -2.0, 0.0}, body.radius, height}
  ])
