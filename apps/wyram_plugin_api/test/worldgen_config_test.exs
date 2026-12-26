defmodule Wyram.WorldGenConfigTest do
  use ExUnit.Case, async: true
  alias Wyram.Block.Ref
  alias Wyram.Game.Config

  alias Wyram.WorldGen.{
    Air,
    Biome,
    Carver,
    Caverns,
    Clouds,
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
    Terrain,
    Weather
  }

  alias Wyram.WorldGen.Config, as: WorldGenConfig

  test "legacy games explicitly opt out of the world generator" do
    ref = Ref.new!("game", "stone")

    assert {:ok, config} =
             Config.new(%{palette: %{surface: ref, soil: ref, rock: ref}, worldgen: nil})

    assert Map.fetch!(config, :worldgen) == nil
  end

  test "surface spawning is an explicit game policy and compiled structs are complete" do
    ref = Ref.new!("game", "stone")
    attrs = %{palette: %{surface: ref, soil: ref, rock: ref}, spawn: :surface}
    assert {:ok, config} = Config.new(attrs)
    assert config.spawn == :surface
    assert {:error, :invalid_spawn_policy} = Config.new(%{attrs | spawn: :guess})
    assert {:error, :invalid_game_config} = Config.validate(Map.delete(config, :worldgen))
  end

  test "bounded generation data rejects forged structs and unknown nested settings" do
    config = generator()
    assert config.min_y == -1024
    assert config.sea_level == 0
    assert WorldGenConfig.bounds(config) == {-1024, 1023}
    assert :ok == WorldGenConfig.validate(config)

    for invalid <- [
          %{config | height: 2049},
          %{config | sea_level: 1023},
          Map.delete(config, :blend),
          Map.put(config, :custom_callback, &Function.identity/1)
        ] do
      assert {:error, :invalid_worldgen} = WorldGenConfig.validate(invalid)
    end

    assert_raise ArgumentError, fn -> Field.new!(%{scale: 0}) end

    assert_raise ArgumentError, fn ->
      WorldGenConfig.new!(%{biomes: config.biomes, callback: :runtime})
    end

    [biome] = config.biomes

    assert {:error, :invalid_worldgen} =
             WorldGenConfig.validate(%{config | biomes: [biome, biome]})

    assert {:error, :invalid_worldgen} =
             Biome.validate(%{biome | climate: %{humidity: 0.5}})

    assert length(WorldGenConfig.references(config)) == 4
  end

  test "a world chooses the heights of its clouds" do
    config = generator()
    assert Clouds.heights(config.clouds) == [600, 750, 950]
    low = Clouds.new!(%{rain: 200, scattered: 264, veils: 4096})
    assert :ok = WorldGenConfig.validate(%{config | clouds: low})

    for {attrs, message} <- [
          {%{rain: 0}, "from 1 to 4096"},
          {%{rain: 600.5}, "from 1 to 4096"},
          {%{veils: 5000}, "from 1 to 4096"},
          {%{rain: 700}, "at least 64 blocks above rain"},
          {%{scattered: 900}, "veils as far above scattered"}
        ] do
      error = assert_raise ArgumentError, fn -> Clouds.new!(attrs) end
      assert error.message =~ message
      forged = %{config | clouds: struct!(Clouds, attrs)}
      assert {:error, :invalid_worldgen} = WorldGenConfig.validate(forged)
      assert WorldGenConfig.problem(forged) =~ "clouds: "
    end

    assert {:error, :invalid_worldgen} = WorldGenConfig.validate(%{config | clouds: nil})
  end

  test "worlds have any height from 64 to 2,048 blocks, wherever their carvers end" do
    config = generator()
    [carver] = config.carvers

    for {min_y, height} <- [{-32, 64}, {-192, 512}, {-1024, 2048}, {-4096, 2048}, {2048, 2048}] do
      sea = if min_y < 0 and min_y + height > 8, do: 0, else: min_y + 32
      config = %{config | min_y: min_y, height: height, sea_level: sea, islands: nil}
      assert :ok = WorldGenConfig.validate(config)
      assert WorldGenConfig.bounds(config) == {min_y, min_y + height - 1}
      beyond = %{carver | min_y: -4096, max_y: 4095}
      assert :ok = WorldGenConfig.validate(%{config | carvers: [beyond]})
    end

    for invalid <- [
          %{min_y: -1024, height: 48},
          %{min_y: -1024, height: 2049},
          %{min_y: -1024, height: 2064},
          %{min_y: -4112, height: 512, sea_level: -4000},
          %{min_y: 2064, height: 2048, sea_level: 3000}
        ] do
      config = Map.merge(%{config | islands: nil}, invalid)
      assert {:error, :invalid_worldgen} = WorldGenConfig.validate(config)
    end

    for limits <- [%{min_y: -4097}, %{max_y: 4096}, %{min_y: 10, max_y: 9}] do
      config = %{config | carvers: [Map.merge(carver, limits)]}
      assert {:error, :invalid_worldgen} = WorldGenConfig.validate(config)
    end
  end

  test "only surface biomes can raise mesas and lay down bands in order of world height" do
    [land] = generator().biomes
    rock = Ref.new!("game", "ochre")
    band = %{from: -12, block: rock}
    mesas = %{height: 96, field: %Field{scale: 128, salt: 201}}
    attrs = Map.merge(Map.from_struct(land), %{mesas: mesas, bands: [band]})
    assert rock in Biome.references(Biome.new!(attrs))

    for invalid <- [
          %{realm: :ocean},
          %{mesas: %{mesas | height: 0}},
          %{mesas: %{mesas | field: nil}},
          %{bands: [band, band]},
          %{bands: [band, %{band | from: -13}]},
          %{bands: [%{band | block: 0}]},
          %{bands: [%{band | from: 4096}]}
        ] do
      assert_raise ArgumentError, ~r/mesas|bands/, fn -> Biome.new!(Map.merge(attrs, invalid)) end
    end
  end

  test "each biome may choose its own weather within bounds" do
    [biome] = generator().biomes
    assert biome.weather == %Weather{}
    assert :ok = Biome.validate(%{biome | weather: Weather.new!(%{rain: 1, fog: 0})})

    for bad <- [%{rain: 1.1}, %{clouds: -0.1}, %{storms: nil}, %{fog: "thick"}],
        do: assert_raise(ArgumentError, fn -> Weather.new!(bad) end)

    assert {:error, :invalid_worldgen} = Biome.validate(%{biome | weather: nil})
    assert {:error, :invalid_worldgen} = Biome.validate(%{biome | weather: %{rain: 0.5}})
  end

  test "each realm asks for the blocks and settings it uses" do
    ref = Ref.new!("game", "stone")
    ground = %{surface: ref, soil: ref, rock: ref}
    plant = %{block: ref, accent: ref}
    biome = &Biome.new!(Map.merge(%{id: "b"}, &1))

    for fields <- [
          Map.put(ground, :realm, :surface),
          Map.merge(ground, %{realm: :ocean, water: ref, elevation_offset: -30}),
          %{realm: :underworld, rock: ref, climate: %{temperature: 0.9}},
          Map.merge(ground, %{realm: :skies, features: [Feature.new!(plant)]})
        ] do
      assert biome.(fields).realm == fields.realm
    end

    supported = Feature.new!(Map.put(plant, :support_depth, 4))

    for {fields, message} <- [
          {ground, ~r/belongs to no realm/},
          {Map.put(ground, :realm, :sky), ~r/unknown realm :sky/},
          {Map.put(ground, :realm, :ocean), ~r/needs a block for water:/},
          {%{realm: :surface, rock: ref}, ~r/needs a block for surface:/},
          {Map.put(ground, :realm, :underworld), ~r/has no use for surface:/},
          {Map.merge(ground, %{realm: :skies, water: ref}), ~r/has no use for water:/},
          {Map.merge(ground, %{realm: :skies, elevation_offset: 5}), ~r/elevation_offset:/},
          {%{realm: :underworld, rock: ref, climate: %{erosion: 0.9}}, ~r/only temperature/},
          {%{realm: :underworld, rock: ref, features: [supported]}, ~r/support_depth/}
        ] do
      assert_raise ArgumentError, message, fn -> biome.(fields) end
    end
  end

  test "realms have heights of their own and a world needs only the surface" do
    config = generator()
    assert config.realms == %Realms{}
    assert %{highest_land: 500, deepest_sea: -300} = config.realms
    assert %{underworld: {-1000, -100}, skies: {500, 1000}} = config.realms
    assert WorldGenConfig.island_layers(config) == nil

    [wilds] = config.biomes
    meadow = %{wilds | id: "meadow", realm: :skies, water: nil}
    config = %{config | biomes: [wilds, meadow]}
    assert :ok = WorldGenConfig.validate(config)
    assert WorldGenConfig.biomes(config, :skies) == [meadow]
    # Without layers of their own, islands lie anywhere in the skies.
    assert WorldGenConfig.island_layers(config) == [{500, 1000}]

    lower = Realms.new!(%{skies: {200, 400}})
    assert WorldGenConfig.island_layers(%{config | realms: lower, sea_level: 10}) == [{210, 410}]

    for bad <- [
          %{skies: {400, 200}},
          %{underworld: {-1000, 5}},
          %{highest_land: 0},
          %{deepest_sea: 10},
          %{heavens: {1, 2}}
        ],
        do: assert_raise(ArgumentError, fn -> Realms.new!(bad) end)

    assert_raise ArgumentError, ~r/needs a biome of the realm :surface/, fn ->
      WorldGenConfig.new!(%{biomes: [meadow]})
    end

    assert_raise ArgumentError, ~r/skies of this world end at 495/, fn ->
      WorldGenConfig.new!(%{min_y: -16, height: 512, biomes: [wilds, meadow]})
    end
  end

  test "islands lie in layers that leave the heights between them free" do
    config = generator()
    [wilds] = config.biomes
    meadow = %{wilds | id: "meadow", realm: :skies, water: nil}
    layers = [{500, 585}, {615, 735}, {765, 935}, {965, 1000}]
    islands = Islands.new!(%{layers: layers})
    config = %{config | biomes: [wilds, meadow], islands: islands}
    assert :ok = WorldGenConfig.validate(config)
    assert WorldGenConfig.island_layers(config) == layers
    # Layers are heights above the sea, like the realms.
    assert hd(WorldGenConfig.island_layers(%{config | sea_level: -20})) == {480, 565}

    for bad <- [
          [],
          [{500, 507}],
          [{600, 700}, {500, 590}],
          [{500, 600}, {600, 700}],
          [[500, 600]],
          List.duplicate({500, 600}, 9),
          {500, 600}
        ],
        do: assert_raise(ArgumentError, fn -> Islands.new!(%{layers: bad}) end)

    assert_raise ArgumentError, ~r/a layer lies from 400 to 585, but the skies/, fn ->
      WorldGenConfig.new!(%{
        biomes: [wilds, meadow],
        islands: Islands.new!(%{layers: [{400, 585}]})
      })
    end

    assert_raise ArgumentError, fn -> Islands.new!(%{field: Field.new!(%{scale: 32})}) end
  end

  test "kelp grows close together in its ocean's own liquid" do
    sand = Ref.new!("game", "sand")
    water = Ref.new!("game", "water")
    wet = %Wyram.Block.Submerged{block: Ref.new!("game", "kelp"), liquid: water}
    attrs = %{kind: :kelp, block: wet, accent: wet, spacing: 4, radius: 1}
    assert Feature.new!(%{attrs | radius: 3, spacing: 7}).radius == 3
    plant = Feature.new!(attrs)
    ground = %{id: "sea", surface: sand, soil: sand, rock: sand, water: water, features: [plant]}
    assert Biome.new!(Map.put(ground, :realm, :ocean)).realm == :ocean
    assert_raise ArgumentError, ~r/kelp/, fn -> Biome.new!(Map.put(ground, :realm, :surface)) end

    assert_raise ArgumentError, ~r/kelp/, fn ->
      Biome.new!(Map.merge(ground, %{realm: :ocean, water: Ref.new!("game", "brine")}))
    end

    for bad <- [
          %{spacing: 3},
          %{radius: 2},
          %{radius: 4, spacing: 10},
          %{support_depth: 1},
          %{accent: sand},
          %{kind: :tree}
        ],
        do: assert_raise(ArgumentError, fn -> Feature.new!(Map.merge(attrs, bad)) end)
  end

  test "a waterfall belongs to the skies and reaches far enough for distant terrain" do
    ref = Ref.new!("game", "stone")
    ground = %{id: "b", surface: ref, soil: ref, rock: ref}
    fall = %{kind: :waterfall, block: ref, accent: ref, radius: 12, height: 64}
    assert %{kind: :waterfall} = feature = Feature.new!(fall)
    assert Biome.new!(Map.merge(ground, %{realm: :skies, features: [feature]})).realm == :skies
    assert_raise ArgumentError, fn -> Feature.new!(%{fall | radius: 7}) end
    assert_raise ArgumentError, fn -> Feature.new!(Map.put(fall, :support_depth, 1)) end

    assert_raise ArgumentError, ~r/only biomes of the realm :skies/, fn ->
      Biome.new!(Map.merge(ground, %{realm: :surface, features: [feature]}))
    end
  end

  test "biomes of the underworld have rooms and cover, and things that hang" do
    ref = Ref.new!("game", "stone")
    glow = Ref.new!("game", "glow")
    cover = Cover.new!(%{on: :ceiling, block: glow, depth: 3})
    crystals = Feature.new!(%{kind: :cluster, block: ref, accent: ref, hangs: true})
    caves = %{rooms: Rooms.new!(%{height: {20, 60}}), cover: [cover], features: [crystals]}
    deep = Biome.new!(Map.merge(%{id: "deep", realm: :underworld, rock: ref}, caves))
    assert glow in Biome.references(deep)

    ground = %{id: "b", realm: :surface, surface: ref, soil: ref, rock: ref}

    for {field, message} <- [rooms: ~r/rooms:/, cover: ~r/cover:/, features: ~r/hangs:/] do
      fields = Map.put(ground, field, caves[field])
      assert_raise ArgumentError, message, fn -> Biome.new!(fields) end
    end

    for bad <- [%{density: 2}, %{radius: {30, 20}}, %{radius: 20}, %{height: {6, 89}}],
        do: assert_raise(ArgumentError, fn -> Rooms.new!(bad) end)

    for bad <- [%{on: :wall}, %{block: nil}, %{depth: 5}, %{threshold: -1}],
        do: assert_raise(ArgumentError, fn -> Cover.new!(Map.merge(%{block: ref}, bad)) end)

    assert_raise ArgumentError, ~r/up to 4 valid/, fn ->
      Biome.new!(%{id: "b", realm: :underworld, rock: ref, cover: List.duplicate(cover, 5)})
    end

    biomes = generator().biomes ++ [deep]
    assert :ok = WorldGenConfig.validate(WorldGenConfig.new!(%{biomes: biomes}))
    low = Caverns.new!(%{level: 80})

    for {caverns, message} <- [
          {nil, ~r/rooms: of the biome deep need caverns:/},
          {low, ~r/rooms: of the biome deep are too large .* a height of 40/},
          {%{low | spacing: 100},
           ~r/caverns: spacing: is 100, but takes a whole number from 160 to 256/}
        ] do
      assert_raise ArgumentError, message, fn ->
        WorldGenConfig.new!(%{biomes: biomes, caverns: caverns})
      end
    end
  end

  test "rooms can be sealed, with a trail that leads there and things that grow only inside" do
    ref = Ref.new!("game", "stone")
    vein = Ref.new!("game", "vein")
    shard = Ref.new!("game", "shard")
    grown = Feature.new!(%{kind: :cluster, block: shard, accent: shard})
    sealed = Sealed.new!(%{distance: 300, trail: vein, reach: 40, features: [grown]})
    deep = %{id: "deep", realm: :underworld, rock: ref}
    biome = Biome.new!(Map.put(deep, :rooms, Rooms.new!(%{sealed: sealed})))
    assert Enum.sort(Enum.uniq(Biome.references(biome))) == Enum.sort([ref, vein, shard])
    # Neither is needed.
    assert Rooms.new!(%{}).sealed == nil

    for {bad, message} <- [
          {%{distance: 127}, ~r/distance: takes whole numbers from 128 to 1024/},
          {%{trail: "vein"}, ~r/trail: is not a block/},
          {%{reach: 97}, ~r/reach: takes whole numbers from 24 to 96/},
          {%{salt: -1}, ~r/salt:/},
          {%{features: [%{grown | kind: :waterfall, radius: 8}]}, ~r/features: .*waterfalls/},
          {%{features: [grown, grown]}, ~r/features: .* a salt of its own/},
          {%{features: [%{grown | support_depth: 4}]}, ~r/without support_depth/}
        ] do
      assert_raise ArgumentError, message, fn -> Sealed.new!(bad) end

      assert_raise ArgumentError, ~r/rooms: .*sealed: /, fn ->
        rooms = %{Rooms.new!(%{}) | sealed: struct!(sealed, bad)}
        Biome.new!(Map.put(deep, :rooms, rooms))
      end
    end

    # They count for the most features of a realm.
    features = for salt <- 1..8, do: %{grown | salt: salt}
    more = Sealed.new!(%{features: Enum.take(features, 4)})
    fields = %{rooms: Rooms.new!(%{sealed: more}), features: features}
    biomes = for i <- 1..6, do: Biome.new!(Map.merge(%{deep | id: "deep#{i}"}, fields))

    assert_raise ArgumentError, ~r/64 features in the realm :underworld/, fn ->
      WorldGenConfig.new!(%{biomes: generator().biomes ++ biomes})
    end
  end

  test "a setting that is not allowed is named with its value and what it takes" do
    ref = Ref.new!("game", "stone")
    generator = generator()
    boulder = %Feature{block: ref, accent: ref, salt: 5}
    kelp = %{boulder | kind: :kelp, spacing: 6, radius: 3}
    part = %Part{block: ref}
    ruin = %Structure{parts: [part], salt: 9}

    config = &WorldGenConfig.new!(Map.put(%{biomes: generator.biomes}, &1, &2))
    biome = &Biome.new!(Map.put(Map.from_struct(hd(generator.biomes)), &1, &2))

    for {build, message} <- [
          {fn -> config.(:relief, 193) end,
           "relief: is 193, but takes a whole number from 0 to 192"},
          {fn -> config.(:blend, 0) end, "blend: is 0, but takes a number from 0.01 to 1"},
          {fn -> config.(:borders, 5) end,
           "borders: is 5, but takes a %Wyram.WorldGen.Field{} or nil"},
          {fn -> config.(:borders, %Field{octaves: 6}) end,
           "borders: octaves: is 6, but takes a whole number from 1 to 5"},
          {fn -> config.(:terrain, %Terrain{shelf_height: 1}) end,
           "terrain: shelf_height: is 1, but takes a whole number from 2 to 16"},
          {fn -> config.(:fields, %{generator.fields | detail: %Field{scale: 8}}) end,
           "fields: detail: scale: is 8, but takes a number from 16 to 8192"},
          {fn -> config.(:fields, Map.delete(generator.fields, :erosion)) end,
           "fields: lacks erosion:"},
          {fn -> config.(:fields, Map.put(generator.fields, :wind, %Field{})) end,
           "fields: has no use for wind:"},
          {fn -> config.(:carvers, [%Carver{}, %Carver{min_y: 9, max_y: 3}]) end,
           "carvers: number 2 (kind: :caves): max_y: is 3, but takes a whole number from min_y: to 4095"},
          {fn -> config.(:carvers, List.duplicate(%Carver{}, 5)) end,
           "carvers: are 5, but at most 4 are allowed"},
          {fn -> config.(:islands, %Islands{field: %Field{scale: 32}}) end,
           "islands: field: scale: is 32, but takes a number from 64 to 8192"},
          {fn -> config.(:islands, %Islands{layers: [{9, 12}]}) end,
           "islands: layers: is [{9, 12}], but takes nil or up to 8 {lowest, highest}"},
          {fn -> biome.(:features, [%{boulder | salt: 1}, %{boulder | radius: 17}]) end,
           "features: number 2 (kind: :boulder, salt: 5): radius: is 17, but takes a whole number from 1 to 16"},
          {fn -> biome.(:features, [boulder, %{boulder | height: 9}]) end,
           "features: two have the salt 5, but each needs a salt of its own"},
          {fn -> biome.(:features, for(s <- 1..9, do: %{boulder | salt: s})) end,
           "features: are 9, but at most 8 are allowed"},
          {fn -> biome.(:features, boulder) end, "features: takes a list"},
          {fn -> biome.(:features, [%{boulder | root: ref, branch: ref}]) end,
           "root: is game:stone, but takes nil for every kind but :tree"},
          {fn -> Feature.new!(Map.from_struct(kelp)) end,
           "spacing: is 6, but takes more than twice the radius: for :kelp"},
          {fn -> Feature.new!(Map.from_struct(%{kelp | spacing: 7})) end,
           "block: is game:stone, but takes a %Wyram.Block.Submerged{} for :kelp"},
          {fn -> Feature.new!(%{kind: :fern, block: ref, accent: ref}) end,
           "kind: is :fern, but takes one of :tree, :boulder"},
          {fn -> biome.(:structures, [%{ruin | max_slope: 2}]) end,
           "structures: number 1 (salt: 9): max_slope: is 2, but takes a number from 0 to 1"},
          {fn -> biome.(:structures, [%{ruin | parts: [part, %{part | radius: 65}]}]) end,
           "parts: number 2: radius: is 65, but takes a number from 0 to 64"},
          {fn -> biome.(:structures, [%{ruin | alternatives: [[part], []]}]) end,
           "alternatives: number 2: has no parts"},
          {fn -> biome.(:structures, [%{ruin | parts: [%{part | to: {250, 0, 250}}]}]) end,
           "parts: reach 355 blocks from the middle at the largest scale:, but at most 256 are allowed"},
          {fn -> biome.(:structures, [%{ruin | distance: 200, spacing: 300}]) end,
           "spacing: is 300, but takes nil beside a distance:"},
          {fn -> biome.(:structures, [%{ruin | preference: 0.5}]) end,
           "preference: is 0.5, but takes 1 without a distance:"},
          {fn -> Structure.new!(%{parts: [part], scale: {1, 3}}) end,
           "scale: is {1, 3}, but takes {least, most} from 0.25 to 2"},
          {fn -> Sealed.new!(%{features: [%{boulder | density: 2}]}) end,
           "features: number 1 (kind: :boulder, salt: 5): density: is 2, but takes a number from 0 to 1"}
        ] do
      error = assert_raise(ArgumentError, build)
      assert error.message =~ message
    end
  end

  test "the air of a biome is bounded data" do
    [biome] = generator().biomes
    assert biome.air == %Air{haze: 1.0, color: {255, 255, 255}}
    assert :ok = Biome.validate(%{biome | air: Air.new!(%{haze: 4, color: {255, 90, 40}})})

    for bad <- [%{haze: -1}, %{haze: 21}, %{color: {256, 0, 0}}, %{color: 0xFF0000}, %{fog: 1}],
        do: assert_raise(ArgumentError, fn -> Air.new!(bad) end)

    assert {:error, :invalid_worldgen} = Biome.validate(%{biome | air: nil})
  end

  test "a tree on land or on islands can name its own root and branch as a pair" do
    [wood, leaves, root, branch] = Enum.map(~w(wood leaves root branch), &Ref.new!("game", &1))
    attrs = %{kind: :tree, block: wood, accent: leaves, radius: 5, height: 13, support_depth: 6}
    tree = Feature.new!(Map.merge(attrs, %{root: root, branch: branch}))
    [biome] = generator().biomes
    land = %{biome | features: [tree]}
    assert :ok = Biome.validate(land)
    assert root in Biome.references(land)
    assert branch in Biome.references(land)
    assert :ok = Feature.validate(Feature.new!(attrs))

    for bad <- [
          %{root: nil},
          %{branch: nil},
          %{root: 9},
          %{kind: :boulder},
          %{support_depth: 1},
          %{radius: 3},
          %{height: 9}
        ] do
      assert {:error, :invalid_worldgen} = Feature.validate(Map.merge(tree, bad))
    end

    ground = %{id: "grove", surface: wood, soil: wood, rock: wood, features: [tree]}
    assert %Biome{features: [^tree]} = Biome.new!(Map.put(ground, :realm, :skies))

    sea = Map.merge(ground, %{realm: :ocean, water: leaves})
    deep = Map.drop(Map.put(ground, :realm, :underworld), [:surface, :soil])

    for biome <- [sea, deep] do
      assert_raise ArgumentError, ~r/only trees of the realms :surface and :skies/, fn ->
        Biome.new!(biome)
      end
    end
  end

  # Worlds save the place of a kind in this list, so none can move.
  test "every kind of feature keeps its number" do
    first = [:tree, :boulder, :crystal, :cactus, :cluster, :waterfall, :kelp]
    trees = ~w(spreading_tree slender_tree stool_tree tiered_tree weeping_tree)a
    trees = trees ++ [:paired_tree, :vase_tree]
    assert Feature.kinds() == first ++ trees
    assert Feature.grove_kinds() == trees
    assert Enum.find_index(Feature.kinds(), &(&1 == :spreading_tree)) == 7
    assert Enum.find_index(Feature.kinds(), &(&1 == :vase_tree)) == 13
  end

  test "a grove names each of its blocks, in lists of a fixed length" do
    grove = grove()
    assert :ok = Grove.validate(grove)
    assert %{grove: ^grove} = biome = Biome.new!(woodland())
    names = for %Ref{local_id: name} <- Biome.references(biome), do: name

    expected =
      for {list, most} <- [fringe: 7, floor: 11, beds: 11], i <- 1..most, do: "#{list}#{i}"

    assert Enum.sort(["lantern" | expected]) -- names == []

    assert {"grove: floor: number 3 (reed):", Ref.new!("game", "floor3")} in Biome.named_places(
             biome
           )

    assert {"grove: fringe: number 3 (stool_tree):", Ref.new!("game", "fringe3")} in Biome.named_places(
             biome
           )

    assert {"grove: lantern:", grove.lantern} in Biome.named_places(biome)
    assert Biome.new!(Map.drop(ground(), [:grove])).grove == nil

    ref = Ref.new!("game", "stone")
    wet = %Wyram.Block.Submerged{block: ref, liquid: ref}

    for {bad, message} <- [
          {%{fringe: tl(grove.fringe)}, "fringe: has 6 blocks, but takes 7"},
          {%{floor: [ref | grove.floor]}, "floor: has 12 blocks, but takes 11"},
          {%{beds: []}, "beds: has 0 blocks, but takes 11"},
          {%{beds: ref}, "beds: is game:stone, but takes a list of 11 blocks"},
          {%{floor: List.replace_at(grove.floor, 2, nil)},
           "floor: number 3 (reed): is nil, but takes a block"},
          {%{beds: List.replace_at(grove.beds, 8, wet)},
           "beds: number 9 (wet mud): is game:stone in game:stone, but takes a block"},
          {%{fringe: List.replace_at(grove.fringe, 0, "oak")},
           "fringe: number 1 (spreading_tree): is \"oak\", but takes a block"},
          {%{lantern: nil}, "lantern: is nil, but takes a block"},
          {%{stands: nil}, "stands: is nil, but takes a %Wyram.WorldGen.Field{}"},
          {%{magic: %Field{octaves: 6}},
           "magic: octaves: is 6, but takes a whole number from 1 to 5"}
        ] do
      error = assert_raise ArgumentError, fn -> Grove.new!(Map.merge(fields(grove), bad)) end
      assert error.message =~ message

      forged = Map.merge(grove, bad)
      error = assert_raise ArgumentError, fn -> Biome.new!(%{woodland() | grove: forged}) end
      assert error.message =~ "grove: " <> message
    end

    assert_raise ArgumentError, ~r/grove: is 5, but takes a %Wyram.WorldGen.Grove{}/, fn ->
      Biome.new!(%{woodland() | grove: 5})
    end
  end

  test "grove profiles name exactly six local blocks outside Woodland" do
    assert %{profile: :woodland, local: []} = grove = grove()
    wooded = Biome.new!(woodland())
    local = for i <- 1..6, do: Ref.new!("game", "local#{i}")

    profiles =
      ~w(grasslands needlewoods wetlands riverlands sinklands boughlands tundra icefields rainforests thornlands red_desert salt_basins firelands high_ranges cloud_forests chalice_fields glass_reefs winter_gardens coasts)a

    assert Grove.profiles() == [:woodland | profiles]

    # The seven species share a placement grid in each family.
    atlas =
      for profile <- profiles do
        %{wooded | id: Atom.to_string(profile), grove: %{grove | profile: profile, local: local}}
      end

    assert length(WorldGenConfig.new!(%{biomes: [wooded | atlas]}).biomes) == 20

    for profile <- profiles do
      regional = %{grove | profile: profile, local: local}
      land = %{wooded | grove: regional}
      assert local -- WorldGenConfig.references(WorldGenConfig.new!(%{biomes: [land]})) == []
      assert {"grove: local: number 6:", List.last(local)} in Biome.named_places(land)
    end

    wet = %Wyram.Block.Submerged{block: hd(local), liquid: hd(local)}

    for {profile, blocks, message} <- [
          {:unknown, local, "profile: is :unknown"},
          {:woodland, local, "local: has 6 blocks, but takes 0"},
          {:grasslands, [], "local: has 0 blocks, but takes 6"},
          {:wetlands, tl(local), "local: has 5 blocks, but takes 6"},
          {:boughlands, [hd(local) | local], "local: has 7 blocks, but takes 6"},
          {:riverlands, [wet | tl(local)], "local: number 1: is game:local1 in game:local1"},
          {:sinklands, [nil | tl(local)], "local: number 1: is nil, but takes a block"}
        ] do
      invalid = %{grove | profile: profile, local: blocks}
      assert {:error, :invalid_worldgen} = Grove.validate(invalid)

      assert Biome.problem(%{wooded | grove: invalid}) =~ "grove: " <> message
    end
  end

  test "a grove has each of its trees once at the same spacing, only on the surface" do
    %{features: trees} = land = woodland()
    ref = Ref.new!("game", "stone")
    boulder = Feature.new!(%{block: ref, accent: ref, salt: 99, spacing: 64})
    refused = fn fields -> assert_raise(ArgumentError, fn -> Biome.new!(fields) end).message end

    assert length(Biome.new!(%{land | features: [boulder | trees]}).features) == 8
    assert Biome.new!(%{land | features: Enum.reverse(trees)}).grove

    assert refused.(%{land | features: tl(trees)}) =~
             "grove: needs exactly one feature of the kind :spreading_tree, but features: has 0"

    twice = [%{hd(trees) | salt: 98} | trees]

    assert refused.(%{land | features: twice}) =~
             "grove: needs exactly one feature of the kind :spreading_tree, but features: has 2"

    apart = List.update_at(trees, 6, &%{&1 | spacing: 33})

    assert refused.(%{land | features: apart}) =~
             "but :spreading_tree has 32 and :vase_tree has 33"

    lonely = ~r/:spreading_tree grows only in a biome of the realm :surface with a grove:/
    assert refused.(%{land | grove: nil}) =~ lonely
    # Neither the trees nor the grove itself belong to another realm.
    skies = %{land | realm: :skies}
    sea = Map.merge(land, %{realm: :ocean, water: ref})
    deep = land |> Map.drop([:surface, :soil]) |> Map.put(:realm, :underworld)

    for other <- [skies, sea, deep] do
      assert refused.(other) =~ lonely
      assert refused.(%{other | grove: nil}) =~ lonely
      assert refused.(%{other | features: []}) =~ "grove: works only on the surface"
    end

    for tree <- trees do
      least = if tree.kind == :stool_tree, do: 4, else: 10
      assert :ok = Feature.validate(%{tree | height: least, radius: 4, support_depth: 2})

      for {bad, message} <- [
            {%{height: least - 1}, "takes at least #{least} for #{inspect(tree.kind)}"},
            {%{radius: 3}, "takes at least 4 for"},
            {%{support_depth: 1}, "takes at least 2 for"},
            {%{root: nil}, "root: is nil, but takes a block for"},
            {%{branch: nil}, "branch: is nil, but takes a block for"},
            {%{root: nil, branch: nil}, "root: is nil"},
            {%{hangs: true}, "hangs: is true, but takes false for"}
          ] do
        assert Feature.problem(Map.merge(tree, bad)) =~ message
      end
    end
  end

  test "feature ground support is optional and bounded" do
    ref = Ref.new!("game", "stone")
    attrs = %{block: ref, accent: ref}
    assert Feature.new!(attrs).support_depth == 0
    assert Feature.new!(Map.put(attrs, :support_depth, 24)).support_depth == 24
    assert_raise ArgumentError, fn -> Feature.new!(Map.put(attrs, :support_depth, 65)) end
  end

  test "terrain shaping controls are complete and bounded public data" do
    config = generator()
    terrain = Map.fetch!(config, :terrain)
    assert terrain.roughness > 0

    for invalid <- [
          %{terrain | roughness: -1},
          %{terrain | valley_depth: 65},
          %{terrain | plains_strength: 2},
          %{terrain | shelf_height: 0},
          Map.put(terrain, :callback, &Function.identity/1)
        ] do
      assert {:error, :invalid_worldgen} = WorldGenConfig.validate(%{config | terrain: invalid})
    end
  end

  test "biome borders are coherent by default and can be turned off" do
    config = generator()
    assert %Field{} = config.borders
    assert :ok = WorldGenConfig.validate(%{config | borders: nil})

    assert {:error, :invalid_worldgen} =
             WorldGenConfig.validate(%{config | borders: %{config.borders | scale: 0}})
  end

  test "parts expand to mirrored, repeated and bent segments" do
    ref = Ref.new!("game", "bone")

    rib = %{
      block: ref,
      from: {2, 10, 0},
      to: {8, 0, 0},
      radius: {2, 0},
      mirror: true,
      repeat: 3,
      step: {0, 1, 5}
    }

    segments = Part.segments(Part.new!(rib))
    assert length(segments) == 6
    assert hd(segments) == {{2, 10, 0}, {8, 0, 0}, {2, 0}, ref}
    assert {{-2, 12, 10}, {-8, 2, 10}, {2, 0}, ref} in segments

    bent =
      Part.segments(Part.new!(%{rib | mirror: false, repeat: 1} |> Map.put(:via, {12, 8, 0})))

    assert {{2.0, 10.0, _}, _, {2.0, _}, _} = hd(bent)
    assert {_, {8.0, +0.0, _}, {_, +0.0}, _} = List.last(bent)
    # The curve is connected and bulges towards the third point.
    for [{_, to, {_, finish}, _}, {from, _, {start, _}, _}] <-
          Enum.chunk_every(bent, 2, 1, :discard),
        do: assert({to, finish} == {from, start})

    assert bent |> Enum.map(fn {{x, _, _}, _, _, _} -> x end) |> Enum.max() > 8
  end

  test "one distance covers every alternative and every block reference" do
    bone = Ref.new!("game", "bone")
    other = Ref.new!("game", "other")

    attrs = %{
      distance: 1300,
      preference: 0.2,
      parts: [Part.new!(%{block: bone})],
      alternatives: [[Part.new!(%{block: other, to: {149, 0, 0}})]]
    }

    structure = Structure.new!(attrs)
    assert Structure.references(structure) == [bone, other]
    assert Structure.reach(structure) == 150

    for invalid <- [
          %{distance: 0},
          %{distance: 4097},
          %{preference: 1.1},
          %{spacing: 100},
          %{density: 0.5},
          %{alternatives: [[]]},
          %{alternatives: [[Part.new!(%{to: {256, 0, 0}})]]}
        ] do
      assert_raise ArgumentError, fn -> Structure.new!(Map.merge(attrs, invalid)) end
    end
  end

  test "burial belongs to a ground bed and water depth to the sea" do
    ref = Ref.new!("game", "bone")
    attrs = %{parts: [Part.new!(%{block: ref})], follow_ground: true}
    ground = %{id: "b", realm: :surface, surface: ref, soil: ref, rock: ref}
    site = Structure.new!(Map.put(attrs, :burial, {0.7, 8}))
    assert Biome.new!(Map.put(ground, :structures, [site])).structures == [site]
    sea = %{site | water_depth: {1, 48}}
    assert Biome.new!(Map.merge(ground, %{realm: :ocean, water: ref, structures: [sea]}))

    for bad <- [0.5, {1.1, 5}, {-1, 5}, {1, 0}, {0, 257}, {1, 1.5}] do
      assert_raise ArgumentError, ~r/burial/, fn ->
        Structure.new!(Map.put(attrs, :burial, bad))
      end
    end

    for bad <- [24, {0, 10}, {8, 7}, {8, 4097}, {1.5, 10}] do
      assert_raise ArgumentError, ~r/water_depth/, fn ->
        Structure.new!(Map.put(attrs, :water_depth, bad))
      end
    end

    assert_raise ArgumentError, ~r/follow_ground/, fn ->
      Structure.new!(Map.merge(attrs, %{follow_ground: false, burial: {1, 4}}))
    end

    assert_raise ArgumentError, ~r/burial/, fn ->
      Biome.new!(Map.merge(ground, %{realm: :skies, structures: [site]}))
    end

    assert_raise ArgumentError, ~r/water_depth/, fn ->
      Biome.new!(Map.put(ground, :structures, [sea]))
    end
  end

  test "soil and sprouts on structures belong to surface biomes" do
    bone = Ref.new!("game", "bone")
    plant = Ref.new!("game", "plant")
    attrs = %{parts: [Part.new!(%{block: bone})], sprout: plant, soil_cover: 0.5}
    site = Structure.new!(attrs)
    assert plant in Structure.references(site)

    for bad <- [%{soil_cover: 0}, %{soil_cover: 1.1}, %{sprout: "unknown"}] do
      assert_raise ArgumentError, fn -> Structure.new!(Map.merge(attrs, bad)) end
    end

    assert_raise ArgumentError, ~r/soil_cover/, fn ->
      Biome.new!(%{id: "deep", realm: :underworld, rock: bone, structures: [site]})
    end
  end

  test "a structure of the underworld can lie in a hall, partly in one or in solid rock" do
    ref = Ref.new!("game", "bone")
    attrs = %{parts: [Part.new!(%{block: ref, to: {40, 0, 0}, radius: 3})]}
    assert Structure.new!(attrs).hall == nil
    assert %Hall{open: 0.6, partly: 0.25, margin: {8, 32}, headroom: {6, 16}} = Hall.new!(%{})
    hall = Hall.new!(%{open: 0.5, partly: 0.5, margin: {4, 48}, headroom: {10, 10}})
    remains = Structure.new!(Map.put(attrs, :hall, hall))

    for {bad, message} <- [
          {%{open: 1.5}, ~r/open: and partly: take numbers from 0 to 1/},
          {%{open: 0.8, partly: 0.3}, ~r/together at most 1/},
          {%{margin: {3, 20}}, ~r/margin: takes \{least, most\}/},
          {%{margin: {20, 10}}, ~r/margin:/},
          {%{margin: 12}, ~r/margin:/},
          {%{headroom: {8, 49}}, ~r/headroom: takes \{least, most\}/}
        ] do
      assert_raise ArgumentError, message, fn -> Hall.new!(bad) end
      broken = Map.merge(hall, bad)

      assert_raise ArgumentError, ~r/hall: /, fn ->
        Structure.new!(Map.put(attrs, :hall, broken))
      end
    end

    assert_raise ArgumentError,
                 ~r/hall: is %{open: 1}, but takes a %Wyram.WorldGen.Hall\{\} or nil/,
                 fn ->
                   Structure.new!(Map.put(attrs, :hall, %{open: 1}))
                 end

    deep = Biome.new!(%{id: "deep", realm: :underworld, rock: ref, structures: [remains]})
    assert ref in Biome.references(deep)

    # Only the underworld has rock around a structure.
    for {realm, ground} <- [
          surface: %{surface: ref, soil: ref, rock: ref},
          ocean: %{surface: ref, soil: ref, rock: ref, water: ref},
          skies: %{surface: ref, soil: ref, rock: ref}
        ] do
      fields = Map.merge(%{id: "b", realm: realm, structures: [remains]}, ground)

      assert_raise ArgumentError, ~r/hall: works only in the realm :underworld/, fn ->
        Biome.new!(fields)
      end
    end
  end

  test "wear is optional and ranges from untouched to heavily worn" do
    attrs = %{parts: [Part.new!(%{block: Ref.new!("game", "stone")})]}
    assert Map.fetch!(Structure.new!(attrs), :wear) == 0

    for wear <- [0, 0.4, 1] do
      assert Map.fetch!(Structure.new!(Map.put(attrs, :wear, wear)), :wear) == wear
    end

    for wear <- [-0.01, 1.01, :heavy] do
      assert_raise ArgumentError, ~r/wear/, fn -> Structure.new!(Map.put(attrs, :wear, wear)) end
    end
  end

  test "structures stay within the size that generation can place" do
    ref = Ref.new!("game", "bone")
    part = fn attrs -> Part.new!(Map.merge(%{block: ref, to: {100, 0, 0}, radius: 4}, attrs)) end
    attrs = %{parts: [part.(%{})]}
    assert_in_delta Structure.reach(Structure.new!(attrs)), 104, 0.001
    assert Structure.references(Structure.new!(attrs)) == [ref]

    for invalid <- [
          %{parts: []},
          %{attrs | parts: [part.(%{to: {253, 0, 0}})]},
          %{attrs | parts: [part.(%{repeat: 64, step: {0, 5, 0}})]},
          Map.put(attrs, :spacing, 100),
          Map.put(attrs, :scale, {0.5, 3}),
          Map.put(attrs, :scale, {1.5, 1.0}),
          Map.put(attrs, :max_slope, 1.5),
          Map.put(attrs, :parts, List.duplicate(part.(%{repeat: 64}), 17))
        ] do
      assert_raise ArgumentError, fn -> Structure.new!(invalid) end
    end

    assert_raise ArgumentError, fn -> part.(%{from: {0, 0}}) end
    assert_raise ArgumentError, fn -> part.(%{radius: {-1, 2}}) end

    [biome] = generator().biomes
    structure = Structure.new!(attrs)
    assert ref in Biome.references(%{biome | structures: [structure]})

    assert {:error, :invalid_worldgen} =
             Biome.validate(%{biome | structures: [structure, structure]})
  end

  defp fields(struct), do: Map.from_struct(struct)

  defp ground do
    ref = Ref.new!("game", "stone")
    %{id: "woodland", realm: :surface, surface: ref, soil: ref, rock: ref}
  end

  defp grove do
    blocks = fn list, most -> for i <- 1..most, do: Ref.new!("game", "#{list}#{i}") end

    Grove.new!(%{
      stands: %Field{salt: 71},
      magic: %Field{salt: 73},
      fringe: blocks.("fringe", 7),
      floor: blocks.("floor", 11),
      beds: blocks.("beds", 11),
      lantern: Ref.new!("game", "lantern")
    })
  end

  defp woodland do
    [wood, leaves, root, branch] = Enum.map(~w(wood leaves root branch), &Ref.new!("game", &1))

    trees =
      for {kind, salt} <- Enum.with_index(Feature.grove_kinds(), 1) do
        size = %{radius: 5, height: 13, support_depth: 6, spacing: 32, salt: salt}
        blocks = %{block: wood, accent: leaves, root: root, branch: branch}
        Feature.new!(Map.merge(size, Map.put(blocks, :kind, kind)))
      end

    Map.merge(ground(), %{features: trees, grove: grove()})
  end

  defp generator do
    ref = Ref.new!("game", "stone")

    biome =
      Biome.new!(%{
        id: "wilds",
        realm: :surface,
        surface: ref,
        soil: ref,
        rock: ref,
        water: ref
      })

    WorldGenConfig.new!(%{biomes: [biome]})
  end
end
