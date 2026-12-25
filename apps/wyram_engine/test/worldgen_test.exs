defmodule Wyram.Engine.WorldGenTest do
  use ExUnit.Case, async: true
  alias Wyram.Block.Ref
  alias Wyram.Engine.{Native, WorldGenerator}

  alias Wyram.WorldGen.{
    Air,
    Biome,
    Config,
    Cover,
    Feature,
    Hall,
    Islands,
    Part,
    Realms,
    Rooms,
    Sealed,
    Structure,
    Weather
  }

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
    assert Enum.all?(columns, &(length(&1.climate) == 6 and &1.land == 0 and &1.roof == nil))
    blocks = %{"game:stone" => 42, "game:water" => 17}
    described = WorldGenerator.describe(config, nil, blocks)
    assert described == WorldGenerator.describe(%{config | seed: 7}, nil, blocks)
    refute described == WorldGenerator.describe(%{config | relief: 80}, nil, blocks)
    assert {:error, _} = WorldGenerator.open(%{described | algorithm: "unknown"}, 1)
  end

  test "an earlier density-4 tree still opens with the same blocks" do
    game = config()
    [land] = game.biomes

    tree =
      Feature.new!(%{
        kind: :tree,
        block: land.rock,
        accent: land.rock,
        radius: 6,
        height: 14,
        density: 1,
        support_depth: 4
      })

    game = %{game | biomes: [%{land | features: [tree]}]}
    desc = WorldGenerator.describe(game, nil, %{"game:stone" => 42, "game:water" => 17})
    [biome] = desc.settings.biomes
    earlier = [{0, 42, 42, 32, 1.0, {6, 14, 1, 4, false}}]
    saved = put_in(desc.settings.biomes, [%{biome | features: earlier}])
    assert {:ok, old} = WorldGenerator.open(saved, 2026)
    assert {:ok, current} = WorldGenerator.open(desc, 2026)
    keys = for x <- 40..42, z <- 40..42, y <- 0..2, do: {x, y, z}
    assert WorldGenerator.chunks(old, keys) == WorldGenerator.chunks(current, keys)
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

  test "each realm takes the blocks and the air of its own biomes, at heights the game chooses" do
    names = ~w(land floor deep sky water)
    blocks = names |> Enum.with_index(1) |> Map.new(fn {name, id} -> {"game:" <> name, id} end)
    ground = fn name -> Map.new([:surface, :soil, :rock], &{&1, Ref.new!("game", name)}) end

    biomes = [
      %{id: "a", realm: :skies} |> Map.merge(ground.("sky")),
      %{id: "b", realm: :underworld, rock: Ref.new!("game", "deep")},
      %{id: "c", realm: :ocean, water: Ref.new!("game", "water")} |> Map.merge(ground.("floor")),
      %{id: "d", realm: :surface} |> Map.merge(ground.("land"))
    ]

    # Each biome has a haze of its own, which tells it apart.
    biomes =
      for {biome, i} <- Enum.with_index(biomes, 1), do: Map.put(biome, :air, Air.new!(%{haze: i}))

    realms = Realms.new!(%{skies: {300, 700}, underworld: {-900, -200}})
    config = Config.new!(%{biomes: Enum.map(biomes, &Biome.new!/1), realms: realms, carvers: []})
    assert {:ok, context} = WorldGenerator.compile(config, 5, nil, blocks)
    assert Enum.map(context.air, & &1.haze) == [4.0, 3.0, 2.0, 1.0]

    near = fn y -> Enum.map(Native.air_at(context.resource, {0, y, 0}), &Float.round(&1, 6)) end
    assert near.(-800) == [0.0, 0.0, 1.0, 0.0]
    assert near.(600) == [0.0, 0.0, 0.0, 1.0]
    assert_in_delta Enum.sum(Native.air_at(context.resource, {0, -200, 0})), 1.0, 1.0e-9

    places = for x <- -40..40, z <- -40..40, do: {x * 64, z * 64}
    {:ok, columns} = places |> Enum.take(4096) |> then(&Native.sample_world(context.resource, &1))
    places = Enum.zip(places, columns)

    block = fn {{x, z}, _}, y ->
      [{_, chunk}] =
        WorldGenerator.chunks(context, [{div(x, 16), Integer.floor_div(y, 16), div(z, 16)}])

      {:ok, id} = Native.read_block(chunk, 0, Integer.mod(y, 16), 0)
      id
    end

    land = Enum.find(places, fn {_, column} -> column.height > 20 end)
    sea = Enum.find(places, fn {_, column} -> column.height < -40 end)
    island = Enum.find(places, fn {_, column} -> column.island end)
    assert block.(land, elem(land, 1).height) == 1
    assert {block.(sea, -1), block.(sea, elem(sea, 1).height)} == {5, 2}
    for place <- [land, sea], do: assert(block.(place, -700) == 3)
    {low, top} = elem(island, 1).island
    assert block.(island, top) == 4
    assert low >= 300 and top <= 700
  end

  test "islands lie in the layers of the game, and their brooks hold what its waterfall names" do
    blocks =
      Map.new(Enum.with_index(~w(land sky brook mist), 1), fn {name, id} ->
        {"game:" <> name, id}
      end)

    ref = &Ref.new!("game", &1)
    ground = fn name -> Map.new([:surface, :soil, :rock], &{&1, ref.(name)}) end
    fall = %{kind: :waterfall, block: ref.("brook"), accent: ref.("mist"), density: 1, radius: 12}
    fall = Feature.new!(Map.merge(fall, %{height: 40, salt: 401}))
    sky = Map.merge(ground.("sky"), %{id: "a", realm: :skies, features: [fall]})

    biomes = [
      Biome.new!(sky),
      Biome.new!(Map.merge(ground.("land"), %{id: "d", realm: :surface}))
    ]

    layers = [{500, 585}, {615, 735}]
    islands = Islands.new!(%{layers: layers})
    config = Config.new!(%{biomes: biomes, islands: islands, carvers: []})
    assert {:ok, context} = WorldGenerator.compile(config, 2026, nil, blocks)

    places = for x <- -32..31, z <- -32..31, do: {x * 32, z * 32}
    {:ok, columns} = Native.sample_world(context.resource, places)
    found = for {{x, z}, %{island: {low, top}}} <- Enum.zip(places, columns), do: {x, z, low, top}

    layer = fn {_, _, low, top} ->
      Enum.find_index(layers, fn {a, b} -> a <= low and top <= b end)
    end

    assert found |> Enum.map(layer) |> Enum.uniq() |> Enum.sort() == [0, 1]

    # Somewhere near an island, water runs in a brook and ends in mist.
    assert Enum.any?(found, fn {x, z, _, top} ->
             keys =
               for cx <- -1..1,
                   cy <- -4..0,
                   cz <- -1..1,
                   do: {div(x, 16) + cx, div(top, 16) + cy, div(z, 16) + cz}

             chunks = WorldGenerator.chunks(context, keys)

             holds? = fn id ->
               Enum.any?(
                 chunks,
                 &match?({:ok, [_ | _]}, Native.liquid_positions(elem(&1, 1), [id]))
               )
             end

             holds?.(3) and holds?.(4)
           end)
  end

  test "rooms, their cover and what hangs in them reach the native generator" do
    names = ~w(stone water deep glow crystal)
    blocks = names |> Enum.with_index(1) |> Map.new(fn {name, id} -> {"game:" <> name, id} end)
    crystal = Ref.new!("game", "crystal")
    hanging = %{kind: :cluster, block: crystal, accent: crystal, hangs: true}
    # Every place where a cluster can hang has one.
    hanging = Map.merge(hanging, %{spacing: 16, density: 1, radius: 3, height: 6})

    deep =
      Biome.new!(%{
        id: "deep",
        realm: :underworld,
        rock: Ref.new!("game", "deep"),
        rooms: Rooms.new!(%{density: 1, height: {40, 60}}),
        cover: [Cover.new!(%{on: :floor, block: Ref.new!("game", "glow"), threshold: 0})],
        features: [Feature.new!(hanging)]
      })

    config = config()
    config = %{config | biomes: config.biomes ++ [deep], carvers: []}
    assert {:ok, context} = WorldGenerator.compile(config, 2026, nil, blocks)
    assert {:ok, [_ | _] = rooms} = Native.cave_rooms(context.resource, {-400, -400}, {400, 400})
    assert Enum.all?(rooms, &(&1.height in 40..60))
    %{place: {x, y, z}, height: height} = hd(rooms)
    from = Integer.floor_div(y - 8, 16)
    {cx, cz} = {Integer.floor_div(x, 16), Integer.floor_div(z, 16)}

    keys = for cy <- from..(from + 5), dx <- -1..1, dz <- -1..1, do: {cx + dx, cy, cz + dz}

    found =
      for keys <- Enum.chunk_every(keys, 32),
          {_, chunk} <- WorldGenerator.chunks(context, keys),
          places = for(x <- 0..15, y <- 0..15, z <- 0..15, do: {x, y, z}),
          {:ok, ids} = Native.read_blocks(chunk, places),
          id <- ids,
          uniq: true,
          do: id

    assert height > 0 and Enum.sort(found) == [0, 3, 4, 5]
    assert {:error, _} = Native.cave_rooms(context.resource, {0, 0}, {100_000, 0})
  end

  test "the hall of a structure reaches the native generator" do
    blocks = %{"game:stone" => 1, "game:water" => 2, "game:deep" => 3, "game:bone" => 9}
    bone = Ref.new!("game", "bone")
    spine = Part.new!(%{block: bone, from: {-30, 4, 0}, to: {30, 4, 0}, radius: 3})

    found = fn hall ->
      remains = Structure.new!(%{parts: [spine], spacing: 128, density: 1, hall: hall})
      rock = Ref.new!("game", "deep")
      deep = Biome.new!(%{id: "deep", realm: :underworld, rock: rock, structures: [remains]})
      config = config()
      config = %{config | biomes: config.biomes ++ [deep], carvers: []}
      assert {:ok, context} = WorldGenerator.compile(config, 2026, nil, blocks)
      assert {:ok, anchors} = Native.structure_anchors(context.resource, {0, 0}, {127, 127})
      [{x, y, z}] = anchors
      # Beside the spine, between the floor and the lowest ceiling.
      key = fn dx ->
        {Integer.floor_div(x + dx, 16), Integer.floor_div(y, 16), Integer.floor_div(z, 16)}
      end

      keys =
        Enum.uniq(
          for dx <- -16..16//16, dy <- 0..1, {cx, cy, cz} = key.(dx), do: {cx, cy + dy, cz}
        )

      places = for x <- 0..15, y <- 0..15, z <- 0..15, do: {x, y, z}

      for {_, chunk} <- WorldGenerator.chunks(context, keys),
          {:ok, ids} = Native.read_blocks(chunk, places),
          id <- ids,
          uniq: true,
          do: id
    end

    # Without a hall and in solid rock, nothing is open. A hall opens the rock around it.
    assert Enum.sort(found.(nil)) == [3, 9]
    assert Enum.sort(found.(Hall.new!(%{open: 0, partly: 0}))) == [3, 9]
    assert Enum.sort(found.(Hall.new!(%{open: 1, partly: 0}))) == [0, 3, 9]
  end

  test "sealed caverns, their trail and what grows in them reach the native generator" do
    names = ~w(stone water deep vein shard)
    blocks = names |> Enum.with_index(1) |> Map.new(fn {name, id} -> {"game:" <> name, id} end)
    shard = Ref.new!("game", "shard")

    grown = %{kind: :cluster, block: shard, accent: shard, spacing: 16, density: 1}
    sealed = %{distance: 128, trail: Ref.new!("game", "vein"), features: [Feature.new!(grown)]}
    rooms = Rooms.new!(%{density: 1, height: {40, 60}, sealed: Sealed.new!(sealed)})
    deep = %{id: "deep", realm: :underworld, rock: Ref.new!("game", "deep"), rooms: rooms}
    config = config()
    config = %{config | biomes: config.biomes ++ [Biome.new!(deep)], carvers: []}
    assert {:ok, context} = WorldGenerator.compile(config, 2026, nil, blocks)
    assert {:ok, rooms} = Native.cave_rooms(context.resource, {-600, -600}, {600, 600})
    {sealed, open} = Enum.split_with(rooms, & &1.sealed)
    assert Enum.all?(sealed, &(&1.entrance == nil)) and length(open) > length(sealed)
    {x, y, z} = hd(sealed).place
    {cx, cy, cz} = {Integer.floor_div(x, 16), Integer.floor_div(y, 16), Integer.floor_div(z, 16)}
    # From the middle of the cavern to its wall.
    keys = for dx <- 0..4, dy <- 0..2, do: {cx + dx, cy + dy, cz}
    places = for x <- 0..15, y <- 0..15, z <- 0..15, do: {x, y, z}

    found =
      for {_, chunk} <- WorldGenerator.chunks(context, keys),
          {:ok, ids} = Native.read_blocks(chunk, places),
          id <- ids,
          uniq: true,
          do: id

    assert Enum.sort(found) == [0, 3, 4, 5]
  end

  test "a world keeps the weather of its biomes and simple layers get the usual one" do
    blocks = %{"game:stone" => 42, "game:water" => 17}
    config = config()
    dry = Weather.new!(%{rain: 0, clouds: 0.1, storms: 1, fog: 0.5})
    dry_config = %{config | biomes: Enum.map(config.biomes, &%{&1 | weather: dry})}
    described = WorldGenerator.describe(dry_config, nil, blocks)
    {:ok, context} = WorldGenerator.open(described, 5)
    assert context.weather == [%{clouds: 0.1, rain: 0.0, storms: 1.0, fog: 0.5}]

    # A world that was saved before its clouds had heights opens with the usual ones.
    older = %{described | settings: Map.delete(described.settings, :clouds)}
    assert {:ok, %{clouds: [600, 750, 950]}} = WorldGenerator.open(older, 5)

    usual = Map.from_struct(%Weather{})
    layers = WorldGenerator.describe(nil, [1, 2, 3], blocks)
    assert {:ok, %{weather: [^usual]}} = WorldGenerator.open(layers, 5)
  end

  defp config do
    ref = Ref.new!("game", "stone")

    Config.new!(%{
      biomes: [
        Biome.new!(%{
          id: "wilds",
          realm: :surface,
          surface: ref,
          soil: ref,
          rock: ref,
          water: Ref.new!("game", "water")
        })
      ]
    })
  end
end
