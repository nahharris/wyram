defmodule Wyram.Engine.WorldSaveTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias Wyram.Block.Ref
  alias Wyram.Engine.{RegionSave, WorldGenerator, WorldSave}
  alias Wyram.WorldGen.{Biome, Config}

  @moduletag :tmp_dir
  @blocks %{"game:stone" => 1, "game:water" => 2}

  defp config(attrs \\ %{}) do
    stone = Ref.new!("game", "stone")

    biome =
      Biome.new!(%{
        id: "wilds",
        surface: stone,
        soil: stone,
        rock: stone,
        water: Ref.new!("game", "water")
      })

    Config.new!(Map.merge(%{biomes: [biome]}, attrs))
  end

  defp registry(attrs \\ %{}) do
    Map.merge(
      %{blocks: @blocks, versions: %{"game" => "0.2.0"}, worldgen: config(), palette: nil},
      attrs
    )
  end

  # Stands in for the plugin catalog: saved names must still exist.
  defp build(registry) do
    fn saved ->
      if Enum.all?(Map.keys(saved), &Map.has_key?(registry.blocks, &1)),
        do: {:ok, registry},
        else: {:error, :invalid_saved_block_ids}
    end
  end

  defp create(dir, name, registry, seed) do
    {:ok, _, world} = WorldSave.select(dir, name, build(registry))
    metadata = WorldSave.new(registry, seed)
    :ok = WorldSave.write(world.directory, metadata)
    metadata
  end

  test "a missing world is new and nothing is written until it is saved", %{tmp_dir: dir} do
    assert {:ok, _, %{name: "default", metadata: nil}} =
             WorldSave.select(dir, "default", build(registry()))

    assert File.ls!(dir) == []
  end

  test "changed world generation keeps the settings a world was created with", %{tmp_dir: dir} do
    created = create(dir, "default", registry(), 77)
    changed = registry(%{worldgen: config(%{relief: 40}), versions: %{"game" => "0.3.0"}})
    assert {:ok, _, world} = WorldSave.select(dir, "default", build(changed))
    assert world.name == "default"
    assert world.metadata.seed == 77
    assert world.metadata.generator == created.generator
    refute world.metadata.generator == WorldSave.new(changed, 77).generator
    assert {:ok, _} = WorldGenerator.open(world.metadata.generator, 77)
  end

  test "a world that cannot open is kept and play continues in a new one", %{tmp_dir: dir} do
    create(dir, "default", registry(), 1)
    before = File.read!(Path.join(dir, "default/world.json"))

    for unusable <- [
          registry(%{blocks: %{"game:water" => 2}}),
          registry(%{versions: %{"game" => "0.1.0"}}),
          registry(%{versions: %{}}),
          registry(%{worldgen: nil, palette: [1, 1, 1]})
        ] do
      {result, log} = with_log(fn -> WorldSave.select(dir, "default", build(unusable)) end)

      if unusable.worldgen == nil do
        # The saved generator is self-contained, so the game's own choice does not matter.
        assert {:ok, _, %{name: "default"}} = result
      else
        assert {:ok, _, %{name: "default-2", metadata: nil}} = result
        assert log =~ "default"
      end
    end

    assert File.read!(Path.join(dir, "default/world.json")) == before
  end

  test "an unknown generator version cannot open", %{tmp_dir: dir} do
    metadata = WorldSave.new(registry(), 1)
    generator = %{metadata.generator | algorithm: "density-999"}
    :ok = WorldSave.write(Path.join(dir, "default"), %{metadata | generator: generator})

    capture_log(fn ->
      assert {:ok, _, %{name: "default-2"}} =
               WorldSave.select(dir, "default", build(registry()))
    end)
  end

  test "each new world name has its own repeatable seed" do
    assert WorldSave.default_seed("default", 2026) == 2026
    seed = WorldSave.default_seed("mountains", 2026)
    assert seed == WorldSave.default_seed("mountains", 2026)
    refute seed in [2026, WorldSave.default_seed("valley", 2026)]
  end

  test "a requested seed must be a whole number in range" do
    assert {:ok, 0} = WorldSave.parse_seed("0")
    assert {:ok, 18_446_744_073_709_551_615} = WorldSave.parse_seed("18446744073709551615")

    for bad <- ["", "-1", "1.5", "seed", "18446744073709551616"],
        do: assert({:error, {:invalid_seed, ^bad}} = WorldSave.parse_seed(bad))
  end

  test "damaged metadata stops the game instead of hiding the world", %{tmp_dir: dir} do
    create(dir, "default", registry(), 1)
    File.write!(Path.join(dir, "default/world.json"), "{")
    assert {:error, {:invalid_save, path}} = WorldSave.select(dir, "default", build(registry()))
    assert path =~ "default"
  end

  test "world names cannot leave the worlds directory", %{tmp_dir: dir} do
    for name <- ["", "..", "a/b", "a\\b", "c:", String.duplicate("a", 65)] do
      assert {:error, {:invalid_world_name, ^name}} =
               WorldSave.select(dir, name, build(registry()))
    end
  end

  test "a matching single-file world is imported and the original kept", %{tmp_dir: dir} do
    data = :binary.copy(<<1, 0>>, 4096)

    legacy = %{
      format: 2,
      generator: WorldGenerator.legacy_identity(config()),
      seed: 9,
      plugins: %{"game" => "0.2.0"},
      blocks: @blocks,
      chunks: %{"-1,2,5" => %{revision: 4, data: Base.encode64(data)}}
    }

    File.write!(Path.join(dir, "world.json"), Jason.encode!(legacy))

    capture_log(fn ->
      assert {:ok, _, %{name: "default", metadata: %{seed: 9}} = world} =
               WorldSave.select(dir, "default", build(registry()))

      assert {:ok, %{chunks: chunks, clean: false}} =
               RegionSave.read(RegionSave.path(world.directory, {-1, 1}))

      assert chunks == %{{-1, 2, 5} => %{revision: 4, data: data}}
      assert world.metadata.generator.settings.borders == nil
    end)

    assert File.exists?(Path.join(dir, "world.json"))
  end

  test "an imported world keeps its terrain without settings that came later" do
    # The fingerprint that the last single-file version wrote for these settings.
    assert WorldGenerator.legacy_identity(config()) ==
             "6bececc7aae314a1f2dc81ae9d938796209d37ca65d65e19ac50d28a0942de2e"

    assert config().borders
    assert WorldGenerator.legacy_settings(config()).borders == nil
  end

  test "an old single-file world with other terrain is left alone", %{tmp_dir: dir} do
    File.write!(Path.join(dir, "world.json"), ~s({"format":1,"blocks":{"game:stone":1}}))

    log =
      capture_log(fn ->
        assert {:ok, _, %{name: "default", metadata: nil}} =
                 WorldSave.select(dir, "default", build(registry()))
      end)

    assert log =~ "world.json"
    assert File.ls!(dir) == ["world.json"]
  end
end
