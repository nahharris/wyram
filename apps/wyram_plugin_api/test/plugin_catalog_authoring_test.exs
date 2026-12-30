defmodule Wyram.Plugin.CatalogAuthoringTest do
  use ExUnit.Case, async: false

  alias Wyram.Block.{Ref, Submerged}
  alias Wyram.Item
  alias Wyram.Item.{Places, Strikes, Worn}
  alias Wyram.Plugin.Compiler
  alias Wyram.WorldGen.{Biome, Feature, Structure}

  defmodule Project do
    def project, do: Process.get(:catalog_test_project)
  end

  test "Mix owns catalog and composition metadata and symbols supply default IDs" do
    source = """
    defmodule Forest do
      use Wyram.Plugin
      catalog GroundFamily
      catalog Forest.ModelFamily
      catalog Forest.CharacterFamily
      game Forest.Startup
    end
    defmodule GroundFamily do
      use Wyram.Plugin.Catalog, kind: :block
      defblock Moss
      defblock HTTPStone
      defblock OldName, id: "stable_name"
      defblock Solid, template: true
    end
    defmodule Forest.ModelFamily do
      use Wyram.Plugin.Catalog, kind: :model
      defmodel Rig, build: {Forest.RigFactory, :build}
    end
    defmodule Forest.RigFactory do
      def build(id), do: %{Wyram.Character.Model.fallback() | id: id}
    end
    defmodule Forest.CharacterFamily do
      use Wyram.Plugin.Catalog, kind: :character
      defcharacter Hero do
        %{model: Forest.Models.Rig, body: %Wyram.Character.Body{}, abilities: [%Wyram.Ability.Walk{}]}
      end
    end
    defmodule Forest.Startup do
      use Wyram.Game
      palette surface: Forest.Blocks.Moss, soil: Forest.Blocks.Moss, rock: Forest.Blocks.Moss
      player Forest.Characters.Hero
    end
    """

    artifact = compile_plugin!(source)

    assert Enum.map(artifact.catalog.blocks, & &1.id) == [
             "forest:http_stone",
             "forest:moss",
             "forest:stable_name"
           ]

    assert Enum.any?(artifact.catalog.content, &(&1.id == "forest:hero"))
    assert invoke(GroundFamily, :__wyram_catalog__, []).plugin == Forest
    assert artifact.catalog.game.palette.surface == Ref.new!("forest", "moss")
  end

  test "worldgen composition does not repeat a biome palette" do
    artifact = compile_plugin!(content_source())
    assert is_nil(artifact.catalog.game.palette)
    assert hd(artifact.catalog.game.worldgen.biomes).surface == Ref.new!("forest", "moss")
  end

  test "structures are plain biome data whose parts name blocks" do
    biome = "defbiome Woodland, id: \"woodland\" do\n    %{"

    structure = """
    structures: [
      %Wyram.WorldGen.Structure{
        offset: -4,
        wear: 0.75,
        parts: [
          %Wyram.WorldGen.Part{
            block: Forest.Blocks.Moss,
            from: {0, 4, -40},
            to: {0, 4, 40},
            radius: {4, 1.5}
          },
          %Wyram.WorldGen.Part{block: nil, from: {0, 4, 0}, to: {0, 4, 0}}
        ]
      }
    ],
    """

    source = content_source()
    assert source =~ biome
    artifact = compile_plugin!(String.replace(source, biome, biome <> structure))
    [compiled] = hd(artifact.catalog.game.worldgen.biomes).structures
    assert [%{block: block, radius: {4, 1.5}}, %{block: nil}] = compiled.parts
    assert compiled.wear == 0.75
    invalid = String.replace(structure, "wear: 0.75", "wear: 2")
    assert {:error, _} = compile_plugin(String.replace(source, biome, biome <> invalid))
    assert block == Ref.new!("forest", "moss")

    misplaced = String.replace(structure, "Forest.Blocks.Moss", "Forest.Biomes.Woodland")

    assert {:error, _} = compile_plugin(String.replace(source, biome, biome <> misplaced))
  end

  test "a biome puts a block of one plugin into the liquid of another by naming both" do
    grove = """
    defmodule Grove do
      use Wyram.Plugin
      defblock Water, id: "water"
    end
    """

    opts = [
      dependencies: %{"grove" => dependency(compile_plugin!(grove, app: :grove, entry: Grove))}
    ]

    biome = "defbiome Woodland, id: \"woodland\" do\n    %{"
    reed = "%Wyram.Block.Submerged{block: Forest.Blocks.Moss, liquid: Grove.Blocks.Water}"

    content = fn reed ->
      """
      features: [%Wyram.WorldGen.Feature{kind: :cactus, block: #{reed}, accent: #{reed}}],
      structures: {Forest.Remains, :strays},
      """
    end

    remains = """
    defmodule Forest.Remains do
      def strays do
        [%Wyram.WorldGen.Structure{parts: [%Wyram.WorldGen.Part{block: #{reed}, to: {9, 0, 0}}]}]
      end
    end
    """

    source = &(remains <> String.replace(content_source(), biome, biome <> content.(&1)))

    artifact = compile_plugin!(source.(reed), opts)
    [woodland] = artifact.catalog.game.worldgen.biomes
    place = %Submerged{block: Ref.new!("forest", "moss"), liquid: Ref.new!("grove", "water")}
    assert [%{block: ^place, accent: ^place}] = woodland.features
    assert [%{parts: [%{block: ^place}]}] = woodland.structures
    # Both plugins must be there for the world to be made.
    assert place.liquid in Biome.references(woodland)

    for wrong <- [
          String.replace(reed, "Grove.Blocks.Water", "nil"),
          String.replace(reed, ", liquid: Grove.Blocks.Water", ""),
          String.replace(reed, "Grove.Blocks.Water", "Forest.Biomes.Woodland")
        ],
        do: assert({:error, _} = compile_plugin(source.(wrong), opts))

    # The ground itself can't be a block in a liquid.
    ground = String.replace(source.(reed), "surface: Forest.Blocks.Moss", "surface: #{reed}")
    assert {:error, _} = compile_plugin(ground, opts)
  end

  test "a grove names blocks of its own plugin and of others, each in its place" do
    wood = """
    defmodule Grove do
      use Wyram.Plugin
      defblock Reed, id: "reed"
    end
    """

    opts = [
      dependencies: %{"grove" => dependency(compile_plugin!(wood, app: :grove, entry: Grove))}
    ]

    biome = "defbiome Woodland, id: \"woodland\" do\n    %{"
    moss = "Forest.Blocks.Moss"
    list = fn blocks -> "[" <> Enum.join(blocks, ", ") <> "]" end

    trees =
      for {kind, salt} <- Enum.with_index(Feature.grove_kinds(), 1) do
        "%Wyram.WorldGen.Feature{kind: #{inspect(kind)}, block: #{moss}, accent: #{moss}, " <>
          "root: #{moss}, branch: #{moss}, radius: 5, height: 13, support_depth: 6, salt: #{salt}}"
      end

    floor = List.replace_at(List.duplicate(moss, 11), 2, "Grove.Blocks.Reed")

    grove = """
    features: #{list.(trees)},
    grove: %Wyram.WorldGen.Grove{
      stands: %Wyram.WorldGen.Field{scale: 128, salt: 71},
      magic: %Wyram.WorldGen.Field{salt: 73},
      fringe: #{list.(List.duplicate(moss, 7))},
      floor: #{list.(floor)},
      beds: #{list.(List.duplicate(moss, 11))},
      lantern: #{moss}
    },
    """

    source = &String.replace(content_source(), biome, biome <> &1)
    artifact = compile_plugin!(source.(grove), opts)
    [woodland] = artifact.catalog.game.worldgen.biomes
    [moss_ref, reed] = [Ref.new!("forest", "moss"), Ref.new!("grove", "reed")]
    assert %{stands: %{scale: 128, salt: 71}, lantern: ^moss_ref} = woodland.grove
    assert woodland.grove.floor == List.replace_at(List.duplicate(moss_ref, 11), 2, reed)
    assert reed in Biome.references(woodland)

    local = list.(["Grove.Blocks.Reed" | List.duplicate(moss, 5)])
    regional = String.replace(grove, "lantern:", "profile: :wetlands, local: #{local}, lantern:")
    [wetland] = compile_plugin!(source.(regional), opts).catalog.game.worldgen.biomes
    assert wetland.grove.profile == :wetlands
    assert wetland.grove.local == [reed | List.duplicate(moss_ref, 5)]

    wrong = String.replace(regional, "local: [Grove.Blocks.Reed", "local: [:reed")
    assert {:error, [error | _]} = compile_plugin(source.(wrong), opts)
    assert error.code == :content_reference_kind_mismatch
    assert error.message =~ "local requires"

    for {from, to, code, message} <- [
          {"Grove.Blocks.Reed", "Forest.Blocks.Missing", :unresolved_content_reference,
           "Missing"},
          {"Grove.Blocks.Reed", "Forest.Biomes.Woodland", :content_reference_cycle, "Woodland"},
          {"Grove.Blocks.Reed", "Forest.Models.Dwarf", :content_reference_kind_mismatch,
           "expected block, got model"},
          {"Grove.Blocks.Reed", ":reed", :content_reference_kind_mismatch, "floor requires"},
          {"Grove.Blocks.Reed", "nil", :invalid_content_configuration,
           "floor: number 3 (reed): is nil"},
          {"Grove.Blocks.Reed, ", "", :invalid_content_configuration,
           "floor: has 10 blocks, but takes 11"},
          {"lantern: #{moss}", "lantern: 5", :content_reference_kind_mismatch,
           "lantern requires"},
          {"stands: ", "stand: ", :invalid_content_configuration, ":stand"}
        ] do
      wrong = String.replace(grove, from, to)
      assert {:error, [error | _]} = compile_plugin(source.(wrong), opts)
      assert error.code == code
      assert error.message =~ message
    end
  end

  test "a structure builder belongs to the plugin and resolves block modules like literals" do
    biome = "defbiome Woodland, id: \"woodland\" do\n    %{"

    source =
      """
      defmodule Forest.Remains do
        def strays do
          parts = for i <- 1..100, do: %Wyram.WorldGen.Part{block: Forest.Blocks.Moss, to: {i, 0, 0}}
          [%Wyram.WorldGen.Structure{distance: 1300, parts: parts ++ [%Wyram.WorldGen.Part{block: nil}] ++ parts}]
        end
      end
      """ <>
        String.replace(content_source(), biome, biome <> "structures: {Forest.Remains, :strays},")

    artifact = compile_plugin!(source)
    [compiled] = hd(artifact.catalog.game.worldgen.biomes).structures
    assert hd(compiled.parts).block == Ref.new!("forest", "moss")
    moss = Ref.new!("forest", "moss")
    segments = Structure.segments(compiled)
    assert length(segments) == 201
    assert {{0, 0, 0}, {100, 0, 0}, {1, 1}, ^moss} = Enum.at(segments, 99)
    assert {_, _, _, nil} = Enum.at(segments, 100)
    assert {_, {1, 0, 0}, _, ^moss} = Enum.at(segments, 101)
    assert byte_size(:erlang.term_to_binary(compiled)) < 16_000

    assert {:error, _} =
             compile_plugin(String.replace(source, "Forest.Remains, :strays", "System, :version"))
  end

  test "many joints on the 1/128 block grid fit in a catalog without rounding other parts" do
    moss = Ref.new!("forest", "moss")

    parts =
      for i <- 1..1000 do
        %Wyram.WorldGen.Part{
          block: moss,
          from: {-i / 128, 0.0, 12.5},
          to: {i / 128, 1.5, -32.0},
          radius: {1.0, 0.125}
        }
      end

    cut = %Wyram.WorldGen.Part{from: {0, 0, 0}}
    off_grid = %{hd(parts) | to: {1 / 3, 0, 25}}
    raw = %Structure{parts: parts ++ [cut, off_grid, off_grid]}
    compact = Structure.compact(raw)
    assert Structure.validate(compact) == :ok
    assert Structure.segments(compact) === Structure.segments(raw)
    assert byte_size(:erlang.term_to_binary(compact)) < 20_000

    [run | _] = compact.parts

    for bytes <- [
          <<>>,
          <<run.spans::binary, 0>>,
          <<0::96, -1::signed-16, 0::16>>,
          :binary.copy(run.spans, 2)
        ] do
      assert {:error, _} = Structure.validate(%{compact | parts: [%{run | spans: bytes}]})
    end
  end

  test "a biome names its realm and brings its own ground, plants, structures, weather and air" do
    caves = """
      defbiome Caves, id: "caves" do
        %{
          realm: :underworld,
          climate: %{humidity: 0.9},
          rock: Forest.Blocks.Moss,
          features: [%Wyram.WorldGen.Feature{block: Forest.Blocks.Moss, accent: Forest.Blocks.Moss}],
          weather: %Wyram.WorldGen.Weather{rain: 0},
          air: %Wyram.WorldGen.Air{haze: 3, color: {200, 120, 90}}
        }
      end
    """

    artifact = content_source() |> with_biome(caves, "Caves") |> compile_plugin!()
    [_, biome] = artifact.catalog.game.worldgen.biomes
    assert %{id: "forest:caves", realm: :underworld, surface: nil} = biome
    assert %{weather: %{rain: 0}, air: %{haze: 3, color: {200, 120, 90}}} = biome
    assert [%{block: %Ref{local_id: "moss"}}] = biome.features
  end

  test "a biome without a realm, or in an unknown one, does not compile and says why" do
    moss = "surface: Forest.Blocks.Moss, soil: Forest.Blocks.Moss, rock: Forest.Blocks.Moss"

    for {fields, message} <- [
          {moss, "it belongs to no realm; set realm: to one of :surface, :ocean"},
          {"realm: :sky, " <> moss, "unknown realm :sky; expected one of :surface, :ocean"},
          {"realm: :ocean, " <> moss, "the realm :ocean needs a block for water:"},
          {"realm: :underworld, " <> moss, "the realm :underworld has no use for surface:"}
        ] do
      biome = "defbiome Other, id: \"other\" do\n%{#{fields}}\nend\n"
      source = with_biome(content_source(), biome, "Other")
      assert {:error, [diagnostic]} = compile_plugin(source)
      assert diagnostic.code == :invalid_content_configuration
      assert diagnostic.message =~ "Forest.Biomes.Other"
      assert diagnostic.message =~ message
      assert diagnostic.source
    end
  end

  test "a world without a biome of the surface does not compile" do
    source = String.replace(content_source(), "realm: :surface", "realm: :skies")
    assert {:error, [diagnostic]} = compile_plugin(source)
    assert diagnostic.message =~ "needs a biome of the realm :surface"
  end

  test "catalog and game ownership comes only from the configured application entry" do
    for source <- [
          "defmodule Forest.Catalog do\nuse Wyram.Plugin.Catalog, kind: :block, plugin: Forest\nend",
          "defmodule Forest.Startup do\nuse Wyram.Game, plugin: Forest\nend",
          "defmodule OtherEntry do\nuse Wyram.Plugin\nend"
        ] do
      assert_raise CompileError, fn -> compile_plugin(source) end
    end

    assert_raise CompileError, ~r/declare the plugin entry/, fn ->
      compile_plugin("defmodule Forest.Catalog do\nuse Wyram.Plugin.Catalog, kind: :block\nend",
        entry: nil
      )
    end
  end

  test "unregistered catalogs are not discovered through their namespace or files" do
    source = String.replace(content_source(), "  catalog Forest.Models\n", "")
    assert {:error, diagnostics} = compile_plugin(source)
    assert Enum.any?(diagnostics, &(&1.code == :unresolved_content_reference))
  end

  test "game generation and spawn options reject duplicated configuration" do
    both =
      String.replace(content_source(), "  worldgen Forest.WorldGen.Wilderness", """
        palette surface: Forest.Blocks.Moss, soil: Forest.Blocks.Moss, rock: Forest.Blocks.Moss
        worldgen Forest.WorldGen.Wilderness
      """)

    assert {:error, diagnostics} = compile_plugin(both)
    assert Enum.any?(diagnostics, &(&1.code == :invalid_game_config))

    source =
      String.replace(content_source(), "  spawn_policy :surface", """
        spawn Forest.Characters.Hero, id: "guest", id: "second_guest"
        spawn_policy :surface
      """)

    assert {:error, diagnostics} = compile_plugin(source)
    assert Enum.any?(diagnostics, &(&1.code == :invalid_game_config))
  end

  test "application identity and explicit family catalogs work with a developer namespace" do
    artifact =
      compile_plugin!("""
      defmodule Forest do
        use Wyram.Plugin
        catalog Forest.Blocks
      end
      defmodule Forest.Blocks do
        use Wyram.Plugin.Catalog, kind: :block
        include Forest.Blocks.Ground
      end
      defmodule Forest.Blocks.Ground do
        use Wyram.Plugin.Catalog, kind: :block
        defblock Moss, id: "moss" do
          capability %Wyram.Capability.Material{color: {75, 120, 60}}
        end
      end
      """)

    assert artifact.plugin.id == "forest"
    assert artifact.catalog.blocks |> hd() |> Map.fetch!(:id) == "forest:moss"
    assert invoke(Forest.Blocks.Moss, :ref, []) == Ref.new!("forest", "moss")
    assert "Elixir.Forest.Blocks.Ground" in artifact.plugin.owned_modules
  end

  test "catalog linking rejects cycles, repeated inclusion, wrong kinds, and foreign ownership" do
    for {body, family_kind, owner, expected} <- [
          {"include Forest.Blocks", :block, "Forest", :catalog_cycle},
          {"include Forest.Family\ninclude Forest.Family", :block, "Forest", :duplicate_catalog},
          {"include Forest.Family", :biome, "Forest", :catalog_kind_mismatch},
          {"include Forest.Family", :block, "Foreign", :catalog_ownership_mismatch}
        ] do
      source = """
      defmodule Forest do
        use Wyram.Plugin
        catalog Forest.Blocks
      end
      defmodule Forest.Blocks do
        use Wyram.Plugin.Catalog, kind: :block
        #{body}
      end
      defmodule Forest.Family do
        use Wyram.Plugin.Catalog, kind: #{inspect(family_kind)}
      end
      """

      source =
        if owner == "Foreign" do
          String.replace(source, "use Wyram.Plugin.Catalog, kind: :block\nend", """
          def __wyram_catalog__, do: %{plugin: Foreign, kind: :block, includes: [], declarations: []}
          def __wyram_declarations__, do: []
          end
          """)
        else
          source
        end

      assert {:error, diagnostics} = compile_plugin(source)
      assert Enum.any?(diagnostics, &(&1.code == expected))
    end
  end

  test "catalog kind and entry metadata mistakes fail module compilation" do
    for source <- [
          "defmodule Forest do\nuse Wyram.Plugin, id: \"forest\"\nend",
          "defmodule Forest.Catalog do\nuse Wyram.Plugin.Catalog, kind: :typo\nend",
          "defmodule Forest.Catalog do\nuse Wyram.Plugin.Catalog, kind: :model\nrequire Wyram.Plugin.Declarations\nWyram.Plugin.Declarations.defblock Moss, id: \"moss\"\nend"
        ] do
      assert_raise CompileError, fn -> compile_plugin(source) end
    end
  end

  test "all existing content kinds link to a declarative game composition" do
    artifact = compile_plugin!(content_source())

    assert Enum.sort(Enum.map(artifact.catalog.content, & &1.kind)) ==
             [:biome, :character, :model, :shaping, :worldgen]

    game = artifact.catalog.game
    assert game.spawn == :surface
    assert is_nil(game.palette)
    assert hd(game.worldgen.biomes).id == "forest:woodland"
    assert hd(game.models).id == "forest:dwarf"
    assert hd(game.characters).model == "forest:dwarf"
    assert hd(game.characters).id == "player"
    assert hd(game.characters).abilities == [%Wyram.Ability.Walk{}]
  end

  test "block references in dependency interfaces have a stable order across compilations" do
    # The game and an add-on build their copies of a dependency in separate VMs.
    # Field traversal order must not decide the order of a biome's block references.
    for {surface, ground} <- [{"Moss", "Amber"}, {"Amber", "Moss"}] do
      artifact =
        content_source()
        |> String.replace("defblock Moss,", "defblock Amber\n    defblock Moss,")
        |> String.replace("surface: Forest.Blocks.Moss", "surface: Forest.Blocks.#{surface}")
        |> String.replace("soil: Forest.Blocks.Moss", "soil: Forest.Blocks.#{ground}")
        |> String.replace("rock: Forest.Blocks.Moss", "rock: Forest.Blocks.#{ground}")
        |> compile_plugin!()

      biome = Enum.find(artifact.catalog.content, &(&1.kind == :biome))
      assert Enum.map(biome.references, & &1.id) == ["forest:amber", "forest:moss"]
    end
  end

  test "content references reject missing declarations and wrong reference kinds" do
    for {replacement, expected} <- [
          {"Forest.Models.Missing", :unresolved_content_reference},
          {"Forest.Biomes.Woodland", :content_reference_kind_mismatch}
        ] do
      source =
        String.replace(content_source(), "model: Forest.Models.Dwarf", "model: #{replacement}")

      assert {:error, diagnostics} = compile_plugin(source)
      assert Enum.any?(diagnostics, &(&1.code == expected))
    end
  end

  test "invalid unselected content is rejected and configuration expressions do not execute" do
    source =
      String.replace(
        content_source(),
        "%Wyram.Ability.Walk{}",
        "%Wyram.Ability.Walk{walk_speed: -1}"
      )

    assert {:error, diagnostics} = compile_plugin(source)
    assert Enum.any?(diagnostics, &(&1.code == :invalid_content_configuration))

    source =
      String.replace(
        content_source(),
        "%Wyram.Ability.Walk{}",
        "%Wyram.Ability.Walk{walk_speed: send(self(), :executed)}"
      )

    assert_raise CompileError, fn -> compile_plugin(source) end
    refute_received :executed
  end

  test "unit helpers are literal computations and model builders receive canonical identity" do
    source =
      content_source()
      |> String.replace(
        "%Wyram.Character.Body{}",
        "%Wyram.Character.Body{radius: Wyram.Units.pixels(3)}"
      )
      |> String.replace(
        ~r/defmodel Dwarf, id: "dwarf" do.*?\n      end/s,
        "defmodel Dwarf, id: \"dwarf\", build: {Forest.RigBuilder, :build}"
      )

    source =
      source <>
        """
        defmodule Forest.RigBuilder do
          def build(id), do: %{Wyram.Character.Model.fallback() | id: id}
        end
        """

    artifact = compile_plugin!(source)
    assert hd(artifact.catalog.game.characters).body.radius == 0.375
    assert hd(artifact.catalog.game.models).id == "forest:dwarf"
  end

  test "a character is declared as a body with abilities, including one of the plugin's own" do
    source =
      creature_source()
      |> String.replace("  catalog Forest.Models\n", """
        catalog Forest.Models
        catalog Forest.Blocks
        game Forest.Game
      """)
      |> Kernel.<>("""
      defmodule Forest.Blocks do
        use Wyram.Plugin.Catalog, kind: :block
        defblock Moss
      end
      defmodule Forest.Game do
        use Wyram.Game
        palette surface: Forest.Blocks.Moss, soil: Forest.Blocks.Moss, rock: Forest.Blocks.Moss
        player Forest.Characters.Hero
      end
      """)

    artifact = compile_plugin!(source)
    [hero] = artifact.catalog.game.characters

    assert hero.id == "player"
    assert hero.model == "forest:dwarf"
    assert hero.body.radius == 0.375
    assert hero.body.postures == %{stand: {1.375, 1.125}}
    assert [glide, %Wyram.Ability.Jump{height: 1.6}, walk] = hero.abilities
    assert %{__struct__: Forest.Glide, fall_speed: 2.0} = glide
    assert %Wyram.Ability.Walk{walk_speed: 3.0, run_speed: 9.0} = walk

    character = Enum.find(artifact.catalog.content, &(&1.kind == :character))
    assert character.data.abilities == hero.abilities
  end

  test "mistakes in a creature name the ability and the setting" do
    for {from, to, messages} <- [
          {"walk_speed: 3.0", "walk_speed: -3.0",
           ["Wyram.Ability.Walk", "walk_speed must be a number from 0.01 to 100.0, got -3.0"]},
          {"walk_speed: 3.0", "wlak_speed: 3.0",
           ["Wyram.Ability.Walk", "no setting :wlak_speed", ":walk_speed"]},
          {"walk_speed: 3.0", "walk_speed: 9.5",
           ["Wyram.Ability.Walk", "run_speed must be at least walk_speed"]},
          {"%Wyram.Ability.Jump{}", "%Wyram.Ability.Slide{entry_speed: 2.0}",
           ["Wyram.Ability.Slide", "entry_speed must be more than exit_speed"]},
          {"%Forest.Glide{}", "%Forest.Glide{fall_speed: \"slow\"}",
           ["Forest.Glide", "fall_speed must be a number from 0.1 to 25.0, got \"slow\""]},
          {"radius: 0.375", "radius: 9", ["Wyram.Character.Body", "radius must be a number"]},
          {"stand: {1.375, 1.125}", "crouch: {1.375, 1.125}", ["postures", ":stand"]},
          {"stand: {1.375, 1.125}", "stand: {1.375, 2.0}", ["postures stand", "height"]},
          {"%Wyram.Ability.Jump{}", "%Wyram.Ability.Walk{}",
           ["Wyram.Ability.Walk", "more than once"]},
          {"[%Forest.Glide{}, %Wyram.Ability.Jump{}, %Wyram.Ability.Walk{walk_speed: 3.0}]",
           "[%Wyram.Ability.Jump{}, %Wyram.Ability.Walk{walk_speed: 3.0}, %Forest.Glide{}]",
           ["Forest.Glide", "must be listed before Wyram.Ability.Walk"]},
          {"%Wyram.Ability.Jump{}", "%Forest.RigFactory{}",
           ["Forest.RigFactory", "is not an ability"]},
          {"%Wyram.Ability.Jump{}", "5", ["5 is not an ability"]}
        ] do
      source = creature_source()
      assert source =~ from
      assert {:error, [diagnostic]} = compile_plugin(String.replace(source, from, to))
      assert diagnostic.code == :invalid_content_configuration

      for message <- ["Forest.Characters.Hero" | messages],
          do: assert(diagnostic.message =~ message)
    end
  end

  test "a creature names the poses of its abilities, and the game brings them along" do
    artifact = compile_plugin!(posed_source())
    game = artifact.catalog.game

    assert hd(game.characters).poses == %{"glide" => "forest:spread", "land" => "forest:crouch"}

    # Written short, and complete in the catalog. The client gets the angles as written.
    [crouch, spread] = Enum.sort_by(game.poses, & &1.id)

    assert Map.from_struct(spread) == %{
             id: "forest:spread",
             loop: :seconds,
             length: 1.5,
             touching: :nothing,
             look: :body,
             others: :rest,
             blend: 0.3,
             own_view: nil,
             frames: [
               %{at: 0.0, joints: %{"root" => [90, 0, 0], "left_arm" => [0, 80, 0]}},
               %{at: 0.5, joints: %{"left_arm" => [0, 95, -10]}}
             ]
           }

    assert %{id: "forest:crouch", loop: nil, touching: :ground, look: :head} = crouch
  end

  test "mistakes in a pose name the pose, the frame and the joint" do
    for {from, to, messages} <- [
          {"loop: :seconds", "loop: :steps", ["loop must be nil or one of", ":blocks_forward"]},
          {"length: 1.5", "length: 0", ["length must be a number from 0.02 to 60"]},
          {"length: 1.5", "lenght: 1.5", ["no field :lenght", ":length"]},
          {"touching: :nothing", "touching: :wall", ["touching must be one of", ":ceiling"]},
          {"look: :body", "look: true", ["look must be one of", ":none"]},
          {"look: :body", "others: :stop", ["others must be one of :rest, :move"]},
          {"blend: 0.3", "blend: 9", ["blend must be a number from 0.05 to 2"]},
          {"blend: 0.3", "own_view: %{parts: [:tail], raise: 0}", ["own_view", ":tail"]},
          {"blend: 0.3", "own_view: %{parts: [:head], raise: 99}", ["raise", "from -90 to 90"]},
          {"blend: 0.3", "own_view: [:head]", ["own_view must be nil or"]},
          {"{0.5, %{left_arm: {0, 95, -10}}}", "{0.5, %{left_elbow: 5}}",
           ["frame 2", ":left_elbow", ":left_lower_arm"]},
          {"{0, 95, -10}", "{0, 950, 0}", ["frame 2", "left_arm", "from -360 to 360"]},
          {"{0, 95, -10}", "\"up\"", ["frame 2", "left_arm", "{forward, out, turn}"]},
          {"{0.5, %{", "{0.0, %{", ["frame 2", "later than the one before"]},
          {"{0.5, %{", "{1.0, %{", ["frame 2", "a loop ends where it starts"]},
          {"{0.5, %{", "{1.5, %{", ["frame 2", "from 0 to 1"]},
          {"{0.5, %{left_arm: {0, 95, -10}}}", "5", ["frame 2", "{part, joints}"]}
        ] do
      source = posed_source()
      assert source =~ from
      assert {:error, [diagnostic]} = compile_plugin(String.replace(source, from, to))
      assert diagnostic.code == :invalid_content_configuration

      for message <- ["Forest.Poses.Spread" | messages],
          do: assert(diagnostic.message =~ message)
    end

    frames = for at <- 0..24, do: "{#{at / 25}, %{head: 1}}"
    many = "defpose Crouch do\n    %{frames: [#{Enum.join(frames, ", ")}]}"

    for {frames, message} <- [
          {many, "1 to 24 frames"},
          {"defpose Crouch do\n    %{frames: []}", "1 to 24 frames"},
          {"defpose Crouch do\n    %{frames: [{0.0, %{}}]}", "at least one joint"}
        ] do
      source = String.replace(posed_source(), ~r/defpose Crouch do\n\s*%{.*}/, frames)
      assert {:error, [%{message: found}]} = compile_plugin(source)
      assert found =~ "Forest.Poses.Crouch"
      assert found =~ message
    end
  end

  test "a creature can only name poses that exist, by a plain name" do
    for {to, code} <- [
          {"glide: Forest.Poses.Missing", :unresolved_content_reference},
          {"glide: Forest.Models.Dwarf", :content_reference_kind_mismatch},
          {"glide: 5", :content_reference_kind_mismatch}
        ] do
      source = String.replace(posed_source(), "glide: Forest.Poses.Spread", to)
      assert {:error, [%{code: ^code}]} = compile_plugin(source)
    end
  end

  # The plugin of the guide, with the pose that its style names.
  defp armed_source do
    guide = File.read!(Path.expand("../../../docs/plugins.md", __DIR__))
    [_, listing] = Regex.run(~r/```elixir\r?\n(defmodule Forest.Styles do.*?)```/s, guide)

    posed_source()
    |> String.replace(
      "defpose Crouch do",
      "defpose Swipe do\n    %{frames: [{0.0, %{right_arm: 90}}]}\n  end\n\n  defpose Crouch do"
    )
    |> String.replace(
      "  catalog Forest.Poses\n",
      "  catalog Forest.Poses\n  catalog Forest.Styles\n  catalog Forest.Weapons\n"
    )
    |> Kernel.<>("\n" <> listing)
  end

  test "the weapon of the guide compiles, with its style and poses" do
    content = compile_plugin!(armed_source()).catalog.content
    weapon = Enum.find(content, &(&1.kind == :weapon))
    assert weapon.id == "forest:sickle"
    assert %Wyram.Character.Weapon{id: "forest:sickle", boxes: [_], style: style} = weapon.data
    assert %{id: "forest:claws", poses: %{"punch" => "forest:swipe"}} = style
    assert [%Wyram.Ability.Punch{hand: :main}, %Wyram.Ability.Kick{arc: 120.0}] = style.abilities
  end

  test "an ability of a style can use another one" do
    with_blow = fn blow ->
      source =
        String.replace(armed_source(), "%Kick{", "%Wyram.Ability.Load{blow: #{blow}}, %Kick{")

      compile_plugin(source)
    end

    assert {:ok, plugin} = with_blow.("%Wyram.Ability.Punch{harm: 0.15}")
    weapon = Enum.find(plugin.catalog.content, &(&1.kind == :weapon))
    loads = Enum.find(weapon.data.style.abilities, &is_struct(&1, Wyram.Ability.Load))
    assert loads.blow == %Wyram.Ability.Punch{harm: 0.15}

    for blow <- ["%Wyram.Ability.Punch{harm: -1}", "%Wyram.Ability.Walk{}", "5"],
        do: assert({:error, [%{code: :invalid_content_configuration}]} = with_blow.(blow))
  end

  test "a two-handed weapon says where the other hand holds it" do
    two =
      String.replace(armed_source(), "boxes: [%{", "second_grip: [0.0, -0.2, 0.0],\n boxes: [%{")

    [one, two] = Enum.map([armed_source(), two], &compile_plugin!(&1).catalog.content)
    grip = fn content -> Enum.find(content, &(&1.kind == :weapon)).data.second_grip end
    assert {grip.(one), grip.(two)} == {nil, [0.0, -0.2, 0.0]}
  end

  test "a weapon has a string and a way to carry it" do
    string =
      "carried: %{arm: [[1, 2, 3], [4, 5, 6], [7, 8, 9]], raise: 2}, " <>
        "string: %{ends: [[0.0, 0.6, 0.1], [0.0, -0.6, 0.1]], rest: [0.0, 0.0, 0.1], " <>
        "drawn: [0.0, 0.0, 0.7], color: [1, 2, 3]},\n boxes: [%{"

    strung = String.replace(armed_source(), "boxes: [%{", string)
    content = compile_plugin!(strung).catalog.content
    weapon = Enum.find(content, &(&1.kind == :weapon)).data
    assert %{string: %{drawn: [+0.0, +0.0, 0.7]}, carried: %{raise: 2}} = weapon
  end

  test "mistakes in a weapon or a style name it and say what is wrong" do
    for {from, to, code, messages} <- [
          {"harm: 0.4", "harm: -1", :invalid_content_configuration,
           ["Forest.Styles.Claws", "Wyram.Ability.Kick", "harm must be"]},
          {"%Kick{", "%Punch{", :invalid_content_configuration,
           ["Forest.Styles.Claws", "Wyram.Ability.Punch", "more than once"]},
          {"arc: 90.0", "arc: 400", :invalid_content_configuration,
           ["Forest.Styles.Claws", "arc must be"]},
          {"[0.05, 0.8, 0.1]", "[0.05, 0.8]", :invalid_content_configuration,
           ["Forest.Weapons.Sickle", "a weapon needs 1 to 16 boxes"]},
          {"style: Forest.Styles.Claws", "style: Forest.Poses.Swipe",
           :content_reference_kind_mismatch, []},
          {"style: Forest.Styles.Claws", "style: Forest.Styles.Fangs",
           :unresolved_content_reference, []}
        ] do
      source = armed_source()
      assert source =~ from
      assert {:error, [found]} = compile_plugin(String.replace(source, from, to))
      assert found.code == code
      for message <- messages, do: assert(found.message =~ message)
    end
  end

  # The gadget of the guide.
  defp gadget_source do
    guide = File.read!(Path.expand("../../../docs/plugins.md", __DIR__))
    [_, listing] = Regex.run(~r/```elixir\r?\n(defmodule Forest.Gadgets do.*?)```/s, guide)

    posed_source()
    |> String.replace(
      "  catalog Forest.Poses\n",
      "  catalog Forest.Poses\n  catalog Forest.Gadgets\n"
    )
    |> Kernel.<>("\n" <> String.replace(listing, "\r\n", "\n"))
  end

  test "the gadget of the guide compiles, with its abilities and look" do
    content = compile_plugin!(gadget_source()).catalog.content
    gadget = Enum.find(content, &(&1.kind == :gadget))
    assert %Wyram.Character.Gadget{id: "forest:vine", boxes: [_]} = gadget.data
    assert [%Wyram.Ability.Hook{range: 12.0}] = gadget.data.abilities
    assert %{"swing" => "forest:spread"} = gadget.data.poses
  end

  test "mistakes in a gadget name it and say what is wrong" do
    for {from, to, code, messages} <- [
          {"range: 12.0", "range: 900", :invalid_content_configuration,
           ["Forest.Gadgets.Vine", "Wyram.Ability.Hook", "range must be"]},
          {"[%Hook{range: 12.0}]", "[]", :invalid_content_configuration,
           ["Forest.Gadgets.Vine", "a gadget needs a list of 1 to 4 abilities"]},
          {"[%Hook{range: 12.0}]", "[%Hook{}, %Hook{}]", :invalid_content_configuration,
           ["Forest.Gadgets.Vine", "Wyram.Ability.Hook", "more than once"]},
          {"size: [0.1, 0.4, 0.1]", "size: [0.1]", :invalid_content_configuration,
           ["Forest.Gadgets.Vine", "a gadget needs 1 to 16 boxes"]},
          {"boxes:", "key: 1,\n      boxes:", :invalid_content_configuration,
           ["Forest.Gadgets.Vine", "gadgets have no :key"]},
          {"swing: Forest.Poses.Spread", "swing: Forest.Poses.Missing",
           :unresolved_content_reference, []}
        ] do
      source = gadget_source()
      assert source =~ from
      assert {:error, [found]} = compile_plugin(String.replace(source, from, to))
      assert found.code == code
      for message <- messages, do: assert(found.message =~ message)
    end
  end

  # The item of the guide, with the gadget that it names.
  defp item_source do
    guide = File.read!(Path.expand("../../../docs/plugins.md", __DIR__))
    [_, listing] = Regex.run(~r/```elixir\r?\n(defmodule Forest.Items do.*?)```/s, guide)

    String.replace(
      gadget_source(),
      "  catalog Forest.Gadgets\n",
      "  catalog Forest.Gadgets\n  catalog Forest.Items\n"
    ) <> "\n" <> String.replace(listing, "\r\n", "\n")
  end

  test "the item of the guide compiles, and its traits name their declarations" do
    content = compile_plugin!(item_source()).catalog.content
    record = Enum.find(content, &(&1.kind == :item))

    assert record.data == %Item{
             id: "forest:creeper",
             stack: 16,
             traits: [%Places{block: "forest:moss"}, %Worn{gadget: "forest:vine"}]
           }

    assert Enum.map(record.references, &{&1.kind, &1.id}) == [
             {:block, "forest:moss"},
             {:gadget, "forest:vine"}
           ]
  end

  test "an item can have a look of its own, and needs one without a trait" do
    look =
      "look: %Wyram.Block.Icon{palette: %{a: {1, 2, 3}}, " <>
        "drawing: \"" <> String.duplicate(String.duplicate("a", 16) <> "\\n", 16) <> "\"}"

    traits =
      "stack: 16, traits: [%Places{block: Forest.Blocks.Moss}, %Worn{gadget: Forest.Gadgets.Vine}]"

    source = item_source()
    assert source =~ traits
    content = compile_plugin!(String.replace(source, traits, look)).catalog.content
    item = Enum.find(content, &(&1.kind == :item)).data

    assert item == %Item{
             id: "forest:creeper",
             look: :binary.copy(<<1, 2, 3, 255>>, 256),
             stack: 128
           }
  end

  test "mistakes in an item name it and say what is wrong" do
    both = "[%Places{block: Forest.Blocks.Moss}, %Worn{gadget: Forest.Gadgets.Vine}]"

    for {from, to, code, messages} <- [
          {"stack: 16", "stack: 129", :invalid_content_configuration,
           ["Forest.Items.Creeper", "a whole number from 1 to 128"]},
          {"stack: 16", "stack: 0", :invalid_content_configuration, ["from 1 to 128"]},
          {"stack: 16", "stack: 1.5", :invalid_content_configuration, ["from 1 to 128"]},
          {"stack: 16", "name: 5", :invalid_content_configuration,
           ["Forest.Items.Creeper", "a name is a text of 1 to 48"]},
          {"stack: 16", "size: 16", :invalid_content_configuration,
           ["Forest.Items.Creeper", "items have no :size"]},
          {both, "[%Places{block: Forest.Blocks.Moss}, %Places{block: Forest.Blocks.Moss}]",
           :invalid_content_configuration, ["Forest.Items.Creeper", "each trait only once"]},
          {both, "[]", :invalid_content_configuration, ["needs a look"]},
          {both, "[%Places{}]", :invalid_content_configuration, ["takes only block:"]},
          {both, "[5]", :invalid_content_configuration, ["5 is not one of Wyram.Item.Strikes"]},
          {both, "[%Wyram.Ability.Walk{}]", :invalid_content_configuration,
           ["Wyram.Ability.Walk is not one of"]},
          {both, "[%Places{block: Forest.Gadgets.Vine}]", :content_reference_kind_mismatch, []},
          {both, "[%Places{block: Forest.Blocks.Missing}]", :unresolved_content_reference, []},
          # It would take the vine out of the inventory.
          {"defitem Creeper do\n    %{stack: 16, traits: #{both}}",
           "defitem Vine do\n    %{traits: [%Places{block: Forest.Blocks.Moss}]}",
           :invalid_content_configuration, ["forest:vine is also a gadget"]}
        ] do
      source = item_source()
      assert source =~ from
      assert {:error, [found]} = compile_plugin(String.replace(source, from, to))
      assert found.code == code
      for message <- messages, do: assert(found.message =~ message)
    end

    # Under the name of its block it stands for that one.
    assert {:ok, _} =
             compile_plugin(String.replace(item_source(), "defitem Creeper", "defitem Moss"))
  end

  test "the tab of the guide compiles, and mistakes in it name it" do
    guide = File.read!(Path.expand("../../../docs/plugins.md", __DIR__))
    [_, listing] = Regex.run(~r/```elixir\r?\n(defmodule Forest.Tabs do.*?)```/s, guide)

    source =
      String.replace(
        item_source(),
        "  catalog Forest.Items\n",
        "  catalog Forest.Items\n  catalog Forest.Tabs\n"
      ) <> "\n" <> String.replace(listing, "\r\n", "\n")

    content = compile_plugin!(source).catalog.content

    assert Enum.find(content, &(&1.kind == :tab)).data == %Item.Tab{
             id: "forest:undergrowth",
             title: "Undergrowth",
             items: ["forest:moss", "forest:*_fern", "wyram:bracken"],
             shows: "forest:moss"
           }

    for {from, to, message} <- [
          {~s(title: "Undergrowth"), ~s(name: "Undergrowth"), "tabs have no :name"},
          {~s(title: "Undergrowth", ), "", "needs a title"},
          {~s(shows: "moss"), "shows: 5", "shows the item"},
          {~s(shows: "moss"), "order: 1.5", "whole number"}
        ] do
      assert source =~ from
      assert {:error, [found]} = compile_plugin(String.replace(source, from, to))
      assert found.message =~ "Forest.Tabs.Undergrowth"
      assert found.message =~ message
    end
  end

  test "an item can't both place and strike" do
    item = %Item{
      id: "forest:torch",
      traits: [%Places{block: "forest:moss"}, %Strikes{weapon: "forest:sickle"}]
    }

    assert {:error, message} = Item.validate(item)
    assert message =~ "right button"
    assert :ok = Item.validate(%{item | traits: tl(item.traits)})
  end

  test "every block, weapon and gadget is an item once, whatever else is declared" do
    kinds = [weapon: Strikes, gadget: Worn, block: Places]

    # Each name can be that of nothing or of one declaration, with an item of its own or without.
    names = for {kind, module} <- kinds, own <- [true, false], do: {kind, module, own}
    targets = for {kind, _, own} <- names, do: {kind, "forest:#{kind}_#{own}"}

    declared =
      for {kind, module, true} <- names do
        traits = [struct!(module, [{kind, "forest:#{kind}_true"}])]
        %Item{id: "forest:#{kind}_true", stack: 7, traits: traits}
      end

    extra = %Item{id: "forest:bone", look: <<0::8192>>}
    assert {:ok, items} = Item.complete([extra | declared], Enum.reverse(targets))

    # Weapons first, then gadgets, blocks and the rest, each by name.
    assert Enum.map(items, & &1.id) == [
             "forest:weapon_false",
             "forest:weapon_true",
             "forest:gadget_false",
             "forest:gadget_true",
             "forest:block_false",
             "forest:block_true",
             "forest:bone"
           ]

    assert Enum.map(items, & &1.stack) == [1, 7, 1, 7, 128, 7, 128]
    assert Enum.flat_map(items, &Item.targets/1) |> Enum.sort() == Enum.sort(targets)
    assert Enum.all?(items, &(Item.validate(&1) == :ok))

    assert {:error, {"forest:club", message}} =
             Item.complete([], weapon: "forest:club", block: "forest:club")

    assert message =~ "two items of one name"
  end

  # The projectile of the guide beside its other weapon.
  defp shooting_source do
    guide = File.read!(Path.expand("../../../docs/plugins.md", __DIR__))
    [_, listing] = Regex.run(~r/```elixir\r?\n(defmodule Forest.Projectiles do.*?)```/s, guide)

    String.replace(
      armed_source(),
      "  catalog Forest.Weapons\n",
      "  catalog Forest.Weapons\n  catalog Forest.Projectiles\n  catalog Forest.Throws\n" <>
        "  catalog Forest.Launchers\n"
    ) <> "\n" <> listing
  end

  test "the projectile of the guide compiles, and its weapon shoots it" do
    content = compile_plugin!(shooting_source()).catalog.content
    dart = Enum.find(content, &(&1.kind == :projectile)).data
    assert %Wyram.Entity.Projectile{id: "forest:dart", gravity: 12.0, survives_hit: 0.5} = dart
    assert %{projectile: ^dart} = Enum.find(content, &(&1.id == "forest:hand_dart")).data
    assert %{projectile: nil} = Enum.find(content, &(&1.id == "forest:sickle")).data
  end

  test "mistakes in a projectile name it and say what is wrong" do
    for {from, to, code, messages} <- [
          {"survives_hit: 0.5", "survives_hit: 1.5", :invalid_content_configuration,
           ["Forest.Projectiles.Dart", "survives_hit of a projectile must be"]},
          {"size: [0.04, 0.5, 0.04], color: [120, 90, 60]}],\n      kind",
           "size: [0.04], color: [120, 90, 60]}],\n      kind", :invalid_content_configuration,
           ["Forest.Projectiles.Dart", "a projectile needs 1 to 16 boxes"]},
          {"kind: :pierce,\n      gravity", "kind: :poke,\n      gravity",
           :invalid_content_configuration,
           ["Forest.Projectiles.Dart", "the kind of a projectile"]},
          {"seconds: 0.5, speed: 30.0", "seconds: 0.5, speed: 3.0",
           :invalid_content_configuration, ["Forest.Styles.Darts", "slower or weaker"]},
          {"projectile: Forest.Projectiles.Dart", "projectile: Forest.Styles.Darts",
           :content_reference_kind_mismatch, []}
        ] do
      source = String.replace(shooting_source(), "\r\n", "\n")
      assert source =~ from
      assert {:error, [found]} = compile_plugin(String.replace(source, from, to))
      assert found.code == code
      for message <- messages, do: assert(found.message =~ message)
    end
  end

  test "an old profile declaration points to bodies and abilities" do
    catalog = """
    defmodule Forest.Profiles do
      use Wyram.Plugin.Catalog, kind: :profile
      defprofile Walker do
        %{walk_speed: 3.0}
      end
    end
    """

    error = assert_raise CompileError, fn -> compile_plugin(catalog) end

    source =
      String.replace(
        creature_source(),
        ~r/body: .*?walk_speed: 3.0}\]/s,
        "profile: Forest.Profiles.Walker"
      )

    assert source =~ "profile:"
    assert {:error, [diagnostic]} = compile_plugin(source)
    assert diagnostic.message =~ "Forest.Characters.Hero"

    for message <- [Exception.message(error), diagnostic.message],
        hint <- ["defcharacter", ":body", ":abilities", "docs/plugins.md"],
        do: assert(message =~ hint)
  end

  defmodule Stray do
    use Wyram.Ability
  end

  test "each side of a block can have its own slipperiness, and templates share it" do
    blocks = """
    defblock Moss
      defblock Glazed, template: true do
        capability %Wyram.Capability.Surface{slipperiness: 0.75}
      end
      defblock Glass do
        template Forest.Blocks.Glazed
      end
      defblock Tray do
        template Forest.Blocks.Glazed
        capability %Wyram.Capability.Surface{slipperiness: %{side: 0.5, north: 1, top: 0.25}},
          override: true
      end
    """

    artifact =
      compile_plugin!(String.replace(content_source(), "defblock Moss, id: \"moss\"\n", blocks))

    surfaces = Map.new(artifact.catalog.blocks, &{&1.id, &1.descriptor[:surface]})

    # Only what an author sets is there. A block without it has full grip everywhere.
    assert surfaces["forest:moss"] == nil

    assert surfaces["forest:glass"].slipperiness ==
             %{top: 0.75, bottom: 0.75, north: 0.75, south: 0.75, east: 0.75, west: 0.75}

    # A single side wins over `side`, and a side without a value has full grip.
    assert surfaces["forest:tray"].slipperiness ==
             %{top: 0.25, bottom: 0.0, north: 1.0, south: 0.5, east: 0.5, west: 0.5}
  end

  test "a block can refuse hooks as a whole, next to what its sides feel like" do
    blocks = """
    defblock Moss, id: "moss" do
        capability %Wyram.Capability.Surface{slipperiness: 0.5}
      end
      defblock Glass, id: "glass" do
        capability %Wyram.Capability.Surface{hooks: false, slipperiness: %{top: 0.25}}
      end
    """

    artifact =
      compile_plugin!(String.replace(content_source(), "defblock Moss, id: \"moss\"\n", blocks))

    surfaces = Map.new(artifact.catalog.blocks, &{&1.id, &1.descriptor[:surface]})
    assert %{hooks: true, slipperiness: %{top: 0.5}} = surfaces["forest:moss"]
    assert %{hooks: false, slipperiness: %{top: 0.25, west: west}} = surfaces["forest:glass"]
    assert west == 0.0
  end

  test "each side of a block can bounce back
, and the rest of a surface keeps its defaults" do
    blocks = """
    defblock Moss
      defblock Drum do
        capability %Wyram.Capability.Surface{bounciness: %{top: 0.75}}
      end
      defblock Cushion do
        capability %Wyram.Capability.Surface{bounciness: 0.5, slipperiness: %{side: 0.25}}
      end
    """

    artifact =
      compile_plugin!(String.replace(content_source(), "defblock Moss, id: \"moss\"\n", blocks))

    surfaces = Map.new(artifact.catalog.blocks, &{&1.id, &1.descriptor[:surface]})
    none = %{top: 0.0, bottom: 0.0, north: 0.0, south: 0.0, east: 0.0, west: 0.0}
    assert surfaces["forest:moss"] == nil

    assert surfaces["forest:drum"] == %{
             bounciness: %{none | top: 0.75},
             slipperiness: none,
             hooks: true,
             slowing: 0.0
           }

    cushion = surfaces["forest:cushion"]
    assert cushion.bounciness |> Map.values() |> Enum.uniq() == [0.5]
    assert cushion.slipperiness.top == 0.0 and cushion.slipperiness.west == 0.25
  end

  test "mistakes in a surface name the field and what it takes" do
    for {surface, message} <- [
          {"bounciness: 1.0", "bounciness must be a number from 0.0 to 0.9, got 1.0"},
          {"bounciness: %{side: -1}",
           "bounciness: side must be a number from 0.0 to 0.9, got -1"},
          {"slipperiness: 1.5", "slipperiness must be a number from 0.0 to 1.0, got 1.5"},
          {"slipperiness: %{top: -0.1}",
           "slipperiness: top must be a number from 0.0 to 1.0, got -0.1"},
          {"slipperiness: %{left: 0.5}",
           "slipperiness: unknown side :left; use top, bottom, side, north, south, east or west"},
          {"hooks: 1", "hooks must be true or false for the whole block, got 1"},
          {"hooks: %{top: false}",
           "hooks must be true or false for the whole block, got %{top: false}"},
          {"slowing: 1.0", "slowing must be a number from 0.0 to 0.9, got 1.0"},
          {"slowing: %{top: 0.5}", "slowing must be a number from 0.0 to 0.9, got %{top: 0.5}"},
          {"slipperiness: nil", "slipperiness must be a number from 0.0 to 1.0, got nil"}
        ] do
      block = "defblock Moss do\n capability %Wyram.Capability.Surface{#{surface}}\n end\n"
      source = String.replace(content_source(), "defblock Moss, id: \"moss\"\n", block)
      assert {:error, [%{code: :invalid_surface, message: ^message}]} = compile_plugin(source)
    end
  end

  test "an ability must come from the plugin, a direct dependency or Wyram" do
    stray = inspect(Stray)
    source = String.replace(creature_source(), "%Forest.Glide{}", "%#{stray}{}")
    assert {:error, [diagnostic]} = compile_plugin(source)
    assert diagnostic.code == :undeclared_content_dependency
    assert diagnostic.message =~ stray
    assert diagnostic.message =~ "direct plugin dependency"
  end

  test "the guide shows the ability, the creature and the pose that the tests use" do
    root = Path.expand("../../..", __DIR__)
    plugin = Path.join(root, "test/fixtures/plugins/test_creature/lib")
    # The creature stands inside a module there, so indentation differs.
    lines = fn text ->
      text |> String.split(["\r\n", "\n"]) |> Enum.map_join("\n", &String.trim/1)
    end

    guide = lines.(File.read!(Path.join(root, "docs/plugins.md")))

    assert guide =~ lines.(File.read!(Path.join(plugin, "cling.ex")))

    creature = lines.(File.read!(Path.join(plugin, "test_creature.ex")))

    for start <- ["defcharacter Gecko do", "defpose Cling do"] do
      [listing] = Regex.run(~r/^#{start}.*?^end$/ms, creature)
      assert guide =~ listing
    end
  end

  test "an ability that asks about terrain must read the answers" do
    for {asking, reading} <- [queries: :update, arrival_queries: :arrive] do
      source = """
      defmodule Forest.Curious do
        use Wyram.Ability
        @impl true
        def #{asking}(turn), do: %{floor: Query.support(turn)}
      end
      """

      assert_raise CompileError,
                   ~r"Forest.Curious has #{asking}/1 but no #{reading}/1",
                   fn -> Code.compile_string(source) end
    end
  end

  test "an ability that guards must look at the arrival, and options have no typos" do
    for {options, callback, message} <- [
          {"guard: true", "update", ~r"Forest.Strict guards its creature but has no arrive/1"},
          {"guard: :yes", "arrive", ~r"Forest.Strict: guard must be true or false, got :yes"},
          {"gaurd: true", "arrive", ~r"Forest.Strict: unknown options \[:gaurd\]"},
          {"before: Wyram.Ability.Walk", "update",
           ~r"Forest.Strict: before must be a list of abilities, got Wyram.Ability.Walk"},
          {"after: [:walk, 1]", "update",
           ~r"Forest.Strict: after must be a list of abilities, got \[:walk, 1\]"},
          {"settings: [speed: {1, :boolean}], matches: [{Wyram.Ability.Walk, [:sped]}]", "update",
           ~r"Forest.Strict: matches names the setting :sped, which it doesn't have"},
          {"matches: [Wyram.Ability.Walk]", "update",
           ~r"Forest.Strict: matches must be a list of abilities with names of settings"}
        ] do
      source = """
      defmodule Forest.Strict do
        use Wyram.Ability, #{options}
        @impl true
        def #{callback}(turn), do: turn
      end
      """

      assert_raise CompileError, message, fn -> Code.compile_string(source) end
    end
  end

  test "content symbol collisions are rejected" do
    source =
      String.replace(
        content_source(),
        "defshaping Default, id: \"default\"",
        "defshaping Default, id: \"another\"\n      defshaping Default, id: \"default\""
      )

    assert {:error, diagnostics} = compile_plugin(source)
    assert Enum.any?(diagnostics, &(&1.code == :duplicate_content_module))
  end

  test "missing generated content modules are rejected" do
    assert {:error, diagnostics} =
             compile_plugin(content_source(), missing_module: Forest.Shaping.Default)

    assert Enum.any?(diagnostics, &(&1.code == :module_ownership_mismatch))
  end

  test "unknown nested model fields are rejected even for unselected models" do
    source =
      String.replace(content_source(), "defmodel Dwarf, id: \"dwarf\" do", """
      defmodel Unused, id: "unused" do
        %{bones: [%{name: "root", parent: nil, role: "root", pivot: [0.0, 0.0, 0.0], misspelled: true,
          boxes: [%{center: [0.0, 0.9, 0.0], size: [0.5, 1.8, 0.3], color: [180, 160, 120]}]}]}
      end
      defmodel Dwarf, id: "dwarf" do
      """)

    assert {:error, diagnostics} = compile_plugin(source)
    assert Enum.any?(diagnostics, &(&1.code == :invalid_content_configuration))
  end

  test "dependency content links across packages while transitive imports require a direct dependency" do
    base =
      compile_plugin!(String.replace(content_source(), "Forest", "CatalogBase"),
        app: :base,
        entry: CatalogBase
      )

    middle_source = """
    defmodule Middle do
      use Wyram.Plugin
      catalog Middle.Characters
    end
    defmodule Middle.Characters do
      use Wyram.Plugin.Catalog, kind: :character
      defcharacter Hero, id: "hero" do
        %{model: CatalogBase.Models.Dwarf, body: %Wyram.Character.Body{}, abilities: [%Wyram.Ability.Walk{}]}
      end
    end
    """

    middle =
      compile_plugin!(middle_source,
        app: :middle,
        entry: Middle,
        dependencies: %{"base" => dependency(base)}
      )

    assert middle.plugin.dependencies == ["base"]

    addon_source = """
    defmodule Addon do
      use Wyram.Plugin
      catalog Addon.Blocks
      game Addon.Game
    end
    defmodule Addon.Blocks do
      use Wyram.Plugin.Catalog, kind: :block
      defblock Ground, id: "ground"
    end
    defmodule Addon.Game do
      use Wyram.Game
      palette surface: Addon.Blocks.Ground, soil: Addon.Blocks.Ground, rock: Addon.Blocks.Ground
      player Middle.Characters.Hero
    end
    """

    addon =
      compile_plugin!(addon_source,
        app: :addon,
        entry: Addon,
        dependencies: %{"middle" => dependency(middle)}
      )

    assert hd(addon.catalog.game.models).id == "base:dwarf"

    source =
      String.replace(
        addon_source,
        "player Middle.Characters.Hero",
        "player CatalogBase.Characters.Hero"
      )

    assert {:error, diagnostics} =
             compile_plugin(source,
               app: :addon,
               entry: Addon,
               dependencies: %{"middle" => dependency(middle)}
             )

    assert Enum.any?(diagnostics, &(&1.code == :undeclared_content_dependency))
  end

  test "a connecting shape accepts tags declared here and on a direct dependency" do
    base =
      compile_plugin!(
        """
        defmodule Grove do
          use Wyram.Plugin, tags: ["wood"]
        end
        """,
        app: :grove,
        entry: Grove
      )

    source = """
    defmodule Forest do
      use Wyram.Plugin, tags: ["twig"]
      defblock Branch do
        capability %Wyram.Capability.Tags{names: ["forest:twig", "grove:wood"]}
        capability %Wyram.Capability.Geometry{shape: %Wyram.Shape.Connecting{holds: ["grove:wood"]}}
      end
    end
    """

    opts = [dependencies: %{"grove" => dependency(base)}]
    [block] = compile_plugin!(source, opts).catalog.blocks
    assert block.descriptor.tags == ["forest:twig", "grove:wood"]
    assert block.descriptor.geometry == %{primitive: :connecting, width: 4, holds: ["grove:wood"]}
    assert block.descriptor.collision.primitive == :connecting

    for {from, to, reason} <- [
          {"forest:twig", "forest:wood", "unknown tag forest:wood"},
          {"holds: [\"grove:wood\"]", "holds: [\"grove:bark\"]", "unknown tag grove:bark"},
          {"holds:", "width: 8, holds:", "width"},
          {"holds:", "width: 2.5, holds:", "width"}
        ] do
      assert {:error, [error | _]} = compile_plugin(String.replace(source, from, to), opts)
      assert error.message =~ reason
    end
  end

  defp dependency(artifact),
    do: %{interface: artifact.interface, interface_fingerprint: artifact.interface_fingerprint}

  defp invoke(module, function, args), do: apply(module, function, args)

  defp with_biome(source, biome, name) do
    source
    |> String.replace("  defbiome Woodland", biome <> "  defbiome Woodland")
    |> String.replace(
      "[Forest.Biomes.Woodland]",
      "[Forest.Biomes.Woodland, Forest.Biomes.#{name}]"
    )
  end

  defp content_source do
    """
    defmodule Forest do
      use Wyram.Plugin
      catalog Forest.Blocks
      catalog Forest.Models
      catalog Forest.Characters
      catalog Forest.Biomes
      catalog Forest.Shaping
      catalog Forest.WorldGen
      game Forest.Game
    end
    defmodule Forest.Blocks do
      use Wyram.Plugin.Catalog, kind: :block
      defblock Moss, id: "moss"
    end
    defmodule Forest.Models do
      use Wyram.Plugin.Catalog, kind: :model
      defmodel Dwarf, id: "dwarf" do
        %{bones: [%{name: "root", parent: nil, role: "root", pivot: [0.0, 0.0, 0.0],
          boxes: [%{center: [0.0, 0.9, 0.0], size: [0.5, 1.8, 0.3], color: [180, 160, 120]}]}]}
      end
    end
    defmodule Forest.Characters do
      use Wyram.Plugin.Catalog, kind: :character
      defcharacter Hero, id: "hero" do
        %{model: Forest.Models.Dwarf, body: %Wyram.Character.Body{}, abilities: [%Wyram.Ability.Walk{}]}
      end
    end
    defmodule Forest.Biomes do
      use Wyram.Plugin.Catalog, kind: :biome
      defbiome Woodland, id: "woodland" do
        %{realm: :surface, surface: Forest.Blocks.Moss, soil: Forest.Blocks.Moss, rock: Forest.Blocks.Moss}
      end
    end
    defmodule Forest.WorldGen do
      use Wyram.Plugin.Catalog, kind: :worldgen
      defworldgen Wilderness, id: "wilderness" do
        %{shaping: Forest.Shaping.Default, biomes: [Forest.Biomes.Woodland]}
      end
    end
    defmodule Forest.Shaping do
      use Wyram.Plugin.Catalog, kind: :shaping
      defshaping Default, id: "default"
    end
    defmodule Forest.Game do
      use Wyram.Game
      worldgen Forest.WorldGen.Wilderness
      player Forest.Characters.Hero
      spawn_policy :surface
    end
    """
  end

  # Only what a creature needs, because each mistake compiles a whole plugin.
  defp creature_source do
    """
    defmodule Forest do
      use Wyram.Plugin
      catalog Forest.Models
      catalog Forest.Characters
    end
    defmodule Forest.Models do
      use Wyram.Plugin.Catalog, kind: :model
      defmodel Dwarf, build: {Forest.RigFactory, :build}
    end
    defmodule Forest.RigFactory do
      defstruct []
      def build(id), do: %{Wyram.Character.Model.fallback() | id: id}
    end
    defmodule Forest.Glide do
      use Wyram.Ability, before: [Wyram.Ability.Walk], settings: [fall_speed: {2.0, {:number, 0.1, 25.0}}]
    end
    defmodule Forest.Characters do
      use Wyram.Plugin.Catalog, kind: :character
      defcharacter Hero do
        %{
          model: Forest.Models.Dwarf,
          body: %Wyram.Character.Body{radius: 0.375, postures: %{stand: {1.375, 1.125}}},
          abilities: [%Forest.Glide{}, %Wyram.Ability.Jump{}, %Wyram.Ability.Walk{walk_speed: 3.0}]
        }
      end
    end
    """
  end

  defp posed_source do
    creature_source()
    |> String.replace("  catalog Forest.Characters\n", """
      catalog Forest.Characters
      catalog Forest.Poses
      catalog Forest.Blocks
      game Forest.Game
    """)
    |> String.replace("abilities: [", """
    poses: %{glide: Forest.Poses.Spread, land: Forest.Poses.Crouch},
    abilities: [\
    """)
    |> Kernel.<>("""
    defmodule Forest.Blocks do
      use Wyram.Plugin.Catalog, kind: :block
      defblock Moss
    end
    defmodule Forest.Poses do
      use Wyram.Plugin.Catalog, kind: :pose
      defpose Spread do
        %{
          loop: :seconds,
          length: 1.5,
          touching: :nothing,
          look: :body,
          blend: 0.3,
          frames: [
            {0.0, %{root: 90, left_arm: {0, 80}}},
            {0.5, %{left_arm: {0, 95, -10}}}
          ]
        }
      end
      defpose Crouch do
        %{frames: [{0.0, %{left_leg: 60}}]}
      end
    end
    defmodule Forest.Game do
      use Wyram.Game
      palette surface: Forest.Blocks.Moss, soil: Forest.Blocks.Moss, rock: Forest.Blocks.Moss
      player Forest.Characters.Hero
    end
    """)
  end

  defp compile_plugin!(source, options \\ []) do
    assert {:ok, artifact} = compile_plugin(source, options)
    artifact
  end

  defp compile_plugin(source, options \\ []) do
    directory =
      Path.join(System.tmp_dir!(), "wyram-catalog-test-#{System.unique_integer([:positive])}")

    File.mkdir_p!(directory)

    Process.put(:catalog_test_project,
      app: Keyword.get(options, :app, :forest),
      version: "0.1.0",
      wyram_plugin: Keyword.get(options, :entry, Forest),
      deps: []
    )

    Mix.Project.push(Project)
    previous = Code.compiler_options(ignore_module_conflict: true)

    try do
      modules = Code.compile_string(source, "forest_catalog.ex")

      Enum.each(modules, fn {module, bytes} ->
        unless module == Keyword.get(options, :missing_module) do
          File.write!(Path.join(directory, Atom.to_string(module) <> ".beam"), bytes)
        end
      end)

      Compiler.compile_entry(Keyword.get(options, :entry, Forest),
        catalog_path: Path.join(directory, "catalog.term"),
        compile_path: directory,
        dependencies: Keyword.get(options, :dependencies, %{})
      )
    after
      Code.compiler_options(previous)
      Mix.Project.pop()
      Process.delete(:catalog_test_project)
      File.rm_rf!(directory)
    end
  end
end
