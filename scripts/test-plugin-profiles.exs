# Reads packed plugins the way an installer would: only the archive, no build directory.
[development, production] = System.argv()

developer_only = [
  "TestProfile.Dev",
  "DevScaffold",
  "dev_scaffold",
  "development_probe",
  "wyram-developer-only-marker"
]

sha256 = fn bytes -> Base.encode16(:crypto.hash(:sha256, bytes), case: :lower) end
fingerprint = fn interface -> sha256.(:erlang.term_to_binary(interface, [:deterministic])) end

read = fn directory, name ->
  path = Path.join(directory, name <> ".wyrplug")
  {:ok, entries} = :zip.extract(String.to_charlist(path), [:memory])
  files = Map.new(entries, fn {entry, bytes} -> {List.to_string(entry), bytes} end)
  manifest = :json.decode(Map.fetch!(files, "manifest.json"))
  catalog_bytes = Map.fetch!(files, "catalog.term")
  catalog = :erlang.binary_to_term(catalog_bytes)
  beams = for {"ebin/" <> file, bytes} <- files, into: %{}, do: {Path.rootname(file), bytes}

  # What makes a package self-consistent, checked here without the engine.
  modules = manifest["modules"]

  unless map_size(files) == length(modules) + 2 and
           Enum.sort(Map.keys(beams)) == modules and catalog.plugin.owned_modules == modules and
           manifest["catalog_sha256"] == sha256.(catalog_bytes) and
           Map.new(beams, fn {module, bytes} -> {module, sha256.(bytes)} end) ==
             catalog.interface.module_hashes and
           catalog.interface_fingerprint == fingerprint.(catalog.interface) do
    raise "#{path} is not a consistent plugin package"
  end

  %{path: path, files: files, manifest: manifest, catalog: catalog, beams: beams}
end

# Strings in a BEAM can sit in compressed chunks, so the source kept for debuggers is read as well.
searchable = fn
  "ebin/" <> _name, bytes ->
    debug_info =
      case :beam_lib.chunks(bytes, [:debug_info]) do
        {:ok, {_module, [debug_info: info]}} -> info
        _missing -> nil
      end

    bytes <> inspect(debug_info, limit: :infinity, printable_limit: :infinity)

  _name, bytes ->
    bytes
end

found = fn package ->
  text = Enum.map_join(package.files, fn {name, bytes} -> name <> searchable.(name, bytes) end)
  Enum.filter(developer_only, &String.contains?(text, &1))
end

exports = fn package, module ->
  {:ok, {_module, [exports: exports]}} =
    :beam_lib.chunks(Map.fetch!(package.beams, module), [:exports])

  exports
end

block_ids = fn package -> Enum.map(package.catalog.catalog.blocks, & &1.id) end

dev = read.(development, "test_profile")
prod = read.(production, "test_profile")
dev_addon = read.(development, "test_profile_addon")
prod_addon = read.(production, "test_profile_addon")

# The development package carries every piece of developer code, so each search below can find one.
unless found.(dev) == developer_only do
  raise "development package lacks developer code: #{inspect(developer_only -- found.(dev))}"
end

unless "test_profile:dev_scaffold" in block_ids.(dev) and
         {:development_probe, 0} in exports.(dev, "Elixir.TestProfile.Tuning") do
  raise "development package lacks its developer block or probe"
end

for package <- [prod, prod_addon], leaked = found.(package), leaked != [] do
  raise "#{package.path} ships developer code: #{inspect(leaked)}"
end

shipped =
  Enum.reject(dev.manifest["modules"], &String.contains?(&1, ["TestProfile.Dev", "DevScaffold"]))

unless prod.manifest["modules"] == shipped and "Elixir.TestProfile.Tuning" in shipped and
         block_ids.(prod) == ["test_profile:ledger"] do
  raise "production package does not hold exactly the shipped modules and blocks"
end

tuning = exports.(prod, "Elixir.TestProfile.Tuning")

unless {:shipped, 0} in tuning and {:development_probe, 0} not in tuning do
  raise "production tuning module has the wrong functions: #{inspect(tuning)}"
end

# Each addon must name the dependency build of its own profile, and the two must differ.
dev_base = fingerprint.(dev.catalog.interface)
prod_base = fingerprint.(prod.catalog.interface)

unless dev_base != prod_base and
         dev_addon.catalog.dependency_interfaces == %{"test_profile" => dev_base} and
         prod_addon.catalog.dependency_interfaces == %{"test_profile" => prod_base} and
         prod_addon.manifest["dependencies"] == ["test_profile"] and
         block_ids.(prod_addon) == ["test_profile_addon:stamp"] do
  raise "an addon was built against the wrong profile of its dependency"
end

IO.puts("Development packages keep developer code and production packages leave it out")
