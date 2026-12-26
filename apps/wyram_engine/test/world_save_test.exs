defmodule Wyram.Engine.WorldSaveTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias Wyram.Block.Ref
  alias Wyram.Character.Definition
  alias Wyram.Engine.{Characters, WorldGenerator, WorldSave}
  alias Wyram.WorldGen.{Biome, Config}

  @moduletag :tmp_dir
  @blocks %{"game:stone" => 1, "game:water" => 2}

  test "legacy and new worlds keep separate play modes across character restarts", %{tmp_dir: dir} do
    legacy = create(dir, "legacy", registry(), 77)

    open = fn name ->
      {:ok, _, world} = WorldSave.select(dir, name, build(registry()))

      start_supervised!(
        {Characters,
         name: nil,
         tick: false,
         directory: world.directory,
         definitions: [Definition.player()],
         publish: fn _ -> :ok end}
      )
    end

    first = open.("legacy")
    assert Characters.snapshot(first).play_mode == :creative
    Characters.play_mode(:survival, first)
    assert Characters.snapshot(first).play_mode == :survival
    stop_supervised!(Characters)

    second = open.("new")
    assert Characters.snapshot(second).play_mode == :creative
    create(dir, "new", registry(), 99)
    Characters.play_mode(:survival, second)
    Characters.play_mode(:creative, second)
    assert Characters.snapshot(second).play_mode == :creative
    stop_supervised!(Characters)

    assert Characters.snapshot(open.("legacy")).play_mode == :survival
    stop_supervised!(Characters)
    assert Characters.snapshot(open.("new")).play_mode == :creative
    assert {:ok, _, %{metadata: ^legacy}} = WorldSave.select(dir, "legacy", build(registry()))
  end

  test "adding a mode preserves other player data and refuses unknown formats", %{tmp_dir: dir} do
    path = Path.join(dir, "player.json")
    File.write!(path, Jason.encode!(%{format: 1, name: "Dwarf"}))
    assert WorldSave.read_play_mode(dir) == :creative
    assert :ok = WorldSave.write_play_mode(dir, :survival)
    assert %{"name" => "Dwarf", "play_mode" => "survival"} = Jason.decode!(File.read!(path))

    future = Jason.encode!(%{format: 2})
    File.write!(path, future)
    assert {:error, :invalid_player_save} = WorldSave.write_play_mode(dir, :creative)
    assert File.read!(path) == future
  end

  defp config(attrs \\ %{}) do
    stone = Ref.new!("game", "stone")

    biome =
      Biome.new!(%{
        id: "wilds",
        realm: :surface,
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

  test "a world from before the tall worlds stays as it is, and the player is told why", %{
    tmp_dir: dir
  } do
    old = registry(%{worldgen: config(%{min_y: -192, height: 512})})
    metadata = WorldSave.new(old, 1)
    generator = %{metadata.generator | algorithm: "density-2"}
    :ok = WorldSave.write(Path.join(dir, "default"), %{metadata | generator: generator})
    saved = File.read!(Path.join(dir, "default/world.json"))

    {result, log} = with_log(fn -> WorldSave.select(dir, "default", build(registry())) end)
    assert {:ok, _, %{name: "default-2", metadata: nil} = world} = result

    assert WorldSave.notices(world) == [
             "World \"default\" cannot be opened: it comes from an older version and is " <>
               "512 blocks tall. It is unchanged. You play in \"default-2\"."
           ]

    assert log =~ "512 blocks tall"
    assert File.read!(Path.join(dir, "default/world.json")) == saved
    assert File.ls!(dir) == ["default"]
  end

  test "a world from before the realms stays as it is, and the player is told why", %{
    tmp_dir: dir
  } do
    metadata = WorldSave.new(registry(), 1)
    generator = %{metadata.generator | algorithm: "density-3"}
    :ok = WorldSave.write(Path.join(dir, "default"), %{metadata | generator: generator})
    saved = File.read!(Path.join(dir, "default/world.json"))

    {result, _} = with_log(fn -> WorldSave.select(dir, "default", build(registry())) end)
    assert {:ok, _, %{name: "default-2", metadata: nil} = world} = result
    assert [notice] = WorldSave.notices(world)
    assert notice =~ "older version, before the ocean, the underworld and the skies"
    assert notice =~ "It is unchanged. You play in \"default-2\"."
    assert File.read!(Path.join(dir, "default/world.json")) == saved
  end

  test "nothing is said about a world that opens", %{tmp_dir: dir} do
    create(dir, "default", registry(), 1)
    {:ok, _, world} = WorldSave.select(dir, "default", build(registry()))
    assert WorldSave.notices(world) == []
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

  test "the single file of the first versions is left alone", %{tmp_dir: dir} do
    path = Path.join(dir, "world.json")

    for old <- [~s({"format":1,"blocks":{"game:stone":1}}), ~s({"format":2,"seed":9}), "damaged"] do
      File.write!(path, old)
      {result, log} = with_log(fn -> WorldSave.select(dir, "default", build(registry())) end)
      assert {:ok, _, %{name: "default", metadata: nil} = world} = result
      assert [notice] = WorldSave.notices(world)
      assert notice =~ "world.json"
      assert log =~ "world.json"
      assert File.read!(path) == old
      assert File.ls!(dir) == ["world.json"]
    end

    # Once a new world is saved, the old file is no news any more.
    create(dir, "default", registry(), 1)
    {:ok, _, world} = WorldSave.select(dir, "default", build(registry()))
    assert WorldSave.notices(world) == []
  end
end
