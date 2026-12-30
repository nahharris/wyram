defmodule Wyram.WorldGen.Biome do
  @moduledoc """
  A biome of one realm, used by defbiome declarations and game builders.

  `realm` is `:surface`, `:ocean`, `:underworld` or `:skies`. Each realm picks its biome for a
  place on its own, so a biome never changes what lies in another realm. Only the ways
  down belong to two: a structure or other ground of the surface can move or remove a chasm.
  Everything else follows the realm:

  | | Surface | Ocean | Underworld | Skies |
  | --- | --- | --- | --- | --- |
  | Ground | `surface`, `soil`, `rock` | the same, as the sea floor | `rock` | `surface`, `soil`, `rock` of the islands |
  | `water` | fills the sea if the world has no ocean biome | fills the sea | none | none |
  | `features` | on dry land | in the water, on the sea floor | on the floor of caves | on islands |
  | `structures` | on dry land | on the sea floor | at any depth in the rock, or in a `hall` | on islands that are large enough |
  | `climate` | all axes | all axes | `temperature`, `humidity` | `temperature`, `humidity` |

  Biomes of the underworld can also have `rooms`, and `cover` on the floors and ceilings of their
  caves. See `Wyram.WorldGen.Rooms` and `Wyram.WorldGen.Cover`.

  `elevation_offset` lifts or lowers the ground of the surface and the ocean, and fades out
  toward the shore. `weather` and `air` tell what it is like to be there.

  A surface biome can raise `mesas` with a noise `field` and a summit `height` above sea
  level. Its `bands` change the rock from each named world height up to the next band.

  A surface biome with a `grove` needs one feature of each kind in
  `Wyram.WorldGen.Feature.grove_kinds/0`, all with the same `spacing`, and can have others
  beside them. No other biome can have those kinds. See `Wyram.WorldGen.Grove`.
  """
  alias Wyram.Block.Submerged

  alias Wyram.WorldGen.{
    Air,
    Cover,
    Feature,
    Field,
    Grove,
    Realms,
    Rooms,
    Schema,
    Structure,
    Weather
  }

  @axes [:temperature, :humidity, :continentalness, :erosion, :elevation, :tectonics]
  @own_axes [:temperature, :humidity]
  defstruct id: nil,
            name: nil,
            realm: nil,
            climate: Map.new(@axes, &{&1, 0.5}),
            surface: nil,
            soil: nil,
            rock: nil,
            water: nil,
            elevation_offset: 0,
            mesas: nil,
            bands: [],
            features: [],
            structures: [],
            rooms: nil,
            cover: [],
            weather: %Weather{},
            air: %Air{},
            grove: nil

  @type t :: %__MODULE__{}

  def axes, do: @axes

  def new!(attrs) do
    default = Map.new(@axes, &{&1, 0.5})
    Schema.new!(__MODULE__, Map.update(attrs, :climate, default, &Map.merge(default, &1)))
  end

  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(value) do
    if Schema.complete?(value, __MODULE__) do
      Wyram.Name.problem(value.name) || realm_problem(value) || ground_problem(value) ||
        climate_problem(value) ||
        terrain_problem(value) || content_problem(value) || cave_problem(value)
    else
      "fields are missing or unknown"
    end
  end

  @doc "Every block that the biome names, also the liquids around submerged ones."
  def references(value), do: value |> places() |> Enum.flat_map(&Submerged.references/1)

  @doc false
  # What the biome puts into the world: blocks, and blocks in a liquid.
  def places(value), do: Enum.map(named_places(value), &elem(&1, 1))

  @doc false
  # The same, each with the setting that names it, for messages.
  def named_places(value) do
    sealed = value.rooms && value.rooms.sealed

    ground = for key <- [:surface, :soil, :rock, :water], do: {"#{key}:", Map.fetch!(value, key)}
    bands = for band <- value.bands, do: {"bands: from #{band.from}:", band.block}
    trail = {"rooms: sealed: trail:", sealed && sealed.trail}

    grown =
      named_features("features:", value.features) ++
        named_features("rooms: sealed: features:", (sealed && sealed.features) || [])

    cover =
      for {cover, i} <- Enum.with_index(value.cover, 1), do: {"cover: number #{i}:", cover.block}

    built =
      for {structure, i} <- Enum.with_index(value.structures, 1),
          place <- Structure.references(structure),
          do: {"structures: #{Schema.member(structure, i)}:", place}

    places = ground ++ bands ++ [trail] ++ grown ++ cover ++ built ++ grove_places(value.grove)
    Enum.reject(places, &is_nil(elem(&1, 1)))
  end

  defp grove_places(nil), do: []

  defp grove_places(grove),
    do: for({setting, block} <- Grove.named_places(grove), do: {"grove: #{setting}", block})

  @doc false
  def named_waterfalls(value), do: named_features("features:", value.features, [:waterfall])

  defp named_features(label, features, kinds \\ Feature.kinds()) do
    for {feature, i} <- Enum.with_index(features, 1),
        feature.kind in kinds,
        key <- [:block, :accent, :root, :branch],
        place = Map.fetch!(feature, key),
        do: {"#{label} #{Schema.member(feature, i)}: #{key}:", place}
  end

  @doc false
  def show(place), do: Schema.show(place)

  defp realm_problem(%{realm: nil}),
    do: "it belongs to no realm; set realm: to one of #{realms()}"

  defp realm_problem(%{realm: realm}) do
    unless realm in Realms.names(),
      do: "unknown realm #{inspect(realm)}; expected one of #{realms()}"
  end

  defp realms, do: Enum.map_join(Realms.names(), ", ", &inspect/1)

  defp ground_problem(%{realm: realm} = value) do
    blocks = %{surface: [:surface, :soil, :rock], underworld: [:rock]}
    needed = Map.get(blocks, realm, blocks.surface) ++ if(realm == :ocean, do: [:water], else: [])
    useless = [:surface, :soil, :rock, :water] -- needed
    useless = if realm == :surface, do: useless -- [:water], else: useless
    missing = Enum.find(needed, &(not Schema.ref?(Map.fetch!(value, &1))))
    extra = Enum.find(useless, &(Map.fetch!(value, &1) != nil))

    cond do
      missing -> "a biome of the realm #{inspect(realm)} needs a block for #{missing}:"
      extra -> "a biome of the realm #{inspect(realm)} has no use for #{extra}:"
      not (is_nil(value.water) or Schema.ref?(value.water)) -> "water: is not a block"
      true -> nil
    end
  end

  defp climate_problem(value) do
    cond do
      not climate?(value.climate) ->
        "climate: takes numbers from 0 to 1 for #{Enum.join(@axes, ", ")}"

      value.realm in [:underworld, :skies] and
          Enum.any?(@axes -- @own_axes, &(value.climate[&1] != 0.5)) ->
        "climate: of the realm #{inspect(value.realm)} has only temperature and humidity"

      not Schema.integer?(value.elevation_offset, -64, 64) ->
        "elevation_offset: takes whole numbers from -64 to 64"

      value.realm in [:underworld, :skies] and value.elevation_offset != 0 ->
        "elevation_offset: works only on the surface and in the ocean"

      true ->
        nil
    end
  end

  defp climate?(climate) when is_map(climate),
    do:
      Enum.sort(Map.keys(climate)) == Enum.sort(@axes) and
        Enum.all?(Map.values(climate), &Schema.number?(&1, 0, 1))

  defp climate?(_), do: false

  defp terrain_problem(value) do
    cond do
      value.realm != :surface and (value.mesas != nil or value.bands != []) ->
        "mesas: and bands: work only on the surface"

      not mesas?(value.mesas) ->
        "mesas: needs a field and a height from 1 to 500 above the sea"

      not bands?(value.bands) ->
        "bands: takes up to 32 blocks with increasing from: heights from -4096 to 4095"

      true ->
        nil
    end
  end

  defp mesas?(nil), do: true

  defp mesas?(%{field: %Field{} = field, height: height} = m) when map_size(m) == 2,
    do: Field.validate(field) == :ok and Schema.integer?(height, 1, 500)

  defp mesas?(_), do: false

  defp bands?(bands) when is_list(bands) and length(bands) <= 32 do
    Enum.all?(bands, &band?/1) and Enum.sort_by(bands, & &1.from) == bands and
      Enum.uniq_by(bands, & &1.from) == bands
  end

  defp bands?(_), do: false

  defp band?(%{from: y, block: block} = band) when map_size(band) == 2,
    do: Schema.integer?(y, -4096, 4095) and Schema.ref?(block)

  defp band?(_), do: false

  defp content_problem(value), do: features_problem(value) || settings_problem(value)

  defp features_problem(value) do
    if problem = Schema.list_problem(value.features, Feature, 8),
      do: "features: #{problem}",
      else: grove_problem(value) || realm_features_problem(value)
  end

  defp realm_features_problem(value) do
    cond do
      value.realm in [:ocean, :underworld] and Enum.any?(value.features, &(not is_nil(&1.root))) ->
        "only trees of the realms :surface and :skies can have a root and a branch"

      value.realm == :underworld and Enum.any?(value.features, &(&1.support_depth > 0)) ->
        "features of the realm :underworld cannot have a support_depth"

      value.realm != :skies and Enum.any?(value.features, &(&1.kind == :waterfall)) ->
        "a :waterfall falls from an island, so only biomes of the realm :skies can have one"

      true ->
        Enum.find_value(value.features, &kelp_problem(&1, value))
    end
  end

  defp kelp_problem(%Feature{kind: :kelp} = plant, biome) do
    unless biome.realm == :ocean and plant.block.liquid == biome.water and
             plant.accent.liquid == biome.water,
           do: "both blocks of :kelp must be submerged in the water of an ocean biome"
  end

  defp kelp_problem(_, _), do: nil

  defp grove_trees(value), do: Enum.filter(value.features, &(&1.kind in Feature.grove_kinds()))

  defp grove_problem(%{realm: realm, grove: grove} = value)
       when realm != :surface or is_nil(grove) do
    tree = List.first(grove_trees(value))

    cond do
      tree -> "#{inspect(tree.kind)} grows only in a biome of the realm :surface with a grove:"
      grove -> "grove: works only on the surface"
      true -> nil
    end
  end

  defp grove_problem(value) do
    trees = grove_trees(value)
    counts = Enum.frequencies_by(trees, & &1.kind)
    wrong = Enum.find(Feature.grove_kinds(), &(counts[&1] != 1))

    cond do
      problem = Grove.problem(value.grove) ->
        "grove: #{problem}"

      wrong ->
        "grove: needs exactly one feature of the kind #{inspect(wrong)}, " <>
          "but features: has #{counts[wrong] || 0}"

      other = Enum.find(trees, &(&1.spacing != hd(trees).spacing)) ->
        "grove: needs the same spacing: for all of its trees, but #{inspect(hd(trees).kind)} " <>
          "has #{hd(trees).spacing} and #{inspect(other.kind)} has #{other.spacing}"

      true ->
        nil
    end
  end

  defp structure_problem(value) do
    cond do
      problem = Schema.list_problem(value.structures, Structure, 6) ->
        "structures: #{problem}"

      value.realm not in [:surface, :ocean] and Enum.any?(value.structures, & &1.burial) ->
        "burial: works only on the surface and the sea floor"

      value.realm != :ocean and Enum.any?(value.structures, & &1.water_depth) ->
        "water_depth: works only in the realm :ocean"

      value.realm != :surface and Enum.any?(value.structures, &(&1.soil_cover > 0)) ->
        "soil_cover: works only on the surface"

      true ->
        nil
    end
  end

  defp settings_problem(value) do
    cond do
      problem = structure_problem(value) ->
        problem

      Weather.validate(value.weather) != :ok ->
        "weather: takes a %Wyram.WorldGen.Weather{}"

      Air.validate(value.air) != :ok ->
        "air: takes a %Wyram.WorldGen.Air{}"

      true ->
        nil
    end
  end

  defp cave_problem(%{realm: :underworld} = value) do
    cond do
      problem = value.rooms && Rooms.problem(value.rooms) ->
        "rooms: takes a valid %Wyram.WorldGen.Rooms{}, but #{problem}"

      not (is_list(value.cover) and length(value.cover) <= 4 and
               Enum.all?(value.cover, &(Cover.validate(&1) == :ok))) ->
        "cover: takes up to 4 valid %Wyram.WorldGen.Cover{}"

      true ->
        nil
    end
  end

  defp cave_problem(value) do
    cond do
      value.rooms != nil -> "rooms: works only in the realm :underworld"
      value.cover != [] -> "cover: works only in the realm :underworld"
      Enum.any?(value.features, & &1.hangs) -> "hangs: works only in the realm :underworld"
      Enum.any?(value.structures, & &1.hall) -> "hall: works only in the realm :underworld"
      true -> nil
    end
  end
end
