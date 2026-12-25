defmodule Wyram.WorldGen.Clouds do
  @moduledoc """
  The heights of the three layers of clouds, counted from the sea level.

  `rain` is where the heavy clouds of rain and storms begin, and no rain falls above it.
  `scattered` clouds drift above them, and thin `veils` are the highest. A place's weather
  decides how much of each layer there is, see `Wyram.WorldGen.Weather`. Clouds never change
  the terrain, and their heights may lie beyond the world.
  """
  alias Wyram.WorldGen.Schema

  # Thick clouds need this much room, or they would reach into the next layer.
  @apart 64
  @highest 4096

  defstruct rain: 600, scattered: 750, veils: 950

  @type t :: %__MODULE__{}
  def new!(attrs), do: Schema.new!(__MODULE__, attrs)
  def validate(value), do: Schema.result(problem(value) == nil)

  @doc "The heights from the lowest layer to the highest one."
  @spec heights(t()) :: [pos_integer()]
  def heights(value), do: [value.rain, value.scattered, value.veils]

  @doc false
  def problem(value) do
    cond do
      not Schema.complete?(value, __MODULE__) ->
        "fields are missing or unknown"

      not Enum.all?(heights(value), &Schema.integer?(&1, 1, @highest)) ->
        "rain, scattered and veils are heights above the sea, from 1 to #{@highest}"

      value.scattered - value.rain < @apart or value.veils - value.scattered < @apart ->
        "scattered lies at least #{@apart} blocks above rain, and veils as far above scattered"

      true ->
        nil
    end
  end
end
