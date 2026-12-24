defmodule Wyram.WorldGen.Weather do
  @moduledoc """
  The weather of a biome. Every value lies between 0 and 1.

  `clouds` is the share of the sky they cover while it is dry, `rain` and `fog` are the
  shares of the time with rain and with fog, and `storms` is the share of the rain that
  comes with lightning. Neighboring biomes blend into each other. Weather never changes
  the terrain, and light is not part of the game's rules.
  """
  alias Wyram.WorldGen.Schema

  defstruct clouds: 0.35, rain: 0.2, storms: 0.3, fog: 0.15

  @type t :: %__MODULE__{}
  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value) do
    Schema.result(
      Schema.complete?(value, __MODULE__) and
        Enum.all?(
          [value.clouds, value.rain, value.storms, value.fog],
          &Schema.number?(&1, 0, 1)
        )
    )
  end
end
