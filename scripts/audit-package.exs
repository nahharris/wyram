# Audit the distribution against the expected game shaders. Keep this check outside the release.
[stage] = System.argv()
stage = Path.expand(stage)

expected =
  ~w(FONT-LICENSE.txt LICENSE engine plugins run.ps1 wyram.ico wyram.png wyram_client.exe)

unless Enum.sort(File.ls!(stage)) == expected, do: raise("unexpected distribution contents")

reject = fn path, bytes, markers ->
  for marker <- markers, String.contains?(bytes, marker) do
    raise "development artifact in #{path}: #{marker}"
  end
end

client = Path.join(stage, "wyram_client.exe")
program = File.read!(client)
reject.(client, program, ~w(
  WYRAM_CLIENT_METRICS WYRAM_CLIENT_EVENTS WYRAM_STACKS WYRAM_CHUNK_PROTOCOL WYRAM_FRUSTUM_CULLING WYRAM_FULL_DETAIL WYRAM_PACKED_FACES WYRAM_PACKED_CHUNKS WYRAM_SHARED_BUFFERS WYRAM_SKIP_BACK_FACES vs_loose WYRAM_MESH_UPLOAD_LIMIT
  WYRAM_NEAR_VIEW_RADIUS WYRAM_DISTANT_RINGS --validate-models jump_frame trace_jump
  inbound_queue_max_ms worker_mesh_ms blended_sort_cpu_ms distant_cpu_ms outbound_write_max_ms
  waiting_near_columns adapter.json build_profile
) ++ ["Pass timestamps", "GPU timestamp resolve", "GPU timestamp readback"])

# wgpu embeds its own timestamp conversion and validation shaders. Check Wyram's
# actual embedded sources separately. Its storage bindings are all read-only.
shaders = Path.wildcard(Path.expand("../native/crates/wyram_client/src/**/*.wgsl", __DIR__))
if shaders == [], do: raise("missing game shaders")

for path <- shaders do
  source = File.read!(path)
  unless String.contains?(program, source), do: raise("missing or stale game shader: #{path}")
  code = String.replace(source, ~r{//[^\n]*|/\*.*?\*/}s, " ")

  if Regex.match?(
       ~r/\b(?:var\s*<\s*storage\s*,\s*read_write|atomic\s*<|texture_storage_\w+\s*<)/,
       code
     ) or
       Regex.match?(
         ~r/\b\w*(?:trace|diagnostic|timestamp|telemetry|profiling|debug_counter)\w*\b/i,
         code
       ) do
    raise "unexpected instrumentation or writable storage in game shader: #{path}"
  end
end

IO.puts("Checked #{length(shaders)} embedded game shaders.")

lib = Path.join(stage, "engine/lib")
# The shipped applications include OTP and Elixir. Fail closed on an added application.
allowed =
  ~w(compiler crypto elixir eex iex jason kernel logger rustler sasl stdlib wyram_engine wyram_plugin_api)

for folder <- File.ls!(lib) do
  [name | _] = String.split(folder, "-", parts: 2)
  unless name in allowed, do: raise("unexpected release dependency: #{folder}")
end

check_beam = fn path, bytes ->
  {:ok, {module, chunks}} = :beam_lib.chunks(bytes, [:atoms, :exports])
  atoms = Enum.map_join(chunks[:atoms], "\n", fn {_, atom} -> Atom.to_string(atom) end)

  reject.(
    path,
    atoms,
    ~w(Wyram.Engine.Control Wyram.Engine.Trace Wyram.Engine.Evidence Wyram.Engine.Profile Wyram.Engine.Stacks
       Wyram.Engine.CollisionProbe Wyram.Character.Profile wyram_step_profile Wyram.Playground set_hour trace_jump jump_frame development_probe profile_ping)
  )

  # The names of game modules, such as `Wyram.Engine.PlayerEdit`, begin like this one.
  if Enum.any?(chunks[:atoms], fn {_, atom} -> atom == Wyram.Engine.Play end),
    do: raise("development artifact in #{path}: Wyram.Engine.Play")

  reject.(path, bytes, ~w(WYRAM_CONTROL_PORT WYRAM_NEAR_VIEW_RADIUS WYRAM_DISTANT_RINGS))

  if module in [Wyram.Engine.Characters, Wyram.Engine.ClientPort] and
       Enum.any?([:teleport, :hit], &Keyword.has_key?(chunks[:exports], &1)),
     do: raise("development command in #{path}")
end

engine = Path.wildcard(Path.join(lib, "wyram_engine-*/ebin/*.beam"))
if engine == [], do: raise("missing engine")
for file <- engine, do: check_beam.(file, File.read!(file))
api = Path.wildcard(Path.join(lib, "wyram_plugin_api-*/ebin/*.beam"))
if api == [], do: raise("missing plugin API")
for file <- api, do: check_beam.(file, File.read!(file))

plugins = Path.join(stage, "plugins")
["wyram.wyrplug"] = File.ls!(plugins)
{:ok, entries} = :zip.extract(String.to_charlist(Path.join(plugins, "wyram.wyrplug")), [:memory])
files = Map.new(entries, fn {path, bytes} -> {List.to_string(path), bytes} end)
%{"id" => "wyram", "modules" => modules} = :json.decode(Map.fetch!(files, "manifest.json"))
paths = ["catalog.term", "manifest.json" | Enum.map(modules, &"ebin/#{&1}.beam")]

unless length(entries) == length(paths) and Enum.sort(Map.keys(files)) == Enum.sort(paths),
  do: raise("unexpected plugin payload")

for {"ebin/" <> path, bytes} <- files, do: check_beam.(path, bytes)

IO.puts(
  "Packaged engine, plugin, native client and protocol passed the development artifact audit."
)
