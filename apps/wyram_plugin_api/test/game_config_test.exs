defmodule Wyram.GameConfigTest do
  use ExUnit.Case, async: true

  alias Wyram.Block.Ref
  alias Wyram.Character.{Body, Catalog, Definition, Model, Pose}
  alias Wyram.Game.Config
  alias Wyram.WorldGen.Biome
  alias Wyram.WorldGen.Config, as: WorldGenConfig

  test "generation has one source of truth and a worldgen game needs no fallback palette" do
    ref = Ref.new!("game", "grass")

    biome =
      Biome.new!(%{id: "game:woodland", realm: :surface, surface: ref, soil: ref, rock: ref})

    worldgen = WorldGenConfig.new!(%{biomes: [biome]})
    assert {:ok, config} = Config.new(%{worldgen: worldgen})
    assert is_nil(config.palette)
    assert Config.references(config) == WorldGenConfig.references(worldgen)
    assert {:error, :ambiguous_generation} = Config.new(%{worldgen: worldgen, palette: palette()})
    assert {:error, :missing_generation} = Config.new(%{})
  end

  test "a game configuration contains logical palette refs and validated character data" do
    models = [Model.fallback()]
    characters = [Definition.player("default")]

    assert {:ok, config} =
             create(%{
               palette: palette(),
               models: models,
               characters: characters
             })

    assert config.palette == palette()
    assert config.models == models
    assert config.characters == characters
  end

  test "missing or forged palette refs cannot enter compiled game configuration" do
    assert {:error, :invalid_palette} = create(%{palette: %{}})

    assert {:error, :invalid_palette} =
             create(%{palette: Map.put(palette(), :surface, "game:grass")})

    assert {:error, :invalid_palette} =
             create(%{
               palette: Map.put(palette(), :soil, %Ref{plugin_id: "game", local_id: "bad:id"})
             })
  end

  test "character failures are rejected during configuration construction" do
    heavy = %{Definition.player() | body: %Body{gravity: -1}}

    assert {:error, :invalid_character_catalog} =
             create(%{palette: palette(), characters: [heavy]})

    assert {:error, :invalid_character_catalog} =
             create(%{palette: palette(), models: []})

    assert {:error, :invalid_character_catalog} =
             create(%{palette: palette(), characters: []})
  end

  test "configuration fields are checked and defaults are complete public data" do
    assert {:error, :unknown_game_field} =
             create(%{palette: palette(), charcters: [Definition.player()]})

    assert {:ok, config} = create(%{palette: palette()})
    assert config.characters == [Definition.player()]
    assert :ok == Catalog.validate(config.models, config.characters)
  end

  test "bang and validation APIs reject forged bodies instead of accepting extra fields" do
    forged = %{Definition.player() | body: Map.put(%Body{}, :unknown_tuning, 1)}

    assert_raise ArgumentError, fn ->
      Config.new!(%{palette: palette(), characters: [forged]})
    end

    {:ok, valid} = create(%{palette: palette()})

    assert {:error, :invalid_character_catalog} =
             Config.validate(%{valid | characters: [forged]})
  end

  test "an old profile points to bodies and abilities" do
    error =
      assert_raise ArgumentError, fn ->
        Config.new!(%{palette: palette(), profile: %{walk_speed: 3.0}})
      end

    for hint <- ["defcharacter", ":body", ":abilities"], do: assert(error.message =~ hint)
  end

  test "malformed character structs produce validation errors instead of key errors" do
    bodiless = %{Definition.player() | body: Map.delete(%Body{}, :gravity)}

    assert {:error, :invalid_character_catalog} =
             create(%{palette: palette(), characters: [bodiless]})

    model = Map.delete(Model.fallback(), :id)
    assert {:error, :invalid_character_catalog} = create(%{palette: palette(), models: [model]})
  end

  test "poses that a character names must come with the game, each once" do
    pose = Pose.new!(%{id: "game:hang", frames: [{0.0, %{left_arm: 170}}]})
    hero = %{Definition.player() | poses: %{"hang" => "game:hang"}}
    attrs = %{palette: palette(), characters: [hero], poses: [pose]}

    assert {:ok, config} = create(attrs)
    assert config.poses == [pose]
    assert :ok = Config.validate(config)

    for poses <- [[], [pose, pose], [%{pose | length: -1}], [Map.put(pose, :extra, 1)], :hang] do
      assert {:error, :invalid_character_catalog} = create(%{attrs | poses: poses})
    end
  end

  test "nested model bones and boxes reject unknown fields" do
    model = Model.fallback()
    [bone] = model.bones

    extended_bone = Map.put(bone, :unvalidated_extension, :accepted)
    extended_bone_model = %{model | bones: [extended_bone]}

    assert {:error, :invalid_character_catalog} =
             create(%{palette: palette(), models: [extended_bone_model]})

    [box] = bone.boxes
    extended_box = Map.put(box, :unvalidated_extension, :accepted)

    assert {:error, :invalid_character_catalog} =
             create(%{
               palette: palette(),
               models: [%{model | bones: [%{bone | boxes: [extended_box]}]}]
             })

    {:ok, valid_config} = create(%{palette: palette()})

    assert {:error, :invalid_character_catalog} =
             Config.validate(%{valid_config | models: [extended_bone_model]})
  end

  test "character definitions reject malformed nested abilities" do
    walk = Map.put(%Wyram.Ability.Walk{}, :unvalidated_extension, :accepted)
    character = %{Definition.player() | abilities: [walk]}

    assert {:error, :invalid_character_catalog} =
             create(%{palette: palette(), characters: [character]})
  end

  defp palette do
    %{
      surface: Ref.new!("game", "grass"),
      soil: Ref.new!("game", "dirt"),
      rock: Ref.new!("game", "stone")
    }
  end

  defp create(attrs), do: Config.new(attrs)
end
