defmodule Wyram.WorldGen.Structure do
  @moduledoc """
  A seeded landmark built from connected parts, up to 512 blocks across.

  Structures cross chunk and region borders and are identical in every generation
  order. Each one is turned to a random heading, sized within `scale`, and leans with the
  ground around it. Places steeper than `max_slope` (rise over distance) stay empty.
  Structures replace terrain and water, so an `offset` below the ground buries parts
  that can be dug out.

  Set `distance` for the typical distance to the nearest neighbor. Biomes sharing
  that distance and salt in a realm compete for one location. A smaller `preference`
  gives strays. Each anchor picks between `parts` and the lists in `alternatives`.

  Set `wear` from 0 to 1 to pit the surface and break off thin ends. At zero
  every part keeps its shape. Openings stay open at every setting.

  The realm of the biome decides where they stand: on dry land or on the sea floor, where
  `follow_ground` lays every joint on the ground below it. Water stays where a structure on
  the sea floor leaves room, so give it whole blocks, or blocks in the water with
  `Wyram.Block.Submerged`.

  On land and the seabed, `burial: {chance, cover}` lets rising ground overtake
  the structure. Joints follow falling ground but stay at most as high as the
  bed at the center. At the chosen fraction of sites, sink the highest solid
  part under another `cover` blocks of that bed. Caves and sharp drops can
  expose the result. Requires `follow_ground`. On the seabed `water_depth`
  limits the depth of the water at the center to an inclusive range.

  On the surface, `soil_cover` from 0 (none) to 1 (continuous) lets soil collect
  in patches on the highest exposed parts. Set `sprout` to a block for low
  plants. Each column uses the local biome's settings for the same salt.

  On islands a structure stands only where the island certainly reaches below all of its
  parts, at every heading and size. So only structures much smaller than an island stand
  there, and none hangs over the edge. `follow_ground` lays them on the meadow.

  In the underworld they lie level at any depth, inside the rock and its caves. Set `hall`
  to a `Wyram.WorldGen.Hall` to keep the rock below them whole and to choose how often a
  cave opens around them. A large structure may reach into the realm above or below.

  Distances count for each realm on its own.
  """
  alias Wyram.WorldGen.{Hall, Part, Schema}

  defstruct parts: [],
            alternatives: [],
            distance: nil,
            preference: 1.0,
            spacing: nil,
            density: nil,
            scale: {1.0, 1.0},
            wear: 0.0,
            max_slope: 0.5,
            follow_ground: false,
            burial: nil,
            water_depth: nil,
            soil_cover: 0.0,
            sprout: nil,
            hall: nil,
            offset: 0,
            salt: 1

  @type t :: %__MODULE__{}

  @max_segments 1024
  @max_reach 256

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(value), do: Schema.problem(value, __MODULE__, &checks/1)

  defp checks(value) do
    grid_checks(value) ++
      [
        Schema.whole(:offset, -256, 256),
        Schema.salt(),
        {:scale, &scale?/1, "{least, most} from 0.25 to 2"},
        Schema.number(:max_slope, 0, 1),
        {:follow_ground, &is_boolean/1, "true or false"},
        {:burial, &burial_problem(&1, value.follow_ground)},
        {:water_depth, &depth?/1, "nil or {least, most} from 1 to 4096 blocks"},
        Schema.number(:soil_cover, 0, 1),
        {:sprout, &(is_nil(&1) or (value.soil_cover > 0 and Schema.ref?(&1))),
         "nil or a block with positive soil_cover"},
        Schema.number(:wear, 0, 1),
        Schema.optional(:hall, Hall),
        {:parts, &parts_problem(value, &1)},
        {:alternatives, &alternatives_problem(value, &1)}
      ]
  end

  def references(value) do
    blocks = for parts <- choices(value), part <- parts, do: part.block
    if value.sprout, do: [value.sprout | blocks], else: blocks
  end

  def choices(value), do: [value.parts | value.alternatives]

  # A large builder can emit thousands of segments with the same block.
  # Keep consecutive runs together after validation and reference resolution.
  # Never sort by material: a later part may reopen or refill an earlier cut.
  @doc false
  def compact(value) do
    [first | rest] =
      for parts <- choices(value) do
        parts
        |> Enum.chunk_by(& &1.block)
        |> Enum.map(&compact_run/1)
      end

    %{value | parts: first, alternatives: rest}
  end

  defp compact_run([one]), do: one

  defp compact_run([first | _] = run) do
    spans = for part <- run, {a, b, r, _} <- Part.segments(part), do: {a, b, r}
    %{block: first.block, spans: Part.compact_spans(spans)}
  end

  # The nearest of the surrounding occupied cells is about 70% of a cell away.
  def grid(%{distance: nil} = value), do: {value.spacing || 512, value.density || 0.5, false}
  def grid(value), do: {round(value.distance * 1.4), value.preference, true}

  @doc "Every straight segment of the structure, in the order they are applied."
  @spec segments(t()) :: [Part.segment()]
  def segments(value), do: Enum.flat_map(value.parts, &Part.segments/1)

  @doc "Largest horizontal distance from the anchor, at the largest size."
  @spec reach(t()) :: float()
  def reach(%{scale: {_, largest}} = value) do
    value
    |> choices()
    |> Enum.flat_map(&Enum.flat_map(&1, fn part -> Part.segments(part) end))
    |> Enum.flat_map(fn {from, to, {start, finish}, _} -> [{from, start}, {to, finish}] end)
    |> Enum.map(fn {{x, _, z}, radius} -> :math.sqrt(x * x + z * z) + radius end)
    |> Enum.max()
    |> Kernel.*(largest)
  end

  # Without a distance, the spacing and the density of the grid count.
  defp grid_checks(%{distance: nil}) do
    [
      {:preference, &(&1 == 1), "1 without a distance:"},
      {:spacing, &(is_nil(&1) or Schema.integer?(&1, 64, 4096)),
       "nil or a whole number from 64 to 4096"},
      {:density, &(is_nil(&1) or Schema.number?(&1, 0, 1)), "nil or a number from 0 to 1"}
    ]
  end

  defp grid_checks(_) do
    [
      {:spacing, &is_nil/1, "nil beside a distance:"},
      {:density, &is_nil/1, "nil beside a distance:"},
      Schema.whole(:distance, 64, 4096),
      Schema.number(:preference, 0, 1)
    ]
  end

  defp scale?({low, high}), do: Schema.number?(low, 0.25, 2) and Schema.number?(high, low, 2)
  defp scale?(_), do: false

  defp burial_problem(nil, _), do: nil
  defp burial_problem(_, false), do: "requires follow_ground: true"

  defp burial_problem({chance, cover}, true) do
    unless Schema.number?(chance, 0, 1) and Schema.integer?(cover, 1, 256),
      do: "takes a chance from 0 to 1 and 1 to 256 whole blocks of cover"
  end

  defp burial_problem(_, _), do: "takes nil or {chance, cover}"

  defp depth?(nil), do: true
  defp depth?({low, high}), do: Schema.integer?(low, 1, 4096) and Schema.integer?(high, low, 4096)
  defp depth?(_), do: false

  defp alternatives_problem(value, lists) when is_list(lists) and length(lists) <= 15 do
    lists
    |> Enum.with_index(1)
    |> Enum.find_value(fn {parts, number} ->
      problem = parts_problem(value, parts)
      problem && "number #{number}: #{problem}"
    end)
  end

  defp alternatives_problem(_, _), do: "takes up to 15 lists of parts"

  defp parts_problem(_, []), do: "has no parts"

  defp parts_problem(value, parts) do
    if is_list(parts) and Enum.sum_by(parts, &span_count/1) > @max_segments,
      do: "has too many parts, as at most #{@max_segments} segments are allowed",
      else:
        Schema.list_problem(parts, Part, @max_segments) ||
          size_problem(%{value | parts: parts, alternatives: []})
  end

  defp span_count(%{spans: spans}) when is_list(spans), do: length(spans)
  defp span_count(%{spans: bytes}) when is_binary(bytes), do: div(byte_size(bytes), 16)
  defp span_count(_), do: 1

  # The spacing bound limits how many structures one chunk has to consider.
  defp size_problem(value) do
    segments = segments(value)
    reach = reach(value)
    most = min(@max_reach, elem(grid(value), 0))

    cond do
      length(segments) > @max_segments ->
        "make #{length(segments)} segments with their bends, copies and repeats, but at most " <>
          "#{@max_segments} are allowed"

      reach > most ->
        "reach #{ceil(reach)} blocks from the middle at the largest scale:, but at most " <>
          "#{most} are allowed"

      not Enum.all?(segments, fn {from, to, _, _} -> inside?(from) and inside?(to) end) ->
        "lie partly more than 256 blocks from the middle"

      true ->
        nil
    end
  end

  defp inside?({x, y, z}), do: Enum.all?([x, y, z], &(abs(&1) <= 256))
end
