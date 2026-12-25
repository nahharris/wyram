defmodule Wyram.Engine.WorldGenerator do
  @moduledoc """
  Compiles public generation data into one shared immutable native resource.

  A description contains everything a world needs to regenerate its terrain. Change
  the algorithm name whenever native code would turn the same settings into different
  terrain, and keep opening older names for as long as their worlds should load. A new
  setting instead gets a default in `complete/1` that keeps the terrain of worlds saved
  without it.
  """
  alias Wyram.Block.Ref
  alias Wyram.Engine.Native
  alias Wyram.WorldGen.{Biome, Config, Structure, Weather}
  @layers "layers-1"
  @density "density-2"
  @flat "flat-1"

  @type description :: %{
          algorithm: String.t(),
          bounds: {integer(), integer()},
          settings: [pos_integer()] | map()
        }

  @field_order [:continentalness, :erosion, :tectonics, :temperature, :humidity, :detail]

  def normalize(nil), do: nil

  def normalize(config) do
    biomes =
      config.biomes
      |> Enum.sort_by(& &1.id)
      |> Enum.map(fn biome ->
        %{
          biome
          | features: Enum.sort_by(biome.features, & &1.salt),
            structures: Enum.sort_by(biome.structures, & &1.salt)
        }
      end)

    %{config | biomes: biomes}
  end

  @doc "Fingerprint that single-file saves used in place of the settings themselves."
  def legacy_identity(nil), do: "legacy-v1"

  def legacy_identity(config) do
    config = normalize(config)

    config
    |> Map.from_struct()
    |> Map.drop([:seed, :borders])
    |> Map.put(:biomes, Enum.map(config.biomes, &Map.drop(&1, [:structures, :weather])))
    |> then(&:erlang.term_to_binary({:density_v2, &1}, [:deterministic]))
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  @doc "The settings that a single-file save with this configuration was made with."
  def legacy_settings(nil), do: nil

  def legacy_settings(config) do
    %{config | borders: nil, biomes: Enum.map(config.biomes, &%{&1 | structures: []})}
  end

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
         weather: [weather(%Weather{})]
       }}

  def open(%{algorithm: @density, bounds: bounds, settings: settings}, seed) do
    settings = complete(settings)

    with {:ok, resource} <- Native.compile_generator(seed, settings) do
      weather = Enum.map(settings.biomes, & &1.weather)
      {:ok, %{resource: resource, seed: seed, bounds: bounds, weather: weather}}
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
         weather: [weather(%Weather{rain: 0.0, fog: 0.0})]
       }}

  def open(%{algorithm: algorithm}, _seed), do: {:error, {:unsupported_generator, algorithm}}

  defp complete(settings) do
    missing = %{structures: [], weather: weather(%Weather{})}

    %{borders: nil}
    |> Map.merge(settings)
    |> Map.update!(:biomes, fn biomes -> Enum.map(biomes, &Map.merge(missing, &1)) end)
  end

  def chunks(%{flat: blocks, bounds: bounds}, keys),
    do: Enum.map(keys, fn {_, cy, _} = key -> {key, flat_chunk(cy, blocks, bounds)} end)

  def chunks(%{resource: nil} = context, keys) do
    Enum.map(keys, fn {x, y, z} = key ->
      {low, high} = context.bounds

      data =
        if y * 16 + 15 < low or y * 16 > high,
          do: :binary.copy(<<0>>, 8192),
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

  defp flat_chunk(cy, [surface, soil, rock], {low, _}) do
    for y <- (cy * 16)..(cy * 16 + 15), into: <<>> do
      id =
        cond do
          y >= 0 or y < low -> 0
          y == -1 -> surface
          y >= -4 -> soil
          true -> rock
        end

      :binary.copy(<<id::little-16>>, 256)
    end
  end

  def wire(config, blocks) do
    %{
      min_y: config.min_y,
      height: config.height,
      sea_level: config.sea_level,
      relief: config.relief,
      blend: config.blend / 1,
      borders: if(config.borders, do: field(config.borders)),
      terrain:
        {config.terrain.roughness / 1, config.terrain.valley_depth / 1,
         config.terrain.plains_strength / 1, config.terrain.shelf_height,
         config.terrain.shelf_strength / 1},
      fields: Enum.map(@field_order, &field(config.fields[&1])),
      carvers: Enum.map(config.carvers, &carver/1),
      islands: islands(config.islands),
      biomes: Enum.map(config.biomes, &biome(&1, blocks))
    }
  end

  defp field(value), do: {value.scale / 1, value.octaves, value.salt}

  defp carver(value),
    do:
      {Enum.find_index([:caves, :rift], &(&1 == value.kind)), field(value.field),
       value.threshold / 1, value.min_y, value.max_y, value.surface_buffer}

  defp islands(nil), do: nil

  defp islands(value),
    do: {field(value.field), value.base_y, value.thickness, value.relief, value.threshold / 1}

  defp biome(value, blocks) do
    %{
      climate: Enum.map(Biome.axes(), &(value.climate[&1] / 1)),
      surface: handle(value.surface, blocks),
      soil: handle(value.soil, blocks),
      rock: handle(value.rock, blocks),
      water: handle(value.water, blocks),
      elevation_offset: value.elevation_offset,
      features: Enum.map(value.features, &feature(&1, blocks)),
      structures: Enum.map(value.structures, &structure(&1, blocks)),
      weather: weather(value.weather)
    }
  end

  # Only the engine reads this part; terrain does not depend on it.
  defp weather(value),
    do: %{
      clouds: value.clouds / 1,
      rain: value.rain / 1,
      storms: value.storms / 1,
      fog: value.fog / 1
    }

  defp feature(value, blocks),
    do:
      {Enum.find_index([:tree, :boulder, :crystal], &(&1 == value.kind)),
       handle(value.block, blocks), handle(value.accent, blocks), value.spacing,
       value.density / 1,
       {value.radius, value.height, value.salt, value.support_depth,
        Enum.find_index([:surface, :island], &(&1 == value.domain))}}

  defp structure(value, blocks) do
    {smallest, largest} = value.scale

    parts =
      for {from, to, radius, block} <- Structure.segments(value),
          do: {floats(from), floats(to), floats(radius), handle(block, blocks)}

    {value.spacing, value.density / 1, value.salt,
     Enum.find_index([:surface, :island, :seabed], &(&1 == value.domain)), value.offset,
     floats({smallest, largest, value.max_slope}), parts}
  end

  defp floats({a, b}), do: {a / 1, b / 1}
  defp floats({a, b, c}), do: {a / 1, b / 1, c / 1}

  defp handle(nil, _), do: 0
  defp handle(ref, blocks), do: Map.fetch!(blocks, Ref.canonical_id(ref))
end
