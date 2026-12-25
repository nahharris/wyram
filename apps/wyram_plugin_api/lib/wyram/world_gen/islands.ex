defmodule Wyram.WorldGen.Islands do
  @moduledoc """
  The islands of the skies: floating land with a meadow on top and bare rock that hangs below
  it. They take their blocks from the biomes of the skies. A world without such biomes has no
  islands.

  Each island lies in one of the `layers`, given as `{lowest, highest}` heights above the sea
  level. No block of an island lies outside its layer, so the heights between two layers stay
  free, for example for clouds. Without `layers`, all of the skies are one layer, see
  `Wyram.WorldGen.Realms`.

  | Field | Default | Meaning |
  | --- | --- | --- |
  | `field` | scale 384 | the scale is the distance between the largest islands, which are up to two thirds of it wide. Smaller ones lie in groups between them |
  | `layers` | `nil` | up to 8 layers, from the lowest to the highest, each at least 8 blocks tall |
  | `thickness` | 40 | how far the rock of the largest islands hangs below the meadow. Smaller islands are thinner |
  | `relief` | 8 | how far the hills of a meadow rise and fall |
  | `threshold` | 0.62 | how much of the sky stays empty: 0.5 gives many islands, 0.9 few |

  Larger islands have a pond, and the bed of a brook that leads to their edge. Both stay dry
  unless a biome puts a `:waterfall` there, see `Wyram.WorldGen.Feature`.
  """
  alias Wyram.WorldGen.{Field, Schema}

  defstruct field: %Field{scale: 384.0, octaves: 3, salt: 97},
            layers: nil,
            thickness: 40,
            relief: 8,
            threshold: 0.62

  @type t :: %__MODULE__{}
  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(value), do: Schema.problem(value, __MODULE__, &checks/1)

  defp checks(_) do
    [
      {:field, &Field.problem(&1, 64)},
      {:layers, &layers?/1,
       "nil or up to 8 {lowest, highest} from the lowest layer up, each at least 8 blocks tall, " <>
         "above the one before it and from -4096 to 4095"},
      Schema.whole(:thickness, 4, 96),
      Schema.whole(:relief, 0, 64),
      Schema.number(:threshold, 0.5, 0.9)
    ]
  end

  defp layers?(nil), do: true

  defp layers?(layers) when is_list(layers) and layers != [] and length(layers) <= 8 do
    Enum.all?(layers, &layer?/1) and
      layers |> Enum.zip(tl(layers)) |> Enum.all?(fn {{_, top}, {bottom, _}} -> top < bottom end)
  end

  defp layers?(_), do: false

  defp layer?({low, high}),
    do: Schema.integer?(low, -4096, 4095) and Schema.integer?(high, low + 8, 4095)

  defp layer?(_), do: false
end
