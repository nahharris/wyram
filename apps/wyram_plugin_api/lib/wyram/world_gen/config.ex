defmodule Wyram.WorldGen.Config do
  @moduledoc """
  Versioned data-only generation pipeline. The default world is 2,048 blocks tall, from -1,024
  through 1,023, with the sea at zero.

  `biomes` lists the biomes of all realms, and `realms` tells how high each realm lies. A world
  needs a biome of the surface. Without ocean biomes the land goes on below the sea, without
  biomes of the underworld its rock goes on to the bottom, and without biomes of the skies
  there are no islands. `caverns` is the grid that the rooms of underworld biomes lie on,
  and `clouds` tells how high the clouds are. On the twenty-family Surface atlas,
  `rift_spread` allows up to 96 blocks of separation at an ancient rift. Zero
  leaves the terrain unchanged.
  """
  alias Wyram.WorldGen.{Biome, Carver, Caverns, Clouds, Field, Islands, Realms, Schema, Terrain}

  # No world reaches further than this, and its generator has the same limits.
  @lowest -4096
  @highest 4095
  @fields %{
    continentalness: %Field{scale: 1536.0, salt: 11},
    erosion: %Field{scale: 256.0, salt: 23},
    tectonics: %Field{scale: 640.0, salt: 31},
    temperature: %Field{scale: 1024.0, salt: 43},
    humidity: %Field{scale: 768.0, salt: 53},
    detail: %Field{scale: 64.0, salt: 61},
    underworld_temperature: %Field{scale: 1024.0, salt: 113},
    underworld_humidity: %Field{scale: 768.0, salt: 127},
    skies_temperature: %Field{scale: 1024.0, salt: 131},
    skies_humidity: %Field{scale: 768.0, salt: 139}
  }
  defstruct version: 1,
            seed: 2026,
            min_y: -1024,
            height: 2048,
            sea_level: 0,
            realms: %Realms{},
            relief: 140,
            rift_spread: 0,
            geology: [],
            blend: 0.2,
            borders: %Field{scale: 96.0, octaves: 3, salt: 67},
            terrain: %Terrain{},
            fields: @fields,
            carvers: [%Carver{}],
            caverns: %Caverns{},
            islands: %Islands{},
            clouds: %Clouds{},
            biomes: []

  @type t :: %__MODULE__{}
  def new!(attrs), do: Schema.new!(__MODULE__, attrs)
  def bounds(value), do: {value.min_y, value.min_y + value.height - 1}
  def references(value), do: value.geology ++ Enum.flat_map(value.biomes, &Biome.references/1)
  def validate(value), do: Schema.result(problem(value) == nil)

  @doc "The biomes of one realm."
  @spec biomes(t(), Realms.name()) :: [Biome.t()]
  def biomes(value, realm), do: Enum.filter(value.biomes, &(&1.realm == realm))

  @doc """
  The layers of the islands as `{lowest, highest}` heights of the world, or nil in a world
  without islands. Without `layers:`, the part of the skies that lies in the world is one.
  """
  @spec island_layers(t()) :: [{integer(), integer()}] | nil
  def island_layers(%{islands: islands} = value) do
    {lowest, highest} = value.realms.skies
    whole = {lowest, min(highest, elem(bounds(value), 1) - value.sea_level)}

    if islands != nil and biomes(value, :skies) != [],
      do:
        for(
          {low, high} <- islands.layers || [whole],
          do: {value.sea_level + low, value.sea_level + high}
        )
  end

  @doc false
  def problem(value) do
    cond do
      not Schema.complete?(value, __MODULE__) or value.version != 1 or
          not Schema.integer?(value.seed, 0, 18_446_744_073_709_551_615) ->
        "fields are missing or unknown"

      not valid_vertical?(value) ->
        "min_y:, height: and sea_level: do not describe a world"

      problem = heights_problem(value) ->
        problem

      problem = Schema.problem(value, __MODULE__, &pipeline/1) ->
        problem

      true ->
        biomes_problem(value.biomes) || realms_problem(value)
    end
  end

  defp heights_problem(value) do
    Enum.find_value([realms: Realms, clouds: Clouds], fn {key, module} ->
      problem = value |> Map.fetch!(key) |> module.problem()
      problem && "#{key}: #{problem}"
    end)
  end

  defp valid_vertical?(value) do
    Schema.integer?(value.min_y, @lowest, @highest) and rem(value.min_y, 16) == 0 and
      Schema.integer?(value.height, 64, 2048) and rem(value.height, 16) == 0 and
      value.min_y + value.height <= @highest + 1 and
      Schema.integer?(value.sea_level, value.min_y + 8, value.min_y + value.height - 8)
  end

  defp pipeline(_) do
    [
      Schema.whole(:relief, 0, 192),
      Schema.whole(:rift_spread, 0, 96),
      {:geology, &geology_problem/1},
      Schema.number(:blend, 0.01, 1),
      Schema.optional(:borders, Field),
      {:terrain, &Terrain.problem/1},
      {:fields, &fields_problem/1},
      {:carvers, &Schema.list_problem(&1, Carver, 4)},
      Schema.optional(:caverns, Caverns),
      Schema.optional(:islands, Islands)
    ]
  end

  defp geology_problem([]), do: nil

  defp geology_problem(places) when is_list(places) and length(places) in [145, 148] do
    unless Enum.all?(places, &is_struct(&1, Wyram.Block.Ref)), do: "requires block references"
  end

  defp geology_problem(_),
    do: "requires 145 geological handles with an optional three for hydrology, or []"

  defp fields_problem(fields) when is_map(fields) do
    lacks = Enum.find(Map.keys(@fields), &(not is_map_key(fields, &1)))
    unknown = Enum.find(Map.keys(fields), &(not is_map_key(@fields, &1)))

    cond do
      lacks ->
        "lacks #{lacks}:"

      unknown ->
        "has no use for #{unknown_name(unknown)}"

      true ->
        Enum.find_value(fields, fn {key, field} ->
          problem = Field.problem(field)
          problem && "#{key}: #{problem}"
        end)
    end
  end

  defp fields_problem(_), do: "takes a map of %Wyram.WorldGen.Field{}"

  defp unknown_name(key), do: if(is_atom(key), do: "#{key}:", else: Schema.show(key))

  defp biomes_problem(biomes) when is_list(biomes) do
    invalid = Enum.find_value(biomes, &Biome.problem/1)
    realms = if invalid, do: %{}, else: Enum.group_by(biomes, & &1.realm)

    cond do
      invalid ->
        "biomes: #{invalid}"

      length(Enum.uniq_by(biomes, & &1.id)) != length(biomes) ->
        "biomes: lists the same biome twice"

      not is_map_key(realms, :surface) ->
        "biomes: needs a biome of the realm :surface, where players start"

      crowded = Enum.find(realms, fn {_, biomes} -> crowded?(biomes) end) ->
        "biomes: has more than 32 biomes or 64 features in the realm #{inspect(elem(crowded, 0))}"

      true ->
        nil
    end
  end

  defp biomes_problem(_), do: "biomes: takes a list of biomes"

  defp crowded?(biomes),
    do: length(biomes) > 32 or Enum.sum(Enum.map(biomes, &features/1)) > 64

  defp features(%{rooms: %{sealed: %{features: more}}} = biome),
    do: length(biome.features) + length(more)

  # Seven tree forms share one anchor draw. Reserve the staggered draw in
  # forest profiles as well, even in a partial catalog without regional infill.
  defp features(%{grove: %{profile: profile}} = biome) do
    grids =
      if profile in [:woodland, :needlewoods, :boughlands, :rainforests, :cloud_forests],
        do: 2,
        else: 1

    length(biome.features) - 7 + grids
  end

  defp features(biome), do: length(biome.features)

  defp realms_problem(value), do: rooms_problem(value) || islands_problem(value)

  defp rooms_problem(value) do
    Enum.find_value(value.biomes, fn biome ->
      problem = biome.rooms && Caverns.problem_with(value.caverns, biome.rooms)
      if problem, do: "rooms: of the biome #{biome.id} #{problem}"
    end)
  end

  defp islands_problem(value) do
    {lowest, highest} = value.realms.skies
    floor = max(value.sea_level + lowest, value.min_y)
    limit = min(value.sea_level + highest, elem(bounds(value), 1))
    fits? = fn {low, high} -> low >= floor and low + 8 <= high and high <= limit end

    case Enum.find(island_layers(value) || [], &(not fits?.(&1))) do
      nil ->
        nil

      {low, high} when high < low + 8 ->
        "islands: need 8 blocks above #{low}, but the skies of this world end at #{limit}"

      {low, high} ->
        "islands: a layer lies from #{low} to #{high}, but the skies of this world reach " <>
          "from #{floor} to #{limit}"
    end
  end
end
