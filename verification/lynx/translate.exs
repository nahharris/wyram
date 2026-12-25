# Compile the whole production modules in isolation, preserving their private functions.
# ChunkData comes along because World calls it while compiling. World's other callbacks
# reference engine modules outside the address call graph.
[output] = System.argv()
engine = Path.expand("../../apps/wyram_engine/lib/wyram/engine", __DIR__)

files =
  ~w(chunk_data.ex chunk_stream.ex distant_terrain.ex region.ex weather.ex world.ex)

sources = Enum.map(files, &Path.join(engine, &1))

Code.compiler_options(
  debug_info: true,
  no_warn_undefined: [
    Wyram.Engine.ClientPort,
    Wyram.Engine.LiquidSimulation,
    Wyram.Engine.Native,
    Wyram.Engine.PluginManager,
    Wyram.Engine.RegionSave,
    Wyram.Engine.WorldGenerator,
    Wyram.Engine.WorldSave
  ]
)

{:ok, modules, _} =
  Kernel.ParallelCompiler.compile_to_path(sources, output, return_diagnostics: true)

alias Wyram.Engine.{ChunkData, ChunkStream, DistantTerrain, Region, Weather, World}
[ChunkData, ChunkStream, DistantTerrain, Region, Weather, World] = Enum.sort(modules)

Code.prepend_path(output)

# A stale BEAM already loaded from a dependency must never satisfy this proof.
for module <- modules do
  beam = Path.join(output, "#{module}.beam")
  ^beam = List.to_string(:code.which(module))
end

roots = [
  {World, :address, 1},
  {Region, :keep_chunk?, 2},
  {ChunkData, :full, 1},
  {ChunkStream, :box, 4},
  {ChunkStream, :loaded?, 3},
  {ChunkStream, :keep?, 4},
  {DistantTerrain, :least_rings, 1},
  {Weather, :clouded, 1},
  {Weather, :above, 2},
  {Weather, :sum, 3}
]

# Building the text of an error is left out. A function that gets there still never returns.
cutoffs = [{String.Chars, :to_string, 1}, {ArgumentError, :exception, 1}]
reports = Lynx.translate(roots, output, cache: false, cutoffs: cutoffs)

for report <- reports do
  IO.puts("Lynx #{report.module} — #{report.status}")

  for diagnostic <- report.diagnostics do
    IO.inspect(diagnostic, limit: :infinity)
  end
end

translated = for %{status: :ok, module: module} <- reports, do: module
missing = for {module, _, _} <- roots, to_string(module) not in translated, do: module

if missing != [] or length(translated) != length(reports) do
  raise "Lynx did not translate all roots and their dependencies: #{inspect(missing)}"
end
