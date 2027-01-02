defmodule Wyram.Engine.WorldGenerator do
  @moduledoc """
  Compiles public generation data into one shared immutable native resource.

  A description contains everything a world needs to regenerate its terrain. Change
  the algorithm name whenever native code would turn the same settings into different
  terrain, and keep opening older names for as long as their worlds should load. A new
  setting can instead get a default in `open/2` that keeps the terrain of worlds saved
  without it.
  """
  alias Wyram.Block.Submerged
  alias Wyram.Engine.{BlockRegistry, ChunkData, Native}
  alias Wyram.Engine.WorldGenerator.Earlier
  alias Wyram.WorldGen.{Air, Biome, Clouds, Config, Feature, Grove, Realms, Structure, Weather}
  @layers "layers-1"
  @density "density-4"
  @flat "flat-1"
  # The air of the skies begins this far below them. Same as in the generator.
  @high_air 64

  @type description :: %{
          algorithm: String.t(),
          bounds: {integer(), integer()},
          settings: [pos_integer()] | map()
        }

  @field_order [
    :continentalness,
    :erosion,
    :tectonics,
    :temperature,
    :humidity,
    :detail,
    :underworld_temperature,
    :underworld_humidity,
    :skies_temperature,
    :skies_humidity
  ]

  def normalize(nil), do: nil

  def normalize(config) do
    biomes =
      config.biomes
      |> Enum.sort_by(&{realm(&1), &1.id})
      |> Enum.map(fn biome ->
        %{
          biome
          | features: Enum.sort_by(biome.features, & &1.salt),
            structures: Enum.sort_by(biome.structures, & &1.salt),
            rooms: normalize_rooms(biome.rooms)
        }
      end)

    %{config | biomes: biomes}
  end

  defp normalize_rooms(%{sealed: %{features: features} = sealed} = rooms),
    do: %{rooms | sealed: %{sealed | features: Enum.sort_by(features, & &1.salt)}}

  defp normalize_rooms(rooms), do: rooms

  def compile(config, seed, palette, blocks),
    do: config |> describe(palette, blocks) |> open(seed)

  @doc "Resolved settings for new terrain, independent of later plugin changes."
  @spec describe(Config.t() | nil, [pos_integer()] | nil, map()) :: description()
  def describe(nil, palette, _blocks),
    do: %{algorithm: @layers, bounds: {0, 511}, settings: palette}

  def describe(config, _palette, blocks) do
    %{
      algorithm: @density,
      bounds: Config.bounds(config),
      settings: config |> normalize() |> wire(blocks)
    }
  end

  @doc """
  Endless flat ground whose top is `y = 0`, made of a surface, soil and rock block.
  Characters start around the `spawn` cell.
  """
  @spec flat([pos_integer()], {integer(), integer(), integer()}) :: description()
  def flat([_surface, _soil, _rock] = blocks, {_, _, _} = spawn),
    do: %{algorithm: @flat, bounds: {-64, 127}, settings: %{blocks: blocks, spawn: spawn}}

  @spec supported?(String.t()) :: boolean()
  def supported?(algorithm), do: algorithm in [@layers, @density, @flat]

  @spec open(description(), non_neg_integer()) :: {:ok, map()} | {:error, term()}
  def open(%{algorithm: @layers, bounds: bounds, settings: palette}, seed),
    do:
      {:ok,
       %{
         resource: nil,
         seed: seed,
         palette: palette,
         bounds: bounds,
         weather: [weather(%Weather{})],
         air: [air(%Air{})],
         clouds: Clouds.heights(%Clouds{}),
         skies: nil
       }}

  def open(%{algorithm: @density, bounds: bounds, settings: settings}, seed) do
    settings =
      settings
      |> Earlier.named()
      |> Map.put_new(:rift_spread, 0)
      |> Map.put_new(:geology, [])
      |> Map.put_new(:surface_flows, [])

    with {:ok, resource} <- Native.compile_generator(seed, settings) do
      {:ok,
       %{
         resource: resource,
         seed: seed,
         bounds: bounds,
         biome_names: Enum.map(settings.biomes, &biome_name/1),
         atmosphere: if(settings.geology != [], do: settings.sea_level),
         weather: Enum.map(settings.biomes, & &1.weather),
         air: Enum.map(settings.biomes, & &1.air),
         clouds: clouds(settings),
         skies: skies(settings)
       }}
    end
  end

  def open(%{algorithm: @flat, bounds: bounds, settings: settings}, seed),
    do:
      {:ok,
       %{
         resource: nil,
         flat: settings.blocks,
         spawn: settings.spawn,
         seed: seed,
         bounds: bounds,
         weather: [weather(%Weather{rain: 0.0, fog: 0.0})],
         air: [air(%Air{})],
         clouds: Clouds.heights(%Clouds{}),
         skies: nil
       }}

  def open(%{algorithm: algorithm}, _seed), do: {:error, {:unsupported_generator, algorithm}}

  # Worlds saved before clouds had heights of their own get the usual ones.
  defp clouds(settings) do
    heights = Map.get(settings, :clouds) || Clouds.heights(%Clouds{})
    Enum.map(heights, &(&1 + settings.sea_level))
  end

  # Which biomes are those of the skies, and a height that still belongs to the land below.
  defp skies(%{realms: {_, _, _, {lowest, _}}} = settings) do
    skies = Enum.find_index(Realms.names(), &(&1 == :skies))

    %{
      biomes: Enum.map(settings.biomes, &(&1.realm == skies)),
      below: settings.sea_level + lowest - @high_air
    }
  end

  @doc "Makes chunks, as `Wyram.Engine.ChunkData`."
  def chunks(%{flat: blocks, bounds: bounds}, keys),
    do: Enum.map(keys, fn {_, cy, _} = key -> {key, flat_chunk(cy, blocks, bounds)} end)

  def chunks(%{resource: nil} = context, keys) do
    Enum.map(keys, fn {x, y, z} = key ->
      {low, high} = context.bounds

      data =
        if y * 16 + 15 < low or y * 16 > high,
          do: ChunkData.air(),
          else: apply(Native, :generate_chunk, [context.seed, x, y, z] ++ context.palette)

      {key, data}
    end)
  end

  def chunks(context, keys) do
    keys
    |> Enum.chunk_every(32)
    |> Enum.flat_map(fn batch ->
      {:ok, chunks} = Native.generate_world_chunks(context.resource, batch)
      chunks
    end)
  end

  defp flat_chunk(cy, blocks, {low, _}) do
    layers = Enum.map((cy * 16)..(cy * 16 + 15), &flat_layer(&1, blocks, low))

    case Enum.uniq(layers) do
      [id] -> <<id::little-16>>
      _ -> for id <- layers, into: <<>>, do: :binary.copy(<<id::little-16>>, 256)
    end
  end

  defp flat_layer(y, _blocks, low) when y >= 0 or y < low, do: 0
  defp flat_layer(-1, [surface, _, _], _), do: surface
  defp flat_layer(y, [_, soil, _], _) when y >= -4, do: soil
  defp flat_layer(_, [_, _, rock], _), do: rock

  def wire(config, blocks) do
    %{
      min_y: config.min_y,
      height: config.height,
      sea_level: config.sea_level,
      realms:
        {config.realms.highest_land, config.realms.deepest_sea, config.realms.underworld,
         config.realms.skies},
      relief: config.relief,
      rift_spread: config.rift_spread,
      surface_flows: surface_flows(config, blocks),
      geology: Enum.map(config.geology, &handle(&1, blocks)),
      blend: config.blend / 1,
      borders: if(config.borders, do: field(config.borders)),
      terrain:
        {config.terrain.roughness / 1, config.terrain.valley_depth / 1,
         config.terrain.plains_strength / 1, config.terrain.shelf_height,
         config.terrain.shelf_strength / 1},
      fields: Enum.map(@field_order, &field(config.fields[&1])),
      carvers: Enum.map(config.carvers, &carver/1),
      caverns: caverns(config.caverns),
      islands: islands(config.islands, Config.island_layers(config)),
      clouds: Clouds.heights(config.clouds),
      biomes: Enum.map(config.biomes, &biome(&1, blocks))
    }
  end

  # Persist the actual handles. Palettes need not assign consecutive IDs.
  defp surface_flows(%{geology: []}, _blocks), do: []

  defp surface_flows(config, blocks) do
    config.biomes
    |> Enum.map(& &1.water)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
    |> Enum.flat_map(&BlockRegistry.flow_palette(Submerged.canonical_id(&1), blocks))
  end

  defp field(value), do: {value.scale / 1, value.octaves, value.salt}

  defp carver(value),
    do:
      {Enum.find_index([:caves, :rift], &(&1 == value.kind)), field(value.field),
       value.threshold / 1, value.min_y, value.max_y, value.surface_buffer}

  defp caverns(nil), do: nil
  defp caverns(value), do: {value.spacing, value.level, value.closed / 1, value.salt}

  defp islands(_, nil), do: nil

  defp islands(value, layers),
    do: {field(value.field), layers, value.thickness, value.relief, value.threshold / 1}

  defp realm(biome), do: Enum.find_index(Realms.names(), &(&1 == biome.realm))

  # Older descriptions retain the realm but have no biome identifier.
  defp biome_name(%{id: id}), do: id
  defp biome_name(%{realm: realm}), do: Realms.names() |> Enum.at(realm) |> Atom.to_string()

  defp biome(value, blocks) do
    %{
      id: value.id,
      realm: realm(value),
      climate: Enum.map(Biome.axes(), &(value.climate[&1] / 1)),
      surface: handle(value.surface || value.rock, blocks),
      soil: handle(value.soil || value.rock, blocks),
      rock: handle(value.rock, blocks),
      water: handle(value.water, blocks),
      elevation_offset: value.elevation_offset,
      mesas: if(value.mesas, do: {field(value.mesas.field), value.mesas.height}),
      bands: Enum.map(value.bands, &{&1.from, handle(&1.block, blocks)}),
      features: Enum.map(value.features, &feature(&1, blocks)),
      structures: Enum.map(value.structures, &structure(&1, blocks)),
      rooms: rooms(value.rooms, blocks),
      cover: Enum.map(value.cover, &cover(&1, blocks)),
      weather: weather(value.weather),
      air: air(value.air)
    }
    |> put_grove(value.grove, blocks)
  end

  # Other biomes have no such key, so that their descriptions stay as older worlds saved them.
  # The native generator takes a missing key for no grove.
  defp put_grove(biome, nil, _), do: biome

  defp put_grove(biome, value, blocks) do
    [fringe, floor, beds] =
      for places <- [value.fringe, value.floor, value.beds],
          do: Enum.map(places, &handle(&1, blocks))

    grove =
      {field(value.stands), field(value.magic), fringe, floor, beds,
       handle(value.lantern, blocks)}

    biome = Map.put(biome, :grove, grove)

    # Keep the original Woodland tuple intact. A profile and its local palette travel together.
    if value.profile == :woodland do
      biome
    else
      profile = Enum.find_index(Grove.profiles(), &(&1 == value.profile))
      Map.put(biome, :grove_profile, {profile, Enum.map(value.local, &handle(&1, blocks))})
    end
  end

  # Only the engine reads weather, air and clouds; terrain does not depend on them.
  defp weather(value),
    do: %{
      clouds: value.clouds / 1,
      rain: value.rain / 1,
      storms: value.storms / 1,
      fog: value.fog / 1
    }

  defp air(%{color: {r, g, b}} = value),
    do: %{haze: value.haze / 1, red: r / 255, green: g / 255, blue: b / 255}

  defp feature(value, blocks),
    do: %{
      kind: Enum.find_index(Feature.kinds(), &(&1 == value.kind)),
      block: handle(value.block, blocks),
      accent: handle(value.accent, blocks),
      root: handle(value.root, blocks),
      branch: handle(value.branch, blocks),
      spacing: value.spacing,
      density: value.density / 1,
      radius: value.radius,
      height: value.height,
      salt: value.salt,
      support_depth: value.support_depth,
      hangs: value.hangs
    }

  defp rooms(nil, _), do: nil

  defp rooms(value, blocks),
    do: %{
      density: value.density / 1,
      passages: value.passages / 1,
      ramps: value.ramps / 1,
      entrances: value.entrances / 1,
      radius: value.radius,
      height: value.height,
      sealed: sealed(value.sealed, blocks)
    }

  defp sealed(nil, _), do: nil

  defp sealed(value, blocks),
    do: %{
      distance: value.distance,
      trail: handle(value.trail, blocks),
      reach: value.reach,
      salt: value.salt,
      features: Enum.map(value.features, &feature(&1, blocks))
    }

  defp cover(value, blocks),
    do:
      {value.on == :ceiling, handle(value.block, blocks), field(value.field), value.threshold / 1,
       value.depth}

  defp structure(value, blocks) do
    {smallest, largest} = value.scale

    choices =
      for choice <- Structure.choices(value) do
        for {from, to, radius, block} <- Structure.segments(%{value | parts: choice}),
            do: {floats(from), floats(to), floats(radius), handle(block, blocks)}
      end

    {spacing, density, search} = Structure.grid(value)

    %{
      spacing: spacing,
      density: density / 1,
      search: search,
      follow_ground: value.follow_ground,
      burial: burial(value.burial),
      water_depth: value.water_depth,
      overgrowth: {value.soil_cover / 1, handle(value.sprout, blocks)},
      hall: hall(value.hall),
      salt: value.salt,
      offset: value.offset,
      scale: {smallest / 1, largest / 1},
      max_slope: value.max_slope / 1,
      wear: value.wear / 1,
      choices: choices
    }
  end

  defp burial(nil), do: nil
  defp burial({chance, cover}), do: {chance / 1, cover}

  defp hall(nil), do: nil

  defp hall(value),
    do: %{
      open: value.open / 1,
      partly: value.partly / 1,
      margin: value.margin,
      headroom: value.headroom
    }

  defp floats({a, b}), do: {a / 1, b / 1}
  defp floats({a, b, c}), do: {a / 1, b / 1, c / 1}

  defp handle(nil, _), do: 0
  defp handle(place, blocks), do: Map.fetch!(blocks, Submerged.canonical_id(place))
end
