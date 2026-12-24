# Compile the whole production module in isolation, preserving its private functions.
# ChunkData comes along because World calls it while compiling. World's other callbacks
# reference engine modules outside the address call graph.
[output] = System.argv()
engine = Path.expand("../../apps/wyram_engine/lib/wyram/engine", __DIR__)
sources = Enum.map(["chunk_data.ex", "world.ex"], &Path.join(engine, &1))

Code.compiler_options(
  debug_info: true,
  no_warn_undefined: [
    Wyram.Engine.Native,
    Wyram.Engine.PluginManager,
    Wyram.Engine.Region,
    Wyram.Engine.RegionSave,
    Wyram.Engine.WorldGenerator,
    Wyram.Engine.WorldSave
  ]
)

{:ok, modules, _} =
  Kernel.ParallelCompiler.compile_to_path(sources, output, return_diagnostics: true)

[Wyram.Engine.ChunkData, Wyram.Engine.World] = Enum.sort(modules)

Code.prepend_path(output)

# A stale BEAM already loaded from a dependency must never satisfy this proof.
beam = Path.join(output, "Elixir.Wyram.Engine.World.beam")
^beam = List.to_string(:code.which(Wyram.Engine.World))

reports = Lynx.translate([{Wyram.Engine.World, :address, 1}], output, cache: false)

for report <- reports do
  IO.puts("Lynx #{report.module} — #{report.status}")

  for diagnostic <- report.diagnostics do
    IO.inspect(diagnostic, limit: :infinity)
  end
end

unless Enum.any?(reports, &(&1.module == "Elixir.Wyram.Engine.World")) and
         Enum.all?(reports, &(&1.status == :ok)) do
  raise "Lynx did not translate World.address/1 and its dependencies"
end
