# Compile the production modules in isolation, preserving their private functions. World calls
# ChunkData while compiling. Other callbacks of the engine reference modules outside of the
# proven functions.
[output] = System.argv()
:prod = Mix.env()
engine = Path.expand("../../apps/wyram_engine/lib/wyram/engine", __DIR__)

files =
  ~w(chunk_data.ex chunk_stream.ex distant_terrain.ex liquid_flow.ex region.ex submerged.ex) ++
    ~w(weather.ex world.ex)

api = Path.expand("../../apps/wyram_plugin_api/lib/wyram", __DIR__)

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

archer =
  Path.expand("../../test/fixtures/plugins/test_playground/lib/archer.ex", __DIR__)

sources =
  Enum.map(files, &Path.join(engine, &1)) ++ Path.wildcard(Path.join(api, "**/*.ex")) ++ [archer]

{:ok, compiled, _} =
  Kernel.ParallelCompiler.compile_to_path(sources, output, return_diagnostics: true)

Code.prepend_path(output)

roots = [
  {Wyram.Engine.World, :address, 1},
  {Wyram.Engine.Region, :keep_chunk?, 2},
  {Wyram.Engine.ChunkData, :full, 1},
  {Wyram.Engine.ChunkStream, :box, 4},
  {Wyram.Engine.ChunkStream, :loaded?, 3},
  {Wyram.Engine.ChunkStream, :keep?, 4},
  {Wyram.Engine.DistantTerrain, :least_rings, 1},
  {Wyram.Engine.DistantTerrain, :most_rings, 1},
  {Wyram.Engine.LiquidFlow, :still?, 2},
  {Wyram.Engine.LiquidFlow, :next, 4},
  {Wyram.Engine.LiquidFlow, :may_write?, 3},
  {Wyram.Engine.Submerged, :put, 3},
  {Wyram.Engine.Weather, :clouded, 1},
  {Wyram.Engine.Weather, :above, 2},
  {Wyram.Engine.Weather, :sum, 3},
  {Wyram.Character.Motion, :integrate, 3},
  {Wyram.Character.Motion, :limit, 2},
  {Wyram.Character.Motion, :redirect, 7},
  {Wyram.Character.Runner, :walk, 5},
  {Wyram.Character.Runner, :react, 3},
  {Wyram.Character.Runner, :carry, 3},
  {Wyram.Character.Runner, :stay, 1},
  {Wyram.Character.Hit, :lowered?, 2},
  {Wyram.Character.Hit, :pushed, 3},
  {Wyram.Character.Hit, :harm, 1},
  {Wyram.Character.Survival, :left, 2},
  {Wyram.Character.Strike, :gain, 1},
  {Wyram.Character.Strike, :strength, 3},
  {Wyram.Character.Strike, :strength, 4},
  {Wyram.Character.Strike, :rest, 3},
  {Wyram.Character.Strike, :close, 2},
  {Wyram.Character.Strike, :down, 3},
  {Wyram.Character.Strike, :within_arc, 2},
  {Wyram.Character.Input, :edge, 4},
  {Wyram.Entity, :rubbed, 3},
  {Wyram.Entity.Projectile, :force, 2},
  {Wyram.Entity.Projectile, :survives?, 2},
  {Wyram.Entity.Shot, :leaving, 2},
  {Wyram.Ability.Draw, :grown, 3},
  {Wyram.Ability.Load, :next, 5},
  {Wyram.Ability.Block, :next, 5},
  {Wyram.Ability.Block, :knocked, 5},
  {Wyram.Ability.Block, :up?, 2},
  {Wyram.Ability.Block, :left, 2},
  {Wyram.Ability.Block, :covers?, 3},
  {Wyram.Ability.Block, :covered?, 2},
  {Wyram.Ability.Block, :bash, 3},
  {Wyram.Ability.Block, :guards, 2},
  {Wyram.Ability.Block, :behind, 1},
  {Wyram.Ability.Load, :step, 6},
  {TestPlayground.Archer, :next, 4},
  {TestPlayground.Archer, :step, 4},
  {Wyram.Ability.Blow, :which, 6},
  {Wyram.Ability.Edge, :ground, 4},
  {Wyram.Ability.Hang, :in_reach?, 2},
  {Wyram.Ability.Hang, :leap, 1},
  {Wyram.Ability.Hang, :climb, 1},
  {Wyram.Ability.Scramble, :highest, 1},
  {Wyram.Ability.Bounce, :boosted, 3},
  {Wyram.Ability.Bounce, :speed, 3},
  {Wyram.Ability.Bounce, :bounces, 1},
  {Wyram.Ability.Hook, :arrive, 1},
  {Wyram.Ability.Hook, :press, 3},
  {Wyram.Ability.Hook, :presses, 2},
  {Wyram.Ability.Hook, :out?, 2},
  {Wyram.Ability.Hook, :means, 3},
  {Wyram.Ability.Hook, :wait, 3},
  {Wyram.Ability.Hook, :follow, 2},
  {Wyram.Ability.Rope, :pay, 3},
  {Wyram.Ability.Rope, :energy, 3},
  {Wyram.Ability.Rope, :left, 3},
  {Wyram.Ability.Rope, :pump, 3},
  {Wyram.Ability.Rope, :take, 3},
  {Wyram.Ability.Rope, :wind, 4},
  {Wyram.Ability.Rope, :spun, 4},
  {Wyram.Ability.Jump, :takeoff, 2},
  {Wyram.Ability.Jump, :brake, 4},
  {Wyram.Ability.Swim, :push, 4}
]

# A stale BEAM already loaded from a dependency must never satisfy this proof.
for module <- roots |> Enum.map(&elem(&1, 0)) |> Enum.uniq() do
  true = module in compiled
  beam = Path.join(output, "#{module}.beam")
  ^beam = List.to_string(:code.which(module))
end

# What a proof can't follow. A call to one of these never returns in Lean, so nothing is proved
# about the code behind it. These are transcendental functions, log messages, the text of errors, and
# the kinds of collections that the abilities don't use.
cutoffs = [
  {:math, :sin, 1},
  {:math, :cos, 1},
  {:math, :atan2, 2},
  {:math, :exp, 1},
  {:math, :pi, 0},
  {Kernel, :inspect, 2},
  ArgumentError,
  Exception,
  Inspect,
  IO,
  KeyError,
  Logger,
  String.Chars,
  Enum.EmptyError,
  Protocol.UndefinedError,
  Enumerable.Date.Range,
  Enumerable.File.Stream,
  Enumerable.Function,
  Enumerable.GenEvent.Stream,
  Enumerable.HashDict,
  Enumerable.HashSet,
  Enumerable.IO.Stream,
  Enumerable.JSON,
  Enumerable.MapSet,
  Enumerable.Range,
  Enumerable.Stream
]

reports = Lynx.translate(roots, output, cache: false, cutoffs: cutoffs)

for report <- reports do
  IO.puts("Lynx #{report.module} — #{report.status}")

  for diagnostic <- report.diagnostics do
    IO.inspect(diagnostic, limit: :infinity)
  end
end

for {module, _, _} <- roots do
  unless Enum.any?(reports, &(&1.module == "#{module}")),
    do: raise("Lynx did not translate #{inspect(module)}")
end

unless Enum.all?(reports, &(&1.status == :ok)),
  do: raise("Lynx did not translate everything the proofs need")
