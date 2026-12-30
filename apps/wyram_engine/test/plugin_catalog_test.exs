defmodule Wyram.Engine.PluginCatalogTest do
  use ExUnit.Case, async: true

  alias Wyram.Ability.{Jump, Walk}
  alias Wyram.Block.{Ref, Submerged}
  alias Wyram.Character.{Body, Definition, Model, Pose}
  alias Wyram.Engine.{PluginCatalog, Surfaces, WorldGenerator}
  alias Wyram.Game.Config
  alias Wyram.Item
  alias Wyram.Plugin.{Declaration, SourceLocation}
  alias Wyram.WorldGen.{Biome, Feature, Terrain}
  alias Wyram.WorldGen.Config, as: WorldGenConfig

  test "world generation references are revalidated on installed catalogs" do
    grass = Ref.new!("test_game", "grass")

    biome =
      Biome.new!(%{
        id: "test",
        realm: :surface,
        surface: grass,
        soil: grass,
        rock: grass,
        water: Ref.new!("unrelated", "water")
      })

    game = %{
      game_config("test_game")
      | palette: nil,
        worldgen: WorldGenConfig.new!(%{biomes: [biome]})
    }

    packaged = package("test_game", [block("test_game", "grass", {1, 2, 3})], [], game)
    assert {:error, :invalid_game_configuration} = PluginCatalog.build([packaged])
  end

  test "a game whose waterfall is made of a liquid is refused" do
    ref = &Ref.new!("test_game", &1)
    water = block("test_game", "water", {40, 100, 220})
    flowing = Map.put(water.descriptor, :liquid, %{flow_ms: 200, max_level: 3})
    water = %{water | descriptor: %{flowing | collision: %{primitive: :none}}}

    blocks = [
      block("test_game", "grass", {1, 2, 3}),
      block("test_game", "brook", {4, 5, 6}),
      water
    ]

    ground = %{surface: ref.("grass"), soil: ref.("grass"), rock: ref.("grass")}

    build = fn block, accent ->
      fall =
        Feature.new!(%{kind: :waterfall, block: ref.(block), accent: ref.(accent), radius: 8})

      sky = Map.merge(ground, %{id: "sky", realm: :skies, features: [fall]})
      biomes = [Biome.new!(Map.merge(ground, %{id: "land", realm: :surface})), Biome.new!(sky)]
      worldgen = WorldGenConfig.new!(%{biomes: biomes})
      game = %{game_config("test_game") | palette: nil, worldgen: worldgen}
      PluginCatalog.build([package("test_game", blocks, [], game)])
    end

    assert {:ok, _} = build.("brook", "brook")

    for {block, accent, setting} <- [{"water", "brook", "block:"}, {"brook", "water", "accent:"}] do
      assert {:error, {:liquid_waterfall, message}} = build.(block, accent)

      assert message =~
               "plugin test_game, biome sky, features: number 1 (kind: :waterfall, salt: 1): " <>
                 "#{setting} is test_game:water, but a waterfall takes no liquid"
    end
  end

  test "the surface of a block reaches the collision, and a wrong one is rejected" do
    sides = %{top: 0.5, bottom: 0.0, north: 0.0, south: 0.0, east: 0.0, west: 0.25}
    bouncy = %{sides | top: 0.75, west: 0.0}
    glass = block("test_game", "glass", {200, 220, 230})
    glass = put_in(glass, [:descriptor, :surface], %{slipperiness: sides, bounciness: bouncy})
    blocks = [block("test_game", "grass", {1, 2, 3}), glass]
    packaged = package("test_game", blocks, [], game_config("test_game"))
    assert {:ok, registry} = PluginCatalog.build([packaged])

    touches = registry.surfaces[registry.blocks["test_game:glass"]]
    assert %{block: "test_game:glass", side: :top, slipperiness: 0.5} = touches.top
    assert touches.west.slipperiness == 0.25
    assert touches.top.bounciness == 0.75 and touches.west.bounciness == 0.0
    grass = registry.surfaces[registry.blocks["test_game:grass"]]
    assert %{block: "test_game:grass", side: :north, slipperiness: slipperiness} = grass.north
    assert slipperiness == 0.0
    assert grass.top.bounciness == 0.0

    # Hooks hold unless the block refuses them.
    assert touches.top.hooks and grass.north.hooks
    slick = put_in(glass, [:descriptor, :surface, :hooks], false)
    packaged = package("test_game", [hd(blocks), slick], [], game_config("test_game"))
    assert {:ok, registry} = PluginCatalog.build([packaged])
    touches = registry.surfaces[registry.blocks["test_game:glass"]]
    assert %{hooks: false, slipperiness: 0.5} = touches.top
    refute touches.west.hooks
    # Clients hear about those, for the hint at the crosshair.
    assert Surfaces.refusing_hooks(registry.surfaces) == [registry.blocks["test_game:glass"]]

    for wrong <- [
          %{},
          %{hooks: false},
          %{slipperiness: sides, bounciness: bouncy, hooks: 0},
          %{slipperiness: sides, bounciness: bouncy, slowing: 1.0},
          %{slipperiness: sides},
          %{slipperiness: 0.5, bounciness: bouncy},
          %{slipperiness: %{sides | top: 2.0}, bounciness: bouncy},
          %{slipperiness: sides, bounciness: %{bouncy | top: 1.0}},
          %{slipperiness: Map.delete(sides, :top), bounciness: bouncy},
          %{slipperiness: sides, bounciness: bouncy, stickiness: sides}
        ] do
      broken = put_in(glass, [:descriptor, :surface], wrong)
      packaged = package("test_game", [hd(blocks), broken], [], game_config("test_game"))
      assert {:error, :unsupported_block_descriptor} = PluginCatalog.build([packaged])
    end
  end

  test "liquid variants keep logical identities across registry growth and save reload" do
    liquid = block("test_game", "water", {40, 100, 220})

    liquid = %{
      liquid
      | descriptor: %{
          geometry: %{primitive: :cube},
          collision: %{primitive: :none},
          material: %{color: {40, 100, 220}, mode: :blended, opacity: 160},
          liquid: %{flow_ms: 200, max_level: 3}
        }
    }

    blocks = [block("test_game", "grass", {1, 2, 3}), liquid]
    packaged = package("test_game", blocks, [], game_config("test_game"))
    assert {:ok, registry} = PluginCatalog.build([packaged])
    source = registry.blocks["test_game:water"]
    falling = registry.blocks["test_game:water#falling"]
    assert registry.liquids[falling].source == source
    assert registry.liquids[falling].falling
    assert length(registry.noncolliding) == 5
    assert registry.render[registry.blocks["test_game:water#flow_3"]].height == 0.25
    assert map_size(registry.placeable) == 2

    grown =
      package(
        "test_game",
        [block("test_game", "amber", {9, 8, 7}) | blocks],
        [],
        game_config("test_game")
      )

    assert {:ok, reloaded} = PluginCatalog.build([grown], saved_block_ids: registry.blocks)
    assert Map.take(reloaded.blocks, Map.keys(registry.blocks)) == registry.blocks

    assert {:error, :invalid_saved_block_ids} =
             PluginCatalog.build([packaged],
               saved_block_ids: %{"test_game:water#flow_9" => 12}
             )
  end

  test "a liquid of an unknown plugin submerges old blocks without moving a saved number" do
    rails =
      package("rails", [block("rails", "grass", {1, 2, 3}), rail()], [], game_config("rails"))

    assert {:ok, before} = PluginCatalog.build([rails])
    refute Enum.any?(before.blocks, fn {name, _} -> name =~ "#in_" end)

    sea = package("sea", [liquid("sea", "brine")], [], nil)
    assert {:ok, wet} = PluginCatalog.build([rails, sea], saved_block_ids: before.blocks)
    assert Map.take(wet.blocks, Map.keys(before.blocks)) == before.blocks
    id = Map.fetch!(wet.blocks, "rails:rail#in_sea:brine")
    assert id > before.blocks |> Map.values() |> Enum.max()

    # Nobody can choose it. Clients still need its color and what it looks like.
    refute id in Map.values(wet.placeable)
    refute is_map_key(wet.icons, id)
    assert wet.colors[id] == [40, 100, 220]
    assert wet.render[id].block == wet.blocks["rails:rail"]

    # The world opens again with these names, also when more plugins come.
    magma = package("deep", [liquid("deep", "magma")], [], nil)
    assert {:ok, more} = PluginCatalog.build([magma, sea, rails], saved_block_ids: wet.blocks)
    assert Map.take(more.blocks, Map.keys(wet.blocks)) == wet.blocks
    assert is_map_key(more.blocks, "rails:rail#in_deep:magma")

    for name <- ["rails:rail#in_brine", "rails:rail#in_sea:", "rails:rail#in_sea:brine#falling"] do
      assert {:error, :invalid_saved_block_ids} =
               PluginCatalog.build([rails, sea], saved_block_ids: %{name => 12})
    end
  end

  test "a biome can name a thin block in a liquid, and nothing else in one" do
    ref = &Ref.new!("rails", &1)
    ground = %{surface: ref.("grass"), soil: ref.("grass"), rock: ref.("grass")}
    blocks = [block("rails", "grass", {1, 2, 3}), rail(), liquid("rails", "brine")]

    build = fn block, liquid ->
      reed = %Submerged{block: ref.(block), liquid: ref.(liquid)}
      reed = Feature.new!(%{kind: :cactus, block: reed, accent: reed})
      sea = Map.merge(ground, %{id: "sea", realm: :ocean, water: ref.("brine"), features: [reed]})
      biomes = [Biome.new!(Map.merge(ground, %{id: "land", realm: :surface})), Biome.new!(sea)]
      worldgen = WorldGenConfig.new!(%{biomes: biomes})
      game = %{game_config("rails") | palette: nil, worldgen: worldgen}
      PluginCatalog.build([package("rails", blocks, [], game)])
    end

    assert {:ok, registry} = build.("rail", "brine")
    settings = WorldGenerator.describe(registry.worldgen, nil, registry.blocks).settings
    sea = Enum.find(settings.biomes, &(&1.features != []))
    id = registry.blocks["rails:rail#in_rails:brine"]
    assert [%{block: ^id, accent: ^id}] = sea.features

    for {block, liquid} <- [{"grass", "brine"}, {"rail", "grass"}, {"brine", "brine"}] do
      assert {:error, {:invalid_submerged_block, message}} = build.(block, liquid)

      assert message =~
               "plugin rails, biome sea, features: number 1 (kind: :cactus, salt: 1): " <>
                 "block: is rails:#{block} in rails:#{liquid}, but only a thin block can stand " <>
                 "in a liquid, and only in a liquid"
    end

    assert {:error, :invalid_game_configuration} = build.("rail", "nothing")
  end

  defp rail do
    shape = %{primitive: :connecting, width: 4, holds: ["rails:rail"]}

    block("rails", "rail", {9, 8, 7})
    |> put_in([:descriptor, :geometry], shape)
    |> put_in([:descriptor, :collision], %{primitive: :connecting})
    |> put_in([:descriptor, :tags], ["rails:rail"])
    |> put_in([:descriptor, :material, :icon], :binary.copy(<<5>>, 1024))
  end

  defp liquid(plugin, name) do
    block(plugin, name, {40, 100, 220})
    |> put_in([:descriptor, :collision], %{primitive: :none})
    |> put_in([:descriptor, :liquid], %{flow_ms: 200, max_level: 3})
  end

  test "builds current block and color tables from compiled descriptors" do
    package =
      package(
        "test_game",
        [block("test_game", "grass", {12, 34, 56})],
        [],
        game_config("test_game")
      )

    assert {:ok, registry} = PluginCatalog.build([package])
    assert registry.blocks == %{"test_game:grass" => 1}
    assert registry.colors == %{1 => [12, 34, 56]}
    assert registry.palette == [1, 1, 1]
    assert registry.character_definitions == [Definition.player()]
  end

  test "drawings reach every state of a block, and plain blocks have none" do
    pixels = :binary.copy(<<1, 2, 3>>, 64)
    drawings = [{3, pixels}, {1, :binary.copy(<<9>>, 192)}]
    face = [{1, pixels}]
    texture = %{upright: true, motion: 0.5, top: face, side: drawings, bottom: face}

    water =
      block("test_game", "water", {1, 2, 3})
      |> put_in([:descriptor, :material, :texture], texture)
      |> put_in([:descriptor, :material, :icon], :binary.copy(<<5>>, 1024))
      |> put_in([:descriptor, :collision], %{primitive: :none})
      |> put_in([:descriptor, :liquid], %{flow_ms: 200, max_level: 1})

    bark =
      block("test_game", "bark", {1, 2, 3})
      |> put_in(
        [:descriptor, :material, :texture],
        Map.put(texture, :afterglow, [{1, 2, 3}])
      )

    stone = block("test_game", "stone", {4, 5, 6})
    grass = block("test_game", "grass", {4, 5, 6})
    package = package("test_game", [water, bark, stone, grass], [], game_config("test_game"))
    assert {:ok, registry} = PluginCatalog.build([package])

    assert {%{afterglow: [[1, 2, 3]]} = lasting, textures} =
             Map.pop!(registry.textures, registry.blocks["test_game:bark"])

    assert JSON.encode!(lasting) =~ ~s("afterglow":[[1,2,3]])

    states = for {"test_game:water" <> _, id} <- registry.blocks, do: id
    assert length(states) == 3
    assert Enum.sort(Map.keys(textures)) == Enum.sort(states)

    # Only blocks that a player can hold need a picture.
    assert [{id, icon}] = Map.to_list(registry.icons)
    assert id == registry.blocks["test_game:water"]
    assert Base.decode64!(icon) == :binary.copy(<<5>>, 1024)

    for id <- states do
      wire = textures[id]
      refute Map.has_key?(wire, :afterglow)
      assert %{upright: true, motion: 0.5} = wire
      assert %{side: [[3, first], [1, _]], top: [[1, first]]} = wire
      assert Base.decode64!(first) == pixels
      assert JSON.encode!(wire)
    end
  end

  test "requires explicit game selection when multiple compiled game configs are installed" do
    one =
      package("game_one", [block("game_one", "grass", {1, 2, 3})], [], game_config("game_one"))

    two =
      package("game_two", [block("game_two", "grass", {4, 5, 6})], [], game_config("game_two"))

    assert {:error, :ambiguous_game_configuration} = PluginCatalog.build([one, two])
    assert {:ok, registry} = PluginCatalog.build([one, two], game: "game_two")
    assert registry.palette == [2, 2, 2]
  end

  test "checks missing, self, duplicate, and cyclic installed dependencies" do
    a =
      package("game_a", [block("game_a", "stone", {1, 2, 3})], ["game_b"], game_config("game_a"))

    b = package("game_b", [block("game_b", "stone", {1, 2, 3})], ["game_a"])

    assert {:error, :cyclic_plugin_dependencies} = PluginCatalog.build([a, b], game: "game_a")

    assert {:error, :missing_dependency} =
             PluginCatalog.build([package("game_a", [], ["absent"], game_config("game_a"))])

    assert {:error, :self_dependency} =
             PluginCatalog.build([package("game_a", [], ["game_a"], game_config("game_a"))])

    duplicate = package("game_a", [], [], game_config("game_a"))

    assert {:error, :duplicate_plugin_id} =
             PluginCatalog.build([package("game_a", [], [], game_config("game_a")), duplicate])

    assert {:error, :duplicate_dependency} =
             PluginCatalog.build([
               package("game_a", [], ["game_b", "game_b"], game_config("game_a")),
               package("game_b", [], [])
             ])
  end

  test "dependency order is dependency-first and shared owned modules are rejected" do
    base = package("base", [block("base", "grass", {8, 9, 10})], [], game_config("base"))
    addon = package("addon", [block("addon", "gem", {11, 12, 13})], ["base"])
    addon = with_owned_module(addon, hd(base.catalog.catalog.blocks).module)

    addon =
      put_in(addon.catalog.dependency_interfaces["base"], fingerprint(base.catalog.interface))

    assert {:error, :module_ownership_collision} =
             PluginCatalog.build([addon, base], game: "base")

    addon = package("addon", [block("addon", "gem", {11, 12, 13})], ["base"])

    addon =
      put_in(addon.catalog.dependency_interfaces["base"], fingerprint(base.catalog.interface))

    assert {:ok, registry} = PluginCatalog.build([addon, base], game: "base")
    assert registry.package_order == ["base", "addon"]
  end

  test "rejects stale dependency interface fingerprints" do
    dependency = package("base", [block("base", "stone", {8, 9, 10})], [], game_config("base"))
    addon = package("addon", [block("addon", "gem", {11, 12, 13})], ["base"])

    addon =
      put_in(
        addon.catalog.dependency_interfaces["base"],
        fingerprint(dependency.catalog.interface)
      )

    stale = put_in(addon.catalog.dependency_interfaces["base"], String.duplicate("0", 64))

    assert {:error, :stale_dependency_interface} =
             PluginCatalog.build([dependency, stale], game: "base")
  end

  test "validates artifact identity, module ownership, and backend descriptors" do
    valid = package("game", [block("game", "grass", {2, 3, 4})], [], game_config("game"))
    bad_magic = put_in(valid.catalog.magic, :other)
    assert {:error, :invalid_plugin_catalog} = PluginCatalog.build([bad_magic])

    bad_fingerprint = put_in(valid.catalog.interface_fingerprint, String.duplicate("0", 64))
    assert {:error, :stale_plugin_interface} = PluginCatalog.build([bad_fingerprint])

    bad_identity = put_in(valid.catalog.plugin.id, "other")
    assert {:error, :catalog_identity_mismatch} = PluginCatalog.build([bad_identity])

    bad_module =
      update_in(valid.catalog.catalog.blocks, fn [block | rest] ->
        [%{block | module: "Elixir.WyramMods.Other.Block"} | rest]
      end)

    bad_module =
      put_in(bad_module.catalog.interface.compiled_blocks, bad_module.catalog.catalog.blocks)

    bad_module = refresh_fingerprint(bad_module)

    assert {:error, :invalid_catalog_ownership} = PluginCatalog.build([bad_module])

    unsupported =
      update_in(valid.catalog.catalog.blocks, fn [block | rest] ->
        descriptor = put_in(block.descriptor.geometry.primitive, :slab)
        [%{block | descriptor: descriptor} | rest]
      end)

    unsupported =
      put_in(unsupported.catalog.interface.compiled_blocks, unsupported.catalog.catalog.blocks)

    unsupported = refresh_fingerprint(unsupported)

    assert {:error, :unsupported_block_descriptor} = PluginCatalog.build([unsupported])

    wrong_kind =
      update_in(valid.catalog.catalog.blocks, fn [block | rest] ->
        [%{block | kind: :item} | rest]
      end)

    wrong_kind =
      put_in(wrong_kind.catalog.interface.compiled_blocks, wrong_kind.catalog.catalog.blocks)

    wrong_kind = refresh_fingerprint(wrong_kind)

    assert {:error, :invalid_catalog_ownership} = PluginCatalog.build([wrong_kind])
  end

  test "requires the fingerprinted compiled blocks to match the catalog blocks" do
    valid = package("game", [block("game", "grass", {2, 3, 4})], [], game_config("game"))

    changed =
      update_in(valid.catalog.interface.compiled_blocks, fn [block | rest] ->
        [%{block | descriptor: put_in(block.descriptor.material.color, {9, 8, 7})} | rest]
      end)

    changed =
      put_in(changed.catalog.interface_fingerprint, fingerprint(changed.catalog.interface))

    assert {:error, :invalid_catalog_interface} = PluginCatalog.build([changed])
  end

  test "treats authored declaration data as opaque compiler output" do
    package = package("game", [block("game", "grass", {12, 34, 56})], [], game_config("game"))

    opaque_data =
      Base.decode64!(
        "g2gCdxlvcGFxdWVfY29tcGlsZV9kYXRhX2FscGhhdxhvcGFxdWVfY29tcGlsZV9kYXRhX2JldGE="
      )

    package = put_in(package.catalog.interface.compile_data, opaque_data)
    refute Map.has_key?(package.catalog.interface, :plugins)

    package =
      put_in(package.catalog.interface_fingerprint, fingerprint(package.catalog.interface))

    assert {:ok, registry} = PluginCatalog.build([package])
    assert registry.colors == %{1 => [12, 34, 56]}
  end

  test "requires declaration summaries to match each registered block identity" do
    valid = package("game", [block("game", "grass", {2, 3, 4})], [], game_config("game"))

    wrong_id =
      update_in(valid.catalog.interface.declarations, fn [declaration] ->
        [%{declaration | local_id: "another_block"}]
      end)
      |> refresh_fingerprint()

    assert {:error, :invalid_catalog_ownership} = PluginCatalog.build([wrong_id])

    wrong_role =
      update_in(valid.catalog.interface.declarations, fn [declaration] ->
        [%{declaration | role: :template}]
      end)
      |> refresh_fingerprint()

    assert {:error, :invalid_catalog_interface} = PluginCatalog.build([wrong_role])

    wrong_source =
      update_in(valid.catalog.interface.declarations, fn [declaration] ->
        [%{declaration | source: %SourceLocation{file: "", line: 0}}]
      end)
      |> refresh_fingerprint()

    assert {:error, :invalid_catalog_interface} = PluginCatalog.build([wrong_source])

    wrong_module =
      update_in(valid.catalog.interface.declarations, fn [declaration] ->
        [%{declaration | module: Module.concat([WyramMods, Game, Game])}]
      end)
      |> refresh_fingerprint()

    assert {:error, :invalid_catalog_ownership} = PluginCatalog.build([wrong_module])
  end

  test "requires one unique registered declaration per compiled block" do
    valid = package("game", [block("game", "grass", {2, 3, 4})], [], game_config("game"))
    other_module = Module.concat([WyramMods, Game, Game])
    assert Atom.to_string(other_module) in valid.catalog.interface.modules
    assert Map.has_key?(valid.catalog.interface.module_hashes, Atom.to_string(other_module))

    extra = %Declaration{
      plugin_id: "game",
      local_id: "orphan",
      module: other_module,
      kind: :block,
      role: :registered,
      source: %SourceLocation{file: "extra.ex", line: 2, column: 1},
      entries: []
    }

    extra_summary =
      update_in(valid.catalog.interface.declarations, &(&1 ++ [extra]))
      |> refresh_fingerprint()

    assert {:error, :invalid_catalog_ownership} = PluginCatalog.build([extra_summary])

    duplicate_id = %{extra | local_id: "grass"}

    duplicate_summary =
      update_in(valid.catalog.interface.declarations, &(&1 ++ [duplicate_id]))
      |> refresh_fingerprint()

    assert {:error, :invalid_catalog_ownership} = PluginCatalog.build([duplicate_summary])
  end

  test "requires compile data to be bounded uncompressed ETF bytes" do
    valid = package("game", [block("game", "grass", {2, 3, 4})], [], game_config("game"))

    for compile_data <- [nil, <<131, 80, 0>>, <<0, 1>>] do
      invalid =
        put_in(valid.catalog.interface.compile_data, compile_data) |> refresh_fingerprint()

      assert {:error, :invalid_catalog_interface} = PluginCatalog.build([invalid])
    end

    oversized =
      put_in(
        valid.catalog.interface.compile_data,
        :binary.copy(<<131, 106>>, 8 * 1024 * 1024 + 1)
      )
      |> refresh_fingerprint()

    assert {:error, :invalid_catalog_interface} = PluginCatalog.build([oversized])
  end

  test "rejects a changed compiled game that no longer matches its interface fingerprint" do
    valid = package("game", [block("game", "grass", {2, 3, 4})], [], game_config("game"))
    game_config = valid.catalog.catalog.game
    [player] = game_config.characters
    changed_game = %{game_config | characters: [put_in(player.body.radius, 0.3)]}
    assert :ok = Config.validate(changed_game)
    changed = put_in(valid.catalog.catalog.game, changed_game)

    assert {:error, :invalid_catalog_interface} = PluginCatalog.build([changed])
  end

  test "game palette references must resolve to registered block identities" do
    valid = package("game", [block("game", "grass", {1, 2, 3})], [], game_config("game"))
    missing_ref = Ref.new!("game", "missing")
    game = put_in(valid.catalog.catalog.game.palette.surface, missing_ref)
    invalid_game = with_compiled_game(valid, game)
    assert {:error, :invalid_game_configuration} = PluginCatalog.build([invalid_game])
  end

  test "game palette references require a direct declared plugin dependency" do
    game = package("game", [block("game", "grass", {1, 2, 3})], [], game_config("game"))
    addon = package("addon", [block("addon", "grass", {4, 5, 6})], [])
    ref = Ref.new!("addon", "grass")
    external_config = game.catalog.catalog.game
    external_config = put_in(external_config.palette.surface, ref)
    external_config = put_in(external_config.palette.soil, ref)
    external_config = put_in(external_config.palette.rock, ref)
    external = with_compiled_game(game, external_config)

    assert {:error, :invalid_game_configuration} =
             PluginCatalog.build([external, addon], game: "game")
  end

  test "all installed game configurations are validated and stale saved names are rejected" do
    selected =
      package("selected", [block("selected", "grass", {1, 2, 3})], [], game_config("selected"))

    invalid_other =
      package("other", [block("other", "grass", {4, 5, 6})], [], game_config("other"))

    missing = Ref.new!("missing", "grass")
    invalid_config = invalid_other.catalog.catalog.game
    invalid_config = put_in(invalid_config.palette.surface, missing)
    invalid_config = put_in(invalid_config.palette.soil, missing)
    invalid_config = put_in(invalid_config.palette.rock, missing)
    invalid_other = with_compiled_game(invalid_other, invalid_config)

    assert {:error, :invalid_game_configuration} =
             PluginCatalog.build([selected, invalid_other], game: "selected")

    assert {:error, :invalid_saved_block_ids} =
             PluginCatalog.build([selected],
               game: "selected",
               saved_block_ids: %{"stale:grass" => 9}
             )
  end

  test "preserves valid saved IDs and rejects malformed or exhausted mappings" do
    package =
      package(
        "game",
        [
          block("game", "dirt", {1, 1, 1}),
          block("game", "grass", {2, 2, 2}),
          block("game", "stone", {3, 3, 3})
        ],
        [],
        game_config("game")
      )

    assert {:ok, registry} =
             PluginCatalog.build([package], saved_block_ids: %{"game:stone" => 17})

    assert registry.blocks == %{"game:dirt" => 18, "game:grass" => 19, "game:stone" => 17}

    assert {:error, :invalid_saved_block_ids} =
             PluginCatalog.build([package],
               saved_block_ids: %{"game:dirt" => 1, "game:stone" => 1}
             )

    assert {:error, :invalid_saved_block_ids} =
             PluginCatalog.build([package], saved_block_ids: %{"game:dirt" => 0})

    assert {:error, :block_id_capacity_exceeded} =
             PluginCatalog.build([package], saved_block_ids: %{"game:stone" => 65_535})
  end

  test "binds the fingerprinted interface entry to the package entry" do
    valid =
      package(
        "entry_test",
        [block("entry_test", "grass", {1, 2, 3})],
        [],
        game_config("entry_test")
      )

    changed =
      valid
      |> put_in([:catalog, :interface, :entry], "Elixir.WyramMods.Other")
      |> refresh_fingerprint()

    assert {:error, :catalog_identity_mismatch} = PluginCatalog.build([changed])
  end

  test "compiled content is registered by kind and validated even when unused by the game" do
    package = package("game", [block("game", "grass", {1, 2, 3})], [], game_config("game"))
    module = "Elixir.Forest.Shaping.Hills"
    package = with_owned_module(package, module)

    content = %{
      id: "game:hills",
      plugin_id: "game",
      local_id: "hills",
      kind: :shaping,
      module: module,
      data: Terrain.new!(%{}),
      references: []
    }

    package = with_content(package, [content])
    assert {:ok, registry} = PluginCatalog.build([package])
    assert registry.content[{:shaping, "game:hills"}] == content.data

    invalid = %{content | data: %{content.data | roughness: -1}}

    assert {:error, :invalid_content_catalog} =
             PluginCatalog.build([with_content(package, [invalid])])

    assert {:error, :invalid_content_catalog} =
             PluginCatalog.build([with_content(package, [content, content])])
  end

  test "every block is an item, and a declared one takes its place only if it names it" do
    blocks = [block("game", "grass", {1, 2, 3}), block("game", "stone", {4, 5, 6})]
    package = package("game", blocks, [], game_config("game"))
    module = "Elixir.Forest.Items.Grass"
    package = with_owned_module(package, module)
    grass = hd(blocks)

    record = %{
      id: "game:grass",
      plugin_id: "game",
      local_id: "grass",
      kind: :item,
      module: module,
      data: %Item{id: "game:grass", stack: 16, traits: [%Item.Places{block: "game:grass"}]},
      references: [%{id: grass.id, plugin_id: "game", kind: :block, module: grass.module}]
    }

    stone = %Item{id: "game:stone", traits: [%Item.Places{block: "game:stone"}]}
    assert {:ok, %{items: items, placeable: placeable}} = PluginCatalog.build([package])
    assert items == [%{record.data | stack: 128}, stone]
    numbers = %{block: placeable, weapon: %{}, gadget: %{}}

    assert Item.to_wire(stone, numbers) == %{
             id: "game:stone",
             name: "Stone",
             stack: 128,
             look: nil,
             places: placeable["game:stone"],
             strikes: nil,
             worn: nil
           }

    assert {:ok, %{items: [item, ^stone]}} =
             PluginCatalog.build([with_content(package, [record])])

    assert item == record.data

    # An installed package could say anything.
    elsewhere = put_in(record.data.traits, [%Item.Places{block: "game:stone"}])
    many = put_in(record.data.stack, 129)
    hidden = %{record | references: [], data: %{record.data | traits: [], look: <<0::8192>>}}

    for invalid <- [elsewhere, many, hidden, %{record | references: []}] do
      assert {:error, :invalid_content_catalog} =
               PluginCatalog.build([with_content(package, [invalid])])
    end
  end

  test "a creature can use abilities of its own plugin and of direct dependencies only" do
    ability = "Elixir.Reef.Abilities.Drift"
    drift = %{__struct__: String.to_atom(ability), speed: 1.0}
    reef = package("reef", [block("reef", "coral", {1, 2, 3})], []) |> with_owned_module(ability)

    model = %{
      id: "game:fish",
      plugin_id: "game",
      local_id: "fish",
      kind: :model,
      module: "Elixir.Forest.Models.Fish",
      data: %{Model.fallback() | id: "game:fish"},
      references: []
    }

    fish = %{
      model
      | kind: :character,
        module: "Elixir.Forest.Characters.Fish",
        data: %Definition{id: "game:fish", model: "game:fish", body: %Body{}, abilities: [drift]},
        references: [Map.take(model, [:id, :plugin_id, :kind, :module])]
    }

    game = fn dependencies ->
      [model, fish]
      |> Enum.reduce(
        package("game", [block("game", "grass", {1, 2, 3})], dependencies, game_config("game")),
        &with_owned_module(&2, &1.module)
      )
      |> with_content([fish, model])
      |> put_in(
        [:catalog, :dependency_interfaces],
        Map.new(dependencies, &{&1, fingerprint(reef.catalog.interface)})
      )
    end

    assert {:ok, _} = PluginCatalog.build([reef, game.(["reef"])])
    assert {:error, :invalid_content_catalog} = PluginCatalog.build([reef, game.([])])

    # The module isn't loaded here, so nobody can say that the settings are right.
    assert {:error, {:invalid_ability, message}} =
             PluginCatalog.check_abilities([reef, game.(["reef"])])

    assert message =~ "game:fish: Reef.Abilities.Drift is not an ability"
  end

  test "a creature of built-in abilities is registered, and changed settings are rejected" do
    package = package("game", [block("game", "grass", {1, 2, 3})], [], game_config("game"))

    model = %{
      id: "game:dwarf",
      plugin_id: "game",
      local_id: "dwarf",
      kind: :model,
      module: "Elixir.Forest.Models.Dwarf",
      data: %{Model.fallback() | id: "game:dwarf"},
      references: []
    }

    hero = %{
      id: "game:hero",
      plugin_id: "game",
      local_id: "hero",
      kind: :character,
      module: "Elixir.Forest.Characters.Hero",
      data: %Definition{
        id: "game:hero",
        model: "game:dwarf",
        body: %Body{},
        abilities: [%Jump{}, %Walk{}]
      },
      references: [Map.take(model, [:id, :plugin_id, :kind, :module])]
    }

    package = Enum.reduce([model, hero], package, &with_owned_module(&2, &1.module))
    assert {:ok, registry} = PluginCatalog.build([with_content(package, [hero, model])])
    assert registry.content[{:character, "game:hero"}] == hero.data

    for data <- [
          %{hero.data | abilities: [%Walk{walk_speed: -1}]},
          %{hero.data | abilities: [Map.put(%Walk{}, :extra, 1)]},
          %{hero.data | abilities: [%Walk{}, %Walk{}]},
          %{hero.data | body: %Body{radius: 50}},
          %{hero.data | body: nil}
        ] do
      assert {:error, :invalid_content_catalog} =
               PluginCatalog.build([with_content(package, [%{hero | data: data}, model])])
    end
  end

  test "poses are registered with the creature that names them, and changed ones are rejected" do
    package = package("game", [block("game", "grass", {1, 2, 3})], [], game_config("game"))
    link = &Map.take(&1, [:id, :plugin_id, :kind, :module])

    model = %{
      id: "game:dwarf",
      plugin_id: "game",
      local_id: "dwarf",
      kind: :model,
      module: "Elixir.Forest.Models.Dwarf",
      data: %{Model.fallback() | id: "game:dwarf"},
      references: []
    }

    pose = %{
      model
      | id: "game:hang",
        local_id: "hang",
        kind: :pose,
        module: "Elixir.Forest.Poses.Hang",
        data: Pose.new!(%{id: "game:hang", frames: [{0.0, %{left_arm: 170}}]})
    }

    hero = %{
      model
      | id: "game:hero",
        local_id: "hero",
        kind: :character,
        module: "Elixir.Forest.Characters.Hero",
        data: %Definition{
          id: "game:hero",
          model: "game:dwarf",
          body: %Body{},
          abilities: [%Walk{}],
          poses: %{"hang" => "game:hang"}
        },
        references: [link.(model), link.(pose)]
    }

    package = Enum.reduce([model, pose, hero], package, &with_owned_module(&2, &1.module))
    build = &PluginCatalog.build([with_content(package, &1)])
    assert {:ok, registry} = build.([hero, model, pose])
    assert registry.content[{:pose, "game:hang"}] == pose.data

    [frame] = pose.data.frames

    wrong = [
      %{pose.data | length: 0},
      %{pose.data | loop: :backwards},
      %{pose.data | id: "game:other"},
      %{pose.data | frames: []},
      %{pose.data | frames: [%{frame | joints: %{"left_arm" => [999, 0, 0]}}]},
      %{pose.data | frames: [%{frame | joints: %{"tail" => [9, 0, 0]}}]},
      %{pose.data | frames: [Map.put(frame, :extra, 1)]},
      Map.put(pose.data, :extra, 1)
    ]

    for data <- wrong do
      assert {:error, :invalid_content_catalog} = build.([hero, model, %{pose | data: data}])
    end

    for poses <- [%{}, %{"hang" => "game:none"}, %{hang: "game:hang"}] do
      changed = %{hero | data: %{hero.data | poses: poses}}
      assert {:error, :invalid_content_catalog} = build.([changed, model, pose])
    end
  end

  test "runtime rejects changed typed bindings despite a refreshed interface fingerprint" do
    grass = block("game", "grass", {1, 2, 3})
    stone = block("game", "stone", {4, 5, 6})
    package = package("game", [grass, stone], [], game_config("game"))
    module = "Elixir.Forest.Biomes.Woodland"
    package = with_owned_module(package, module)
    ref = Ref.new!("game", "grass")

    content = %{
      id: "game:woodland",
      plugin_id: "game",
      local_id: "woodland",
      kind: :biome,
      module: module,
      data:
        Biome.new!(%{id: "game:woodland", realm: :surface, surface: ref, soil: ref, rock: ref}),
      references: [%{id: grass.id, plugin_id: "game", kind: :block, module: grass.module}]
    }

    assert {:ok, _registry} = PluginCatalog.build([with_content(package, [content])])

    changed_data = put_in(content.data.surface, Ref.new!("game", "stone"))
    wrong_kind = put_in(content.references, [%{hd(content.references) | kind: :shaping}])
    wrong_owner = put_in(content.references, [%{hd(content.references) | module: stone.module}])

    for invalid <- [changed_data, wrong_kind, wrong_owner, %{content | references: []}] do
      assert {:error, :invalid_content_catalog} =
               PluginCatalog.build([with_content(package, [invalid])])
    end

    mismatch = with_content(package, [content]) |> put_in([:catalog, :catalog, :content], [])
    assert {:error, :invalid_catalog_interface} = PluginCatalog.build([mismatch])
  end

  defp with_content(package, content) do
    package
    |> put_in([:catalog, :catalog, :content], content)
    |> put_in([:catalog, :interface, :compiled_content], content)
    |> refresh_fingerprint()
  end

  defp package(id, blocks, dependencies, game_config \\ nil) do
    entry = "Elixir.WyramMods.#{Macro.camelize(id)}"
    block_modules = Enum.map(blocks, & &1.module)
    game_provider = if game_config, do: entry <> ".Game", else: nil

    modules =
      Enum.sort(
        Enum.uniq([entry | block_modules] ++ if(game_provider, do: [game_provider], else: []))
      )

    interface = %{
      id: id,
      entry: entry,
      dependencies: dependencies,
      compile_data:
        Base.decode64!(
          "g2gCdxlvcGFxdWVfY29tcGlsZV9kYXRhX2FscGhhdxhvcGFxdWVfY29tcGlsZV9kYXRhX2JldGE="
        ),
      declarations:
        Enum.map(blocks, fn block ->
          %Declaration{
            plugin_id: id,
            local_id: block.local_id,
            module: String.to_atom(block.module),
            kind: :block,
            role: :registered,
            source: %SourceLocation{file: block.source.file, line: block.source.line},
            entries: []
          }
        end),
      providers: if(game_provider, do: [game_provider], else: []),
      modules: modules,
      game: game_provider,
      compiled_game: game_config,
      compiled_content: [],
      compiled_blocks: blocks,
      module_hashes: Map.new(modules, &{&1, String.duplicate("a", 64)})
    }

    artifact = %{
      magic: :wyram_plugin_catalog,
      plugin: %{
        id: id,
        entry: entry,
        dependencies: dependencies,
        owned_modules: modules,
        provider_modules: if(game_provider, do: [game_provider], else: []),
        game: game_provider
      },
      catalog: %{
        id: id,
        dependencies: dependencies,
        blocks: blocks,
        content: [],
        game: game_config
      },
      interface: interface,
      interface_fingerprint: fingerprint(interface),
      dependency_interfaces: %{}
    }

    manifest = %{
      "id" => id,
      "version" => "0.1.0",
      "otp" => System.otp_release(),
      "elixir" => "1.20",
      "entry" => entry,
      "modules" => modules,
      "dependencies" => dependencies,
      "catalog" => "catalog.term",
      "catalog_sha256" => String.duplicate("b", 64)
    }

    %{path: id <> ".wyrplug", manifest: manifest, catalog: artifact}
  end

  defp block(plugin_id, local_id, color) do
    module = "Elixir.WyramMods.#{Macro.camelize(plugin_id)}.Blocks.#{Macro.camelize(local_id)}"

    %{
      id: plugin_id <> ":" <> local_id,
      plugin_id: plugin_id,
      local_id: local_id,
      module: module,
      kind: :block,
      descriptor: %{
        geometry: %{primitive: :cube},
        collision: %{primitive: :cube},
        material: %{color: color, mode: :opaque}
      },
      source: %{file: "blocks.ex", line: 2, column: 1, module: nil}
    }
  end

  defp game_config(plugin_id) do
    Config.new!(%{
      palette: palette(plugin_id)
    })
  end

  defp fingerprint(interface) do
    interface
    |> then(&:erlang.term_to_binary(&1, [:deterministic]))
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp refresh_fingerprint(package),
    do: put_in(package.catalog.interface_fingerprint, fingerprint(package.catalog.interface))

  defp with_compiled_game(package, game_config) do
    package
    |> put_in([:catalog, :catalog, :game], game_config)
    |> put_in([:catalog, :interface, :compiled_game], game_config)
    |> refresh_fingerprint()
  end

  defp with_owned_module(package, module) do
    modules = Enum.sort([module | package.manifest["modules"]])
    package = put_in(package.manifest["modules"], modules)
    package = put_in(package.catalog.plugin.owned_modules, modules)
    package = put_in(package.catalog.interface.modules, modules)
    package = put_in(package.catalog.interface.module_hashes[module], String.duplicate("c", 64))
    put_in(package.catalog.interface_fingerprint, fingerprint(package.catalog.interface))
  end

  defp palette(plugin_id) do
    %{
      surface: Ref.new!(plugin_id, "grass"),
      soil: Ref.new!(plugin_id, "grass"),
      rock: Ref.new!(plugin_id, "grass")
    }
  end
end
