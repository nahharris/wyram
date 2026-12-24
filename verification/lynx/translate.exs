# Compile the whole production module in isolation, preserving its private functions.
# Its other callbacks reference engine modules outside the address call graph.
[output] = System.argv()
source = Path.expand("../../apps/wyram_engine/lib/wyram/engine/world.ex", __DIR__)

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

{:ok, [Wyram.Engine.World], _} =
  Kernel.ParallelCompiler.compile_to_path([source], output, return_diagnostics: true)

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
