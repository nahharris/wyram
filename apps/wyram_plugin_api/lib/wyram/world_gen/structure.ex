defmodule Wyram.WorldGen.Structure do
  @moduledoc """
  A seeded landmark built from connected parts, up to 512 blocks across.

  Structures cross chunk and region borders and are identical in every generation
  order. Each one is turned to a random heading, sized within `scale`, and leans with the
  ground around it. Places steeper than `max_slope` (rise over distance) stay empty.
  Structures replace terrain and water, so an `offset` below the ground buries parts
  that can be dug out.

  The realm of the biome decides where they stand: on dry land, on the sea floor or on
  islands. In the underworld they lie level at any depth, inside the rock and its caves. A
  large structure may reach into the realm above or below.
  """
  alias Wyram.WorldGen.{Part, Schema}

  defstruct parts: [],
            spacing: 512,
            density: 0.5,
            scale: {1.0, 1.0},
            max_slope: 0.5,
            offset: 0,
            salt: 1

  @type t :: %__MODULE__{}

  @max_segments 1024
  @max_reach 256

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value) do
    Schema.result(
      Schema.complete?(value, __MODULE__) and valid_placement?(value) and
        valid_parts?(value.parts) and valid_size?(value)
    )
  end

  def references(value), do: Enum.map(value.parts, & &1.block)

  @doc "Every straight segment of the structure, in the order they are applied."
  @spec segments(t()) :: [Part.segment()]
  def segments(value), do: Enum.flat_map(value.parts, &Part.segments/1)

  @doc "Largest horizontal distance from the anchor, at the largest size."
  @spec reach(t()) :: float()
  def reach(%{scale: {_, largest}} = value) do
    value
    |> segments()
    |> Enum.flat_map(fn {from, to, {start, finish}, _} -> [{from, start}, {to, finish}] end)
    |> Enum.map(fn {{x, _, z}, radius} -> :math.sqrt(x * x + z * z) + radius end)
    |> Enum.max()
    |> Kernel.*(largest)
  end

  defp valid_placement?(value) do
    Schema.integer?(value.spacing, 64, 4096) and
      Schema.number?(value.density, 0, 1) and Schema.integer?(value.offset, -256, 256) and
      Schema.integer?(value.salt, 0, 4_294_967_295) and valid_scale?(value.scale) and
      Schema.number?(value.max_slope, 0, 1)
  end

  defp valid_scale?({low, high}),
    do: Schema.number?(low, 0.25, 2) and Schema.number?(high, low, 2)

  defp valid_scale?(_), do: false

  defp valid_parts?(parts),
    do:
      is_list(parts) and parts != [] and length(parts) <= @max_segments and
        Enum.all?(parts, &(Part.validate(&1) == :ok))

  # The spacing bound limits how many structures one chunk has to consider.
  defp valid_size?(value) do
    segments = segments(value)
    reach = reach(value)

    length(segments) <= @max_segments and reach <= min(@max_reach, value.spacing) and
      Enum.all?(segments, fn {from, to, _, _} -> inside?(from) and inside?(to) end)
  end

  defp inside?({x, y, z}), do: Enum.all?([x, y, z], &(abs(&1) <= 256))
end
