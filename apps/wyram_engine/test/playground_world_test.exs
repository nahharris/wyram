defmodule Wyram.Playground.WorldTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.{Native, RegionSave, WorldGenerator, WorldSave}
  alias Wyram.Playground

  @moduletag :tmp_dir
  @blocks %{
    "wyram:grass" => 1,
    "wyram:dirt" => 2,
    "wyram:stone" => 3,
    "wyram:wood" => 4,
    "wyram:ice" => 5,
    "wyram:water" => 6,
    "wyram:lava" => 7,
    "wyram:trampoline" => 8,
    "wyram:puffcap" => 9,
    "test_playground:smooth" => 10
  }

  # What the plugin manager reports for the world it opened.
  defp open(root) do
    registry = %{
      blocks: @blocks,
      versions: %{"wyram" => "0.1.0"},
      worldgen: nil,
      palette: [1, 2, 3]
    }

    {:ok, _, world} = WorldSave.select(root, "playground", fn _ -> {:ok, registry} end)
    saved = world.metadata
    %{world | metadata: saved || WorldSave.new(registry, 1)} |> Map.put(:saved, saved)
  end

  defp block(world, {x, y, z}) do
    [cx, cy, cz] = for at <- [x, y, z], do: Integer.floor_div(at, 16)
    region = {Integer.floor_div(cx, 4), Integer.floor_div(cz, 4)}
    key = {cx, cy, cz}

    chunks =
      case RegionSave.read(RegionSave.path(world.directory, region)) do
        {:ok, nil} -> %{}
        {:ok, save} -> save.chunks
      end

    data =
      case chunks do
        %{^key => chunk} -> chunk.data
        _ -> world |> generation() |> WorldGenerator.chunks([key]) |> hd() |> elem(1)
      end

    {:ok, id} =
      Native.read_block(data, Integer.mod(x, 16), Integer.mod(y, 16), Integer.mod(z, 16))

    id
  end

  defp generation(world) do
    {:ok, generation} = WorldGenerator.open(world.saved.generator, world.saved.seed)
    generation
  end

  test "a new playground holds every course on flat ground", %{tmp_dir: root} do
    assert Playground.prepare(open(root)) == :built
    world = open(root)
    assert world.name == "playground"

    for course <- Playground.layout(), {_, {x, y, z}} <- course.starts do
      feet = {floor(x), floor(y), floor(z)}
      assert block(world, feet) == 0
      assert block(world, put_elem(feet, 1, floor(y) - 1)) != 0
    end

    walls = Enum.find(Playground.layout(), &(&1.id == "walls"))
    {_, {x, _, _}} = List.keyfind(walls.starts, 3, 0)
    assert for(y <- 0..3, do: block(world, {floor(x), y, -1})) == [3, 4, 3, 0]
    assert block(world, {-500, -1, 500}) == 1
    assert block(world, {-500, 0, 500}) == 0
  end

  test "courses stand apart from each other" do
    for [left, right] <- Enum.chunk_every(Playground.layout(), 2, 1, :discard) do
      assert Playground.Course.width(left).last + 2 < Playground.Course.width(right).first
    end
  end

  test "play starts at the chosen course, or at the first one", %{tmp_dir: root} do
    Playground.prepare(open(root))
    [first | _] = Playground.layout()
    {_, {x, _, z}} = hd(first.starts)
    assert generation(open(root)).spawn == {floor(x), 0, floor(z)}

    assert Playground.prepare(open(root), "track") == :kept
    track = Enum.find(Playground.layout(), &(&1.id == "track"))
    {_, {x, _, z}} = hd(track.starts)
    assert generation(open(root)).spawn == {floor(x), 0, floor(z)}

    assert_raise ArgumentError, ~r/no course "moon".*walls/, fn ->
      Playground.prepare(open(root), "moon")
    end
  end

  test "edits are kept until a reset restores the original", %{tmp_dir: root} do
    Playground.prepare(open(root))
    region = RegionSave.path(open(root).directory, {0, -1})
    original = File.read!(region)
    File.write!(region, "edited")

    assert Playground.prepare(open(root)) == :kept
    assert File.read!(region) == "edited"

    :ok = Playground.reset(root)
    assert Playground.prepare(open(root)) == :built
    assert File.read!(region) == original
  end

  test "a playground built from other courses is kept and reported", %{tmp_dir: root} do
    Playground.prepare(open(root))
    File.write!(Path.join(root, "playground/courses"), "other")
    assert Playground.prepare(open(root)) == :outdated
  end

  test "a world that is not a playground is never changed", %{tmp_dir: root} do
    world = open(root)
    :ok = WorldSave.write(world.directory, world.metadata)
    before = File.read!(Path.join(world.directory, "world.json"))

    assert_raise ArgumentError, ~r/not a playground/, fn -> Playground.reset(root) end
    assert_raise ArgumentError, ~r/not a playground/, fn -> Playground.prepare(open(root)) end
    assert File.read!(Path.join(world.directory, "world.json")) == before

    other = %{open(root) | name: "default"}
    assert_raise ArgumentError, ~r/-Reset/, fn -> Playground.prepare(other) end
  end

  test "the dummies stand in their course, and in no other world" do
    dummy = %{id: "x", model: "m", poses: %{struck: "s"}, position: nil, yaw: 0.0, pitch: 0.0}

    registry = %{
      content: %{
        {:character, "test_playground:light_dummy"} => dummy,
        {:model, "m"} => %{id: "m"},
        {:pose, "s"} => %{id: "s"}
      },
      character_models: [%{id: "dwarf"}],
      character_poses: [%{id: "s"}]
    }

    assert Playground.populate(registry, %{name: "default"}) == registry
    populated = Playground.populate(registry, %{name: "playground"})
    course = Enum.find(Playground.layout(), &(&1.id == "combat"))

    # Only one kind of dummy is there. The others are left out.
    assert Map.new(populated.placed, &{&1.id, &1.position}) ==
             for(
               {id, "test_playground:light_dummy", at, _} <- course.creatures,
               into: %{},
               do: {id, at}
             )

    assert Enum.map(populated.character_models, & &1.id) == ["dwarf", "m"]
    assert Enum.map(populated.character_poses, & &1.id) == ["s"]
  end
end
