defmodule Wyram.WorldGen.Air do
  @moduledoc """
  The air of a biome, whatever its weather.

  `haze` is how thick the air always is: 1 is the usual clear air, 0 has none, and 20 hides
  what is some 50 blocks away. `color` tints the sky and the fog, so white changes nothing.
  Neighboring biomes and realms blend into each other. Air never changes the terrain.
  """
  alias Wyram.WorldGen.Schema

  defstruct haze: 1.0, color: {255, 255, 255}

  @type t :: %__MODULE__{}
  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value) do
    Schema.result(
      Schema.complete?(value, __MODULE__) and Schema.number?(value.haze, 0, 20) and
        color?(value.color)
    )
  end

  defp color?({r, g, b}), do: Enum.all?([r, g, b], &Schema.integer?(&1, 0, 255))
  defp color?(_), do: false
end
