defmodule Wyram.WorldGen.Islands do
  @moduledoc """
  The islands of the skies: disconnected floating land with a coherent footprint and a shaped
  underside. They start at the lowest height of the skies, see `Wyram.WorldGen.Realms`, and
  take their blocks from the biomes of the skies. A world without such biomes has no islands.
  """
  alias Wyram.WorldGen.{Field, Schema}

  defstruct field: %Field{scale: 384.0, octaves: 3, salt: 97},
            thickness: 40,
            relief: 32,
            threshold: 0.62

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value) do
    Schema.result(
      Schema.complete?(value, __MODULE__) and Field.validate(value.field) == :ok and
        Schema.integer?(value.thickness, 4, 96) and
        Schema.integer?(value.relief, 0, 64) and Schema.number?(value.threshold, 0.5, 0.9)
    )
  end
end
