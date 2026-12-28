defmodule Wyram.Character.ModelTest do
  use ExUnit.Case, async: true
  alias Wyram.Character.{Catalog, Definition, Model, Pose}

  test "original model import validates geometry and ordered skeleton references" do
    model = Model.fallback()
    assert :ok = Model.validate(model)
    assert Model.to_wire(model).id == "default"
    assert {:error, :invalid_character_model} = Model.validate(%{model | base_height: 0})
    [root] = model.bones

    assert {:error, :invalid_character_model} =
             Model.validate(%{model | bones: [%{root | parent: "missing"}]})

    assert {:error, :invalid_character_model} = Model.validate(%{model | bones: [root, root]})
    [box] = root.boxes
    bad = %{root | boxes: [%{box | size: [0, 1, 1]}]}
    assert {:error, :invalid_character_model} = Model.validate(%{model | bones: [bad]})
    bad = %{root | boxes: [%{box | center: [0, -4, 0]}]}
    assert {:error, :invalid_character_model} = Model.validate(%{model | bones: [bad]})
  end

  test "a creature can use one pose under many names, and only poses that exist" do
    pose = %Pose{id: "test:wave", frames: [%{at: 0.0, joints: %{"head" => [9, 0, 0]}}]}
    definition = %{Definition.player() | poses: %{"a" => pose.id, "a_left" => pose.id}}
    assert :ok = Catalog.validate([Model.fallback()], [definition], [pose])
    lost = put_in(definition.poses["b"], "test:lost")

    assert {:error, :invalid_character_catalog} =
             Catalog.validate([Model.fallback()], [lost], [pose])
  end

  test "a game has at most 1024 poses, which is also what the client takes" do
    many =
      for n <- 1..1024,
          do: %Pose{id: "test:p#{n}", frames: [%{at: 0.0, joints: %{"head" => [9, 0, 0]}}]}

    check = &Catalog.validate([Model.fallback()], [Definition.player()], &1)
    assert :ok = check.(many)
    one = %{hd(many) | id: "test:one"}
    assert {:error, :invalid_character_catalog} = check.([one | many])
  end

  test "catalog rejects invalid roster and model substitution" do
    catalog = %{models: [Model.fallback()], definitions: [Definition.player()]}
    assert [%Definition{id: "player", model: "default"}] = catalog.definitions
    assert :ok = Catalog.validate(catalog.models, catalog.definitions)
    duplicate = catalog.definitions ++ catalog.definitions
    assert {:error, :invalid_character_catalog} = Catalog.validate(catalog.models, duplicate)
    missing = %{hd(catalog.definitions) | model: "missing"}
    assert {:error, :invalid_character_catalog} = Catalog.validate(catalog.models, [missing])
    assert {:error, :invalid_character_catalog} = Catalog.validate(catalog.models, [])
  end
end
