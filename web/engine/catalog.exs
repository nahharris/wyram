alias Wyram.Engine.PluginCatalog
alias Wyram.Plugin.SharedParts

%{"id" => "wyram", "dependencies" => []} =
  manifest =
  File.read!("_build/plugin/manifest.json") |> JSON.decode!()

{:ok, catalog} =
  File.read!("_build/plugin/catalog.term") |> :erlang.binary_to_term() |> SharedParts.unpack()

packages = [%{manifest: manifest, catalog: catalog}]
{:ok, registry} = PluginCatalog.build(packages)
:ok = PluginCatalog.check_abilities(packages)

# Only the validated runtime tables are needed. Keep repeated colossus parts shared.
data =
  registry
  |> Map.drop([:package_order, :content])
  |> SharedParts.pack()
  |> :erlang.term_to_binary([:deterministic, :compressed])

dir = Path.join(Mix.Project.app_path(), "priv")
File.mkdir_p!(dir)
File.write!(Path.join(dir, "official.term"), data)
