defmodule Wyram.Engine.WorldGenTest do
  use ExUnit.Case, async: true
  alias Wyram.Block.Ref
  alias Wyram.Engine.{Native, WorldGenerator}
  alias Wyram.WorldGen.{Biome, Config, Part, Structure, Weather}

  test "shared native generation preserves seed, datum, finite height and block handles" do
    config = config()

    assert {:ok, context} =
             WorldGenerator.compile(config, 2026, [], %{"game:stone" => 42, "game:water" => 17})

    assert context.bounds == {-1024, 1023}
    [{_, bedrock}, {_, ceiling}] = WorldGenerator.chunks(context, [{0, -64, 0}, {0, 64, 0}])
    assert {:ok, 42} = Native.read_block(bedrock, 0, 0, 0)
    assert ceiling == <<0, 0>>
    deep = WorldGenerator.chunks(context, for(y <- -63..-10, do: {0, y, 0}))
    assert Enum.any?(deep, fn {_, data} -> data == <<42, 0>> end)
    assert {:ok, columns} = Native.sample_world(context.resource, [{0, 0}, {-4096, 2048}])
    assert Enum.all?(columns, &(length(&1.climate) == 6 and Enum.sum(&1.weights) == 1.0))
    blocks = %{"game:stone" => 42, "game:water" => 17}
    described = WorldGenerator.describe(config, nil, blocks)
    assert described == WorldGenerator.describe(%{config | seed: 7}, nil, blocks)
    refute described == WorldGenerator.describe(%{config | relief: 80}, nil, blocks)
    assert {:error, _} = WorldGenerator.open(%{described | algorithm: "unknown"}, 1)
  end

  test "native decoder rejects invalid field counts and oversized generation batches" do
    wire = WorldGenerator.wire(config(), %{"game:stone" => 42, "game:water" => 17})
    assert {:error, _} = Native.compile_generator(1, %{wire | fields: []})
    assert {:error, _} = Native.compile_generator(1, %{wire | height: 2049})

    assert {:ok, context} =
             WorldGenerator.compile(config(), 1, [], %{"game:stone" => 42, "game:water" => 17})

    assert {:error, _} =
             Native.generate_world_chunks(context.resource, List.duplicate({0, 0, 0}, 33))
  end

  test "structures reach the native generator with their resolved blocks" do
    bone = Ref.new!("game", "bone")
    blocks = %{"game:stone" => 42, "game:water" => 17, "game:bone" => 9}
    spine = Part.new!(%{block: bone, from: {-90, 20, 0}, to: {90, 20, 0}, radius: {5, 2}})
    rib = %{block: bone, from: {0, 20, 0}, to: {0, 0, 30}, radius: 2, repeat: 4, step: {15, 0, 0}}
    structure = Structure.new!(%{parts: [spine, Part.new!(rib)], density: 1})
    config = config()
    config = %{config | biomes: Enum.map(config.biomes, &%{&1 | structures: [structure]})}
    assert {:ok, context} = WorldGenerator.compile(config, 2026, nil, blocks)

    assert {:ok, anchors} =
             Native.structure_anchors(context.resource, {-4096, -4096}, {4096, 4096})

    {x, y, z} = hd(anchors)
    key = {Integer.floor_div(x, 16), Integer.floor_div(y + 20, 16), Integer.floor_div(z, 16)}
    [{^key, chunk}] = WorldGenerator.chunks(context, [key])
    at = {Integer.mod(x, 16), Integer.mod(y + 20, 16), Integer.mod(z, 16)}
    assert {:ok, [9]} = Native.read_blocks(chunk, [at])
    assert {:error, _} = Native.structure_anchors(context.resource, {0, 0}, {100_000, 0})
  end

  test "a world keeps the weather of its biomes and older worlds get the usual one" do
    blocks = %{"game:stone" => 42, "game:water" => 17}
    config = config()
    dry = Weather.new!(%{rain: 0, clouds: 0.1, storms: 1, fog: 0.5})
    dry_config = %{config | biomes: Enum.map(config.biomes, &%{&1 | weather: dry})}
    described = WorldGenerator.describe(dry_config, nil, blocks)
    {:ok, context} = WorldGenerator.open(described, 5)
    assert context.weather == [%{clouds: 0.1, rain: 0.0, storms: 1.0, fog: 0.5}]

    old =
      update_in(described.settings.biomes, fn biomes ->
        Enum.map(biomes, &Map.delete(&1, :weather))
      end)

    usual = Map.from_struct(%Weather{})
    assert {:ok, %{weather: [^usual]}} = WorldGenerator.open(old, 5)
    layers = WorldGenerator.describe(nil, [1, 2, 3], blocks)
    assert {:ok, %{weather: [^usual]}} = WorldGenerator.open(layers, 5)
  end

  test "worlds saved before borders and structures existed keep their terrain" do
    blocks = %{"game:stone" => 42, "game:water" => 17}
    [first] = config().biomes
    second = %{first | id: "game:other", surface: Ref.new!("game", "water")}
    config = %{config() | biomes: [first, second], borders: nil}
    described = WorldGenerator.describe(config, nil, blocks)

    old =
      update_in(described.settings, fn settings ->
        settings
        |> Map.delete(:borders)
        |> Map.update!(:biomes, fn biomes -> Enum.map(biomes, &Map.delete(&1, :structures)) end)
      end)

    keys = for x <- 0..3, y <- -1..3, do: {x, y, 0}
    {:ok, before} = WorldGenerator.open(old, 5)
    {:ok, same} = WorldGenerator.open(described, 5)
    assert WorldGenerator.chunks(before, keys) == WorldGenerator.chunks(same, keys)
  end

  defp config do
    ref = Ref.new!("game", "stone")

    Config.new!(%{
      biomes: [
        Biome.new!(%{
          id: "wilds",
          surface: ref,
          soil: ref,
          rock: ref,
          water: Ref.new!("game", "water")
        })
      ]
    })
  end
end
