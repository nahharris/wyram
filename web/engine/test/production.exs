# Run after popcorn.cook. Inspect the stripped code shipped to the page, since
# the manifest generator validates the plugin before Popcorn packages it.
ExUnit.start()

defmodule Wyram.Web.ProductionTest do
  use ExUnit.Case

  setup_all do
    files =
      for path <- Path.wildcard("../dist/engine/otp/lib/{app,deps}.*.tar"),
          {:ok, entries} = :erl_tar.extract(String.to_charlist(path), [:memory]),
          {name, bytes} <- entries,
          into: %{},
          do: {List.to_string(name), bytes}

    {:ok, files: files}
  end

  test "the packaged plugin matches the official production manifest", %{files: files} do
    %{"id" => "wyram", "dependencies" => [], "modules" => modules} =
      File.read!("_build/plugin/manifest.json") |> JSON.decode!()

    shipped = for {"lib/wyram/ebin/" <> file, _} <- files, do: Path.rootname(file)
    assert Enum.sort(shipped) == modules
    assert Map.has_key?(files, "lib/wyram_web/priv/official.term")
    refute Map.has_key?(files, "lib/wyram/priv/wyram/catalog.term")
  end

  test "no developer services or hooks reach the engine", %{files: files} do
    for name <- ~w(Application Characters ClientPort Sky) do
      assert Map.has_key?(files, "lib/wyram_web/ebin/Elixir.Wyram.Engine.#{name}.beam")
    end

    for {"lib/wyram_web/ebin/" <> _file, bytes} <- files do
      {:ok, {module, [atoms: atoms]}} = :beam_lib.chunks(bytes, [:atoms])

      for forbidden <- [Wyram.Engine.Control, Wyram.Engine.Trace, :teleport, :set_hour] do
        refute List.keymember?(atoms, forbidden, 1), "#{module} contains #{forbidden}"
      end
    end
  end
end
