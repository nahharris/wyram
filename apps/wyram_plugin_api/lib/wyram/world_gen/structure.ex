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
            hall: nil,
            offset: 0,
            salt: 1

  @type t :: %__MODULE__{}

  @max_segments 1024
  @max_reach 256

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  @doc false
  def problem(value) do
    cond do
      not Schema.complete?(value, __MODULE__) -> "fields are missing or unknown"
      not Schema.number?(value.wear, 0, 1) -> "wear must be a number from 0 to 1"
      value.hall != nil and Hall.validate(value.hall) != :ok -> "hall: #{hall_problem(value)}"
      validate(value) != :ok -> "invalid parts or placement"
      true -> nil
    end
  end

  defp hall_problem(%{hall: %Hall{} = hall}), do: Hall.problem(hall)
  defp hall_problem(_), do: "takes a %Wyram.WorldGen.Hall{} or nil"

  def validate(value) do
    Schema.result(
      Schema.complete?(value, __MODULE__) and valid_placement?(value) and
        is_list(value.alternatives) and length(value.alternatives) <= 15 and
        Enum.all?(choices(value), &(valid_parts?(&1) and valid_size?(value, &1)))
    )
  end

  def references(value), do: for(parts <- choices(value), part <- parts, do: part.block)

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

  defp valid_placement?(value) do
    valid_grid?(value) and Schema.integer?(value.offset, -256, 256) and
      Schema.integer?(value.salt, 0, 4_294_967_295) and valid_scale?(value.scale) and
      Schema.number?(value.max_slope, 0, 1) and is_boolean(value.follow_ground) and
      Schema.number?(value.wear, 0, 1) and
      (is_nil(value.hall) or Hall.validate(value.hall) == :ok)
  end

  defp valid_grid?(%{distance: nil} = value) do
    value.preference == 1 and (is_nil(value.spacing) or Schema.integer?(value.spacing, 64, 4096)) and
      (is_nil(value.density) or Schema.number?(value.density, 0, 1))
  end

  defp valid_grid?(value) do
    is_nil(value.spacing) and is_nil(value.density) and
      Schema.integer?(value.distance, 64, 4096) and Schema.number?(value.preference, 0, 1)
  end

  defp valid_scale?({low, high}),
    do: Schema.number?(low, 0.25, 2) and Schema.number?(high, low, 2)

  defp valid_scale?(_), do: false

  defp valid_parts?(parts),
    do:
      is_list(parts) and parts != [] and length(parts) <= @max_segments and
        Enum.sum_by(parts, &span_count/1) <= @max_segments and
        Enum.all?(parts, &(Part.validate(&1) == :ok))

  defp span_count(%{spans: spans}) when is_list(spans), do: length(spans)
  defp span_count(%{spans: bytes}) when is_binary(bytes), do: div(byte_size(bytes), 16)
  defp span_count(_), do: 1

  # The spacing bound limits how many structures one chunk has to consider.
  defp valid_size?(value, parts) do
    choice = %{value | parts: parts, alternatives: []}
    segments = segments(choice)
    reach = reach(choice)

    length(segments) <= @max_segments and reach <= min(@max_reach, elem(grid(value), 0)) and
      Enum.all?(segments, fn {from, to, _, _} -> inside?(from) and inside?(to) end)
  end

  defp inside?({x, y, z}), do: Enum.all?([x, y, z], &(abs(&1) <= 256))
end
