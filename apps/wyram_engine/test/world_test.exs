defmodule Wyram.Engine.WorldTest do
  use ExUnit.Case, async: false

  alias Wyram.Engine.{Native, Paths, PluginManager, RegionSave, World}

  test "coordinates outside the native range never create region owners" do
    count = Registry.count(Wyram.Engine.RegionRegistry)
    assert {:error, :out_of_world} = World.set_block(2_000_000, 0, 0, 0)
    assert World.get_block(2_000_000, 0, 0) == 0
    assert [{_, chunk}] = World.get_chunk_snapshots([{200_000, 0, 0}])
    assert chunk.data == <<0, 0>>
    assert World.get_blocks([{2_000_000, 0, 0}]) == %{{2_000_000, 0, 0} => 0}
    assert Registry.count(Wyram.Engine.RegionRegistry) == count
  end

  test "world edits respect the configured vertical bounds" do
    assert {:error, :out_of_world} = World.set_block(0, 512, 0, 0)
    assert {:error, :out_of_world} = World.set_block(0, -1, 0, 0)
  end

  test "packaged manifests bind compiled catalogs to their owned modules" do
    for {id, entry, dependencies} <- [
          {"test_terrain", "Elixir.TestTerrain", []},
          {"test_addon", "Elixir.TestAddon", ["test_terrain"]}
        ] do
      package = Path.join(Paths.data_dir(), "plugins/#{id}.wyrplug")
      assert {:ok, files} = :zip.extract(String.to_charlist(package), [:memory])
      {_, bytes} = Enum.find(files, fn {name, _} -> name == ~c"manifest.json" end)
      manifest = Jason.decode!(bytes)
      %Version{major: major, minor: minor} = Version.parse!(System.version())

      assert manifest == %{
               "id" => id,
               "version" => "0.1.0",
               "otp" => System.otp_release(),
               "elixir" => "#{major}.#{minor}",
               "entry" => entry,
               "modules" => manifest["modules"],
               "dependencies" => dependencies,
               "catalog" => "catalog.term",
               "catalog_sha256" => manifest["catalog_sha256"]
             }

      {_, catalog_bytes} = Enum.find(files, fn {name, _} -> name == ~c"catalog.term" end)

      assert manifest["catalog_sha256"] ==
               Base.encode16(:crypto.hash(:sha256, catalog_bytes), case: :lower)

      artifact = :erlang.binary_to_term(catalog_bytes, [:safe])
      assert artifact.plugin.id == id
      assert artifact.plugin.dependencies == dependencies
      assert Enum.sort(artifact.plugin.owned_modules) == manifest["modules"]
      assert entry in manifest["modules"]
      assert length(manifest["modules"]) > 1
      assert Enum.any?(manifest["modules"], &String.starts_with?(&1, entry <> ".Blocks."))
      assert Enum.all?(artifact.catalog.blocks, &(&1.kind == :block and &1.plugin_id == id))

      refute File.exists?(
               Path.expand("../../../test/fixtures/plugins/#{id}/manifest.json", __DIR__)
             )
    end
  end

  test "compiled test terrain defines the native palette without game block names" do
    blocks = PluginManager.blocks()

    assert PluginManager.palette() ==
             Enum.map(
               ["test_terrain:violet", "test_terrain:ochre", "test_terrain:slate"],
               &Map.fetch!(blocks, &1)
             )

    assert PluginManager.plugin_versions()["test_terrain"] == "0.1.0"
    assert World.get_block(0, 0, 0) == blocks["test_terrain:slate"]
    assert World.get_block(0, 100, 0) == 0
  end

  test "a separately packaged plugin contributes a selectable block" do
    id = Map.fetch!(PluginManager.blocks(), "test_addon:prism")
    assert PluginManager.block_colors()[id] == [33, 211, 177]
    assert PluginManager.plugin_versions()["test_addon"] == "0.1.0"
    assert {:error, :unknown_block} = World.set_block(0, 75, 0, 65_535)
  end

  test "loader rejects a compiled addon with a missing dependency" do
    directory = Path.join(Paths.data_dir(), "missing-dependency")
    File.mkdir_p!(directory)

    File.cp!(
      Path.join(Paths.data_dir(), "plugins/test_addon.wyrplug"),
      Path.join(directory, "test_addon.wyrplug")
    )

    assert {:stop, :missing_dependency} = PluginManager.init(directory: directory)
  end

  test "loader rejects duplicate plugin IDs across packages" do
    directory = Path.join(Paths.data_dir(), "duplicate-plugin")
    File.mkdir_p!(directory)
    package = Path.join(Paths.data_dir(), "plugins/test_terrain.wyrplug")
    File.cp!(package, Path.join(directory, "first.wyrplug"))
    File.cp!(package, Path.join(directory, "second.wyrplug"))

    assert {:stop, :duplicate_plugin_id} = PluginManager.init(directory: directory)
  end

  test "chunk operations return binaries and preserve revisioned edits" do
    chunk = World.get_chunk(-100, 3, -100)
    assert is_binary(chunk.data)
    assert byte_size(chunk.data) == 8192
    assert chunk.revision >= 0

    x = -1600
    y = 55
    z = -1600
    old = World.get_block(x, y, z)
    assert old != 0
    assert {:ok, revision} = World.set_block(x, y, z, 0)
    assert World.get_block(x, y, z) == 0
    assert World.get_chunk(-100, 3, -100).revision == revision
    assert {:ok, ^old} = Native.read_block(chunk.data, 0, 7, 0)

    assert {:ok, next_revision} = World.set_block(x, y, z, old)
    assert next_revision == revision + 1
    assert World.get_block(x, y, z) == old

    assert :ok = World.save()
    world = Path.join(Paths.data_dir(), "worlds/default")
    assert File.exists?(Path.join(world, "world.json"))
    assert {:ok, saved} = RegionSave.read(RegionSave.path(world, {-25, -25}))
    assert saved.chunks[{-100, 3, -100}].revision == next_revision
  end

  test "edits in plain rock and plain air are saved and survive a restart of their region" do
    blocks = PluginManager.blocks()
    {slate, prism} = {blocks["test_terrain:slate"], blocks["test_addon:prism"]}
    {x, z} = {-3 * 64, 5 * 64}
    {rock, sky} = {{-12, 1, 20}, {-12, 9, 20}}
    chunk = fn {cx, cy, cz} -> World.get_chunk(cx, cy, cz) end
    assert chunk.(rock) == %{data: <<slate::little-16>>, revision: 0}
    assert chunk.(sky) == %{data: <<0, 0>>, revision: 0}

    # Both lie at a corner, so their neighbors are in other chunks.
    assert {:ok, 1} = World.set_block(x, 16, z, 0)
    assert {:ok, 1} = World.set_block(x, 159, z, prism)

    check = fn ->
      around = for d <- [-1, 1], do: [{x + d, 16, z}, {x, 16 + d, z}, {x, 16, z + d}]
      assert World.get_block(x, 16, z) == 0
      assert World.get_blocks(List.flatten(around)) |> Map.values() |> Enum.uniq() == [slate]
      assert World.get_block(x, 159, z) == prism
      assert World.get_block(x, 158, z) == 0
      assert World.get_block(x, 160, z) == 0

      for {key, filling, edit} <- [{rock, slate, 0}, {sky, 0, prism}] do
        %{data: data, revision: 1} = chunk.(key)
        assert byte_size(data) == 8192

        assert Enum.frequencies(for <<id::little-16 <- data>>, do: id) == %{
                 filling => 4095,
                 edit => 1
               }
      end
    end

    check.()
    owner = World.region_pid(-12, 20)
    :ok = DynamicSupervisor.terminate_child(Wyram.Engine.RegionSupervisor, owner)
    check.()

    # Undoing an edit keeps the chunk among the saved ones.
    assert {:ok, 2} = World.set_block(x, 16, z, slate)
    :ok = World.save()
    directory = Path.join(Paths.data_dir(), "worlds/default")
    assert {:ok, saved} = RegionSave.read(RegionSave.path(directory, {-3, 5}))
    assert saved.chunks[rock] == %{data: :binary.copy(<<slate::little-16>>, 4096), revision: 2}
  end

  test "regions have separate owners and reload durable edits after a restart" do
    left = World.region_pid(0, 0)
    right = World.region_pid(4, 0)
    assert left != right

    original = World.get_block(64, 60, 0)
    replacement = if original == 0, do: PluginManager.blocks()["test_addon:prism"], else: 0
    assert {:ok, _revision} = World.set_block(64, 60, 0, replacement)
    assert :ok = DynamicSupervisor.terminate_child(Wyram.Engine.RegionSupervisor, right)
    assert World.get_block(64, 60, 0) == replacement
    assert World.region_pid(4, 0) != right
  end
end
