defmodule Wyram.Engine.WorldGenTest do
  use ExUnit.Case, async: true
  alias Wyram.Block.Ref
  alias Wyram.Engine.{BlockRegistry, Native, WorldGenerator, WorldSave}

  alias Wyram.WorldGen.{
    Air,
    Biome,
    Config,
    Cover,
    Feature,
    Field,
    Grove,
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
    assert described.settings.rift_spread == 0
    earlier = update_in(described.settings, &Map.drop(&1, [:rift_spread, :surface_flows]))
    assert {:ok, old} = WorldGenerator.open(earlier, 2026)
    assert {:ok, current} = WorldGenerator.open(described, 2026)
    keys = [{-2, 1, 4}, {0, 0, 0}]
    assert WorldGenerator.chunks(old, keys) == WorldGenerator.chunks(current, keys)
    assert {:error, _} = WorldGenerator.open(%{described | algorithm: "unknown"}, 1)
  end

  test "settings saved before they had names still open with the same blocks" do
    names = ~w(stone water bone leaf root branch trail moss)
    blocks = names |> Enum.with_index(1) |> Map.new(fn {name, id} -> {"game:" <> name, id} end)
    ref = &Ref.new!("game", &1)

    tree =
      Feature.new!(%{
        kind: :tree,
        block: ref.("branch"),
        accent: ref.("leaf"),
        root: ref.("root"),
        branch: ref.("branch"),
        radius: 6,
        height: 14,
        density: 1,
        support_depth: 4,
        salt: 3
      })

    moss = Feature.new!(%{kind: :boulder, block: ref.("moss"), accent: ref.("moss"), density: 1})
    bone = Part.new!(%{block: ref.("bone"), from: {-30, 4, 0}, to: {30, 4, 0}, radius: {3, 2}})

    remains =
      Structure.new!(%{parts: [bone], density: 1, scale: {1, 2}, wear: 0.25, hall: %Hall{}})

    rooms =
      Rooms.new!(%{density: 1, sealed: Sealed.new!(%{trail: ref.("trail"), features: [moss]})})

    ground = Map.new([:surface, :soil, :rock], &{&1, ref.("stone")})
    land = %{id: "land", realm: :surface, water: ref.("water"), features: [tree]}

    deep = %{
      id: "deep",
      realm: :underworld,
      rock: ref.("stone"),
      structures: [remains],
      rooms: rooms
    }

    biomes = [Biome.new!(Map.merge(ground, land)), Biome.new!(deep)]
    current = WorldGenerator.describe(Config.new!(%{biomes: biomes}), nil, blocks)

    # How worlds with density-4 were saved at first.
    old_feature = fn f, more ->
      size = List.to_tuple([f.radius, f.height, f.salt, f.support_depth, f.hangs | more])
      {f.kind, f.block, f.accent, f.spacing, f.density, size}
    end

    full = &old_feature.(&1, [&1.root, &1.branch])

    old = fn feature ->
      [land, deep] = current.settings.biomes
      [%{hall: h} = s] = deep.structures
      %{sealed: hidden} = r = deep.rooms
      hall = {h.open, h.partly, h.margin, h.headroom}
      {small, large} = s.scale

      body =
        {s.spacing, s.density, {s.search, s.follow_ground, hall}, s.salt, s.offset,
         {small, large, s.max_slope, s.wear}, s.choices}

      hidden =
        {hidden.distance, hidden.trail, hidden.reach, hidden.salt,
         Enum.map(hidden.features, full)}

      rooms = {{r.density, r.passages, r.ramps, r.entrances}, r.radius, r.height, hidden}

      put_in(current.settings.biomes, [
        %{land | features: Enum.map(land.features, feature)},
        %{deep | structures: [body], rooms: rooms}
      ])
    end

    {:ok, %{resource: resource}} = WorldGenerator.open(current, 2026)
    {:ok, rooms} = Native.cave_rooms(resource, {-1500, -1500}, {1500, 1500})
    {:ok, anchors} = Native.structure_anchors(resource, {-1500, -1500}, {1500, 1500})
    places = [{640, 8, 640}, Enum.find(rooms, & &1.sealed).place, hd(anchors)]

    keys =
      for {x, y, z} <- places, dx <- -2..2, dy <- -1..1, dz <- -2..2 do
        {Integer.floor_div(x, 16) + dx, Integer.floor_div(y, 16) + dy,
         Integer.floor_div(z, 16) + dz}
      end

    chunks = fn description ->
      assert {:ok, context} = WorldGenerator.open(description, 2026)
      WorldGenerator.chunks(context, keys)
    end

    generated = chunks.(current)

    bytes =
      generated
      |> Enum.map_join(&elem(&1, 1))
      |> then(&for <<id::little-16 <- &1>>, uniq: true, do: id)

    assert Enum.sort(bytes) == Enum.to_list(0..8)
    assert chunks.(old.(full)) == generated

    # Named maps from before burial must still regenerate the same chunks.
    earlier =
      update_in(current.settings.biomes, fn biomes ->
        for b <- biomes do
          %{
            b
            | structures:
                Enum.map(b.structures, &Map.drop(&1, [:burial, :water_depth, :overgrowth]))
          }
        end
      end)

    assert chunks.(earlier) == generated

    # Still earlier, trees had neither roots nor branches.
    bare = &%{&1 | root: 0, branch: 0}

    without =
      update_in(current.settings.biomes, fn [land, deep] ->
        [Map.update!(land, :features, fn f -> Enum.map(f, bare) end), deep]
      end)

    assert chunks.(old.(&old_feature.(&1, []))) == chunks.(without)
  end

  defp grove_biomes do
    names = ~w(stone water wood leaf root branch lantern)
    lists = for {list, most} <- [fringe: 7, floor: 11, beds: 11], i <- 1..most, do: "#{list}#{i}"
    # Some handles need two bytes, so that lists of them travel in both forms.
    blocks =
      (names ++ lists) |> Enum.with_index(240) |> Map.new(fn {n, i} -> {"game:" <> n, i} end)

    ref = &Ref.new!("game", &1)
    refs = fn list, most -> for i <- 1..most, do: ref.("#{list}#{i}") end

    trees =
      for {kind, salt} <- Enum.with_index(Feature.grove_kinds(), 1) do
        size = %{radius: 5, height: 13, support_depth: 6, salt: salt}
        wood = %{block: ref.("wood"), accent: ref.("leaf"), root: ref.("root")}
        Feature.new!(size |> Map.merge(wood) |> Map.merge(%{kind: kind, branch: ref.("branch")}))
      end

    grove =
      Grove.new!(%{
        stands: %Field{scale: 128, salt: 71},
        magic: %Field{octaves: 2, salt: 4_294_967_295},
        fringe: refs.("fringe", 7),
        floor: refs.("floor", 11),
        beds: refs.("beds", 11),
        lantern: ref.("lantern")
      })

    [plain] = config().biomes
    wooded = %{plain | id: "woodland", features: trees, grove: grove}
    {plain, wooded, blocks}
  end

  test "only a biome with a grove describes one, and worlds saved without any still open" do
    {plain, wooded, blocks} = grove_biomes()
    described = &WorldGenerator.describe(Config.new!(%{biomes: &1}), nil, blocks)

    current = described.([plain, wooded])
    assert [old, new] = current.settings.biomes
    refute Map.has_key?(old, :grove)
    refute Map.has_key?(new, :grove_profile)
    assert described.([plain]).settings.biomes == [old]
    assert old.id == plain.id
    legacy = update_in(current.settings.biomes, &Enum.map(&1, fn b -> Map.delete(b, :id) end))
    assert {:ok, %{biome_names: ["surface", "surface"]}} = WorldGenerator.open(legacy, 2026)

    # A saved world holds exactly these settings.
    assert Enum.sort(Map.keys(old)) ==
             ~w(air bands climate cover elevation_offset features id mesas realm rock rooms soil)a ++
               ~w(structures surface water weather)a

    ids = fn list, most -> for i <- 1..most, do: blocks["game:#{list}#{i}"] end

    assert new.grove ==
             {{128.0, 3, 71}, {256.0, 2, 4_294_967_295}, ids.("fringe", 7), ids.("floor", 11),
              ids.("beds", 11), blocks["game:lantern"]}

    assert Enum.map(new.features, & &1.kind) == Enum.to_list(7..13)
    # Biomes with and without a grove open together, also when the native code is called directly.
    assert {:ok, _} = WorldGenerator.open(current, 2026)
    assert {:ok, _} = Native.compile_generator(2026, current.settings)

    keys = for x <- -3..3, y <- -2..4, z <- -3..3, do: {x, y, z}

    chunks = fn settings ->
      assert {:ok, resource} = Native.compile_generator(2026, settings)
      assert {:ok, chunks} = Native.generate_world_chunks(resource, Enum.take(keys, 32))
      chunks
    end

    without = described.([plain]).settings
    empty = %{without | biomes: [Map.put(old, :grove, nil)]}
    assert chunks.(empty) == chunks.(without)

    for {place, reason} <- [{2, "seven fringe"}, {3, "eleven floor"}, {4, "eleven beds"}] do
      short = Map.update!(new, :grove, &put_elem(&1, place, tl(elem(&1, place))))

      assert {:error, message} =
               Native.compile_generator(1, %{current.settings | biomes: [old, short]})

      assert message =~ reason
    end

    for damaged <- [{1, 2}, %{}, :none] do
      settings = %{current.settings | biomes: [old, %{new | grove: damaged}]}

      assert_raise ErlangError, ~r/Could not decode field :biomes/, fn ->
        Native.compile_generator(1, settings)
      end
    end
  end

  @tag :tmp_dir
  test "saved grove profiles keep their block order and Woodland keeps its old wire shape",
       %{tmp_dir: dir} do
    {_, wooded, blocks} = grove_biomes()
    palette = for i <- 1..6, do: Ref.new!("game", "local#{i}")
    ids = [400, 25, 380, 5, 655, 320]

    blocks =
      for {ref, id} <- Enum.zip(palette, ids), into: blocks, do: {Ref.canonical_id(ref), id}

    profiles =
      ~w(woodland grasslands needlewoods wetlands riverlands sinklands boughlands tundra icefields rainforests thornlands red_desert salt_basins firelands high_ranges cloud_forests chalice_fields glass_reefs winter_gardens coasts)a

    for {profile, number} <- Enum.with_index(profiles) do
      local = if profile == :woodland, do: [], else: palette
      biome = %{wooded | grove: %{wooded.grove | profile: profile, local: local}}
      config = Config.new!(%{biomes: [biome]})
      registry = %{worldgen: config, blocks: blocks, palette: nil, versions: %{"game" => "1.0.0"}}
      metadata = WorldSave.new(registry, 2026)
      [wire] = metadata.generator.settings.biomes

      if number == 0 do
        refute Map.has_key?(wire, :grove_profile)
        assert tuple_size(wire.grove) == 6
      else
        assert wire.grove_profile == {number, ids}
      end

      name = Atom.to_string(profile)
      assert :ok = WorldSave.write(Path.join(dir, name), metadata)

      assert {:ok, _, world} = WorldSave.select(dir, name, fn ^blocks -> {:ok, registry} end)
      assert world.metadata == metadata
      assert {:ok, _} = WorldGenerator.open(world.metadata.generator, world.metadata.seed)
    end
  end

  test "native settings reject orphan profiles, unknown codes and broken local palettes" do
    {plain, wooded, blocks} = grove_biomes()
    settings = WorldGenerator.wire(Config.new!(%{biomes: [plain, wooded]}), blocks)
    [bare, grove] = settings.biomes
    ids = [1, 2, 3, 4, 5, 6]

    for {biome, profile} <- [
          {bare, {1, ids}},
          {grove, {0, ids}},
          {grove, {20, ids}},
          {grove, {1, tl(ids)}},
          {grove, {2, [7 | ids]}},
          {grove, {3, [0 | tl(ids)]}}
        ] do
      invalid = Map.put(biome, :grove_profile, profile)
      assert {:error, _} = Native.compile_generator(2026, %{settings | biomes: [invalid]})
    end
  end

  test "river generation keeps palette order independent of block IDs" do
    handles = %{
      "game:water" => 17,
      "game:water#flow_1" => 13,
      "game:water#flow_2" => 4,
      "game:water#falling" => 9
    }

    assert BlockRegistry.flow_palette("game:water", handles) == [[17, 13, 4, 9]]
    assert BlockRegistry.flow_palette("game:stone", handles) == []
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
