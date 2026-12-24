# Compile the whole production modules in isolation, preserving their private functions.
# The other callbacks of the world reference engine modules outside the address call graph.
[output] = System.argv()
world = Path.expand("../../apps/wyram_engine/lib/wyram/engine/world.ex", __DIR__)
api = Path.wildcard(Path.expand("../../apps/wyram_plugin_api/lib/**/*.ex", __DIR__))

roots = [
  {Wyram.Engine.World, :address, 1},
  {Wyram.Ability.Rope, :pay, 3},
  {Wyram.Ability.Rope, :energy, 3},
  {Wyram.Ability.Rope, :left, 3},
  {Wyram.Ability.Rope, :pump, 3},
  {Wyram.Ability.Hook, :press, 3},
  {Wyram.Ability.Hook, :presses, 2},
  {Wyram.Ability.Hook, :shoots?, 3},
  {Wyram.Ability.Hook, :holding, 4},
  {Wyram.Ability.Hook, :lets_go?, 2}
]

modules = roots |> Enum.map(&elem(&1, 0)) |> Enum.uniq()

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

{:ok, compiled, _} =
  Kernel.ParallelCompiler.compile_to_path([world | api], output, return_diagnostics: true)

[] = modules -- compiled

Code.prepend_path(output)

# A stale BEAM already loaded from a dependency must never satisfy this proof.
for module <- modules do
  beam = Path.join(output, "#{module}.beam")
  ^beam = List.to_string(:code.which(module))
end

reports = Lynx.translate(roots, output, cache: false)

for report <- reports do
  IO.puts("Lynx #{report.module} — #{report.status}")

  for diagnostic <- report.diagnostics do
    IO.inspect(diagnostic, limit: :infinity)
  end
end

unless Enum.map(modules, &to_string/1) -- Enum.map(reports, & &1.module) == [] and
         Enum.all?(reports, &(&1.status == :ok)) do
  raise "Lynx did not translate #{inspect(roots)} and their dependencies"
end
