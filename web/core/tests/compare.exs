# Run with the packaged Windows engine and the matching web bundle. No mocks or saved fixtures.
alias Wyram.Engine.{Native, PluginManager, WorldGenerator}

port =
  Port.open({:spawn_executable, System.find_executable("node")}, [
    :binary,
    :exit_status,
    {:packet, 4},
    args: [Path.join(__DIR__, "invoke.mjs")]
  ])

invoke = fn op, args ->
  Port.command(port, [Atom.to_string(op), 0, :erlang.term_to_binary(args)])

  receive do
    {^port, {:data, bytes}} -> :erlang.binary_to_term(bytes)
    {^port, {:exit_status, status}} -> raise "Wasm exited during #{op} with status #{status}"
  after
    30_000 -> raise "Wasm timed out during #{op}"
  end
end

check = fn op, windows, wasm ->
  expected = apply(Native, op, windows)
  actual = invoke.(op, wasm)

  unless actual === expected do
    raise "#{op} differs\nWindows #{inspect(expected, limit: 20)}\nWasm #{inspect(actual, limit: 20)}"
  end

  actual
end

compare = fn op, args -> check.(op, args, args) end

chunk = compare.(:generate_chunk, [2026, -2, 3, 4, 1, 2, 3])
{:ok, old} = compare.(:read_block, [chunk, 0, 1, 15])
{:ok, changed} = compare.(:write_block, [chunk, 0, 1, 15, 4095])
edits = [{0, 1, 15, old, 7}]
{:error, _} = compare.(:compare_write_blocks, [changed, edits])
{:ok, fresh} = compare.(:compare_write_blocks, [chunk, edits])
{:ok, [7, _]} = compare.(:read_blocks, [fresh, [{0, 1, 15}, {15, 15, 15}]])

{:ok, wet} = compare.(:write_block, [<<0, 0>>, 2, 3, 4, 250])
{:ok, [{2, 3, 4}]} = compare.(:liquid_positions, [wet, [250]])
chunks = [{{0, 0, 0}, wet}]
bodies = [{{2.5, 3.0, 4.5}, 0.3, 1.5}, {{1.0, 3.0, 4.5}, 0.3, 1.5}]
{:ok, [{42, _}, nil]} = compare.(:immerse_bodies, [chunks, bodies, [{250, 42, 0.75}]])

at = {2.5, 5.0, 4.5}
down = {0.0, -3.0, 0.0}
queries = [{at, down, 0.25, 1.75}, {:ray, at, down}, {:ray, at, {0.0, 0.0, 1.0}}]

{:ok, [_, {_, {250, :top, {2, 3, 4}}, false}, {_, nil, false}]} =
  compare.(:sweep_packed, [chunks, queries, [], []])

{:ok, _} = compare.(:sweep_packed, [chunks, queries, [250], []])
{:ok, _} = compare.(:sweep_packed, [chunks, queries, [], [{250, 3, [250]}]])
{:ok, _} = compare.(:sweep_packed, [[], queries, [], []])
{:error, _} = compare.(:sweep_packed, [[], List.duplicate(hd(queries), 257), [], []])

settings = WorldGenerator.describe(PluginManager.worldgen(), nil, PluginManager.blocks()).settings
{:error, _} = compare.(:compile_generator, [2026, %{settings | fields: []}])
{:ok, native} = Native.compile_generator(2026, settings)
{:ok, handle} = invoke.(:compile_generator, [2026, settings])
true = is_integer(handle) and handle > 0

# A second seed must not change which terrain the first handle generates.
other_seed = 0xFFFF_FFFF_FFFF_FFFF
{:ok, other_native} = Native.compile_generator(other_seed, settings)
{:ok, other} = invoke.(:compile_generator, [other_seed, settings])
true = handle != other

# With small handles OTP encodes the *entire* argument list as STRING_EXT.
world = fn op, args -> check.(op, [native | args], [handle | args]) end

{_, _, _} = world.(:generator_spawn, [])

places = [
  # Exposed rift rock, a mesa and a chamber mouth in the Red Desert.
  {-3375, 120, -6562},
  {-3287, 53, -5803},
  {-3561, 29, -5836},
  # Both ends of one displaced limestone bed and the sandstone bridge.
  {3743, 33, -1238},
  {3743, 23, -1130},
  {3840, 42, -1167},
  {5392, 23, 19700},
  {8192, -990, -8192},
  {672, 12, 672},
  {863, -200, 1054},
  {850, -8, 462},
  {168, -44, 560},
  {168, 572, 560},
  {-1521, 88, -760},
  {-1776, 111, 453},
  {-1776, 112, 453},
  {-696, 217, -5835},
  {-3798, 50, -2735},
  {1071, 2, -1201},
  {-1277, -37, 2516},
  {1571, 22, -446},
  {711, 32, 804},
  {371, 33, 1056}
]

keys =
  for {x, y, z} <- places,
      do: {Integer.floor_div(x, 16), Integer.floor_div(y, 16), Integer.floor_div(z, 16)}

{:ok, first} = world.(:generate_world_chunks, [keys])
{:ok, second} = check.(:generate_world_chunks, [other_native, keys], [other, keys])
true = first != second

# The largest salts travel as big integers.
salted = fn feature -> %{feature | salt: feature.salt + 0xFFFF_0000} end
biomes = for biome <- settings.biomes, do: %{biome | features: Enum.map(biome.features, salted)}
{:ok, high_native} = Native.compile_generator(2026, %{settings | biomes: biomes})
{:ok, high} = invoke.(:compile_generator, [2026, %{settings | biomes: biomes}])
{:ok, third} = check.(:generate_world_chunks, [high_native, keys], [high, keys])
true = first != third
{:error, _} = world.(:generate_world_chunks, [List.duplicate(hd(keys), 33)])

columns = for {x, _, z} <- places, do: {x, z}
{:ok, _} = world.(:surface_heights, [columns])
{:ok, _} = world.(:sample_world, [columns])
# The same generator's floating-point biome weights can round differently across targets.
for place <- [{-4_294_967_296, 0, 4_294_967_296} | places] do
  expected = Native.air_at(native, place)
  actual = invoke.(:air_at, [handle, place])
  true = length(expected) == length(actual)
  delta = Enum.zip_with(expected, actual, &abs(&1 - &2)) |> Enum.max()
  if delta > 0.0, do: IO.puts("Air at #{inspect(place)} differs by #{delta}")
  true = delta <= 1.0e-15
end

{:ok, [_ | _]} = world.(:structure_anchors, [{-512, -512}, {1536, 1536}])
{:ok, [_ | _]} = world.(:cave_rooms, [{790, 980}, {950, 1110}])
{:error, _} = world.(:sample_world, [[{1_000_001, 0}]])
{:error, _} = world.(:surface_heights, [List.duplicate({0, 0}, 65)])
{:error, _} = world.(:structure_anchors, [{0, 0}, {16_385, 0}])
{:error, _} = world.(:cave_rooms, [{0, 0}, {0, 8193}])

blocks = PluginManager.blocks()
kelp = Map.fetch!(blocks, "wyram:kelp#in_wyram:water")
water = Map.fetch!(blocks, "wyram:water")
submerged = [{kelp, water}]
{:ok, original} = world.(:distant_tiles, [4, [{5, 6}], [], submerged])
wall = [{{40, 9, 48}, <<kelp::little-16>>}]
{:ok, visible} = world.(:distant_tiles, [4, [{5, 6}], wall, submerged])
true = original != visible
{:error, _} = world.(:distant_tiles, [3, [{0, 0}], [], []])
{:error, _} = world.(:distant_tiles, [2, List.duplicate({0, 0}, 9), [], []])

Port.close(port)
IO.puts("Windows and Wasm results agree")
