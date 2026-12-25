defmodule Wyram.WorldGen.Rooms do
  @moduledoc """
  Caves of an underworld biome that one can walk through: rooms, the passages and ramps between
  them, and ways down from the ground. They lie on the grid of `Wyram.WorldGen.Caverns`, and the
  biome in the middle of a cell decides about it.

  All chances lie between 0 and 1:

  - `density`: that a cell of the grid holds a room on a level.
  - `passages`: that two rooms beside each other in a group are joined.
  - `ramps`: that a ramp leads from a room up to the one above it.
  - `entrances`: that a chasm leads from the ground to the uppermost room of a cell. It starts as
    a ramp on dry land, open to the sky, and goes on as a cave where it gets deeper. Where no dry
    land lies above, there is none.

  `radius` and `height` give the least and the most, in blocks. Most rooms are a little smaller,
  because their walls and ceilings are uneven.

  `sealed: %Wyram.WorldGen.Sealed{}` closes some rooms for good, and lets a trail lead to them.
  Without it, only chance leaves a room closed.
  """
  alias Wyram.WorldGen.{Schema, Sealed}

  defstruct density: 0.7,
            radius: {16, 48},
            height: {14, 60},
            passages: 0.5,
            ramps: 0.4,
            entrances: 0.3,
            sealed: nil

  @type t :: %__MODULE__{}

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(value) do
    cond do
      not Schema.complete?(value, __MODULE__) ->
        "fields are missing or unknown"

      not Enum.all?(
        [value.density, value.passages, value.ramps, value.entrances],
        &Schema.number?(&1, 0, 1)
      ) ->
        "density:, passages:, ramps: and entrances: take numbers from 0 to 1"

      not (range?(value.radius, 8, 67) and range?(value.height, 6, 88)) ->
        "radius: and height: take the least and the most, up to 67 and 88 blocks"

      problem = value.sealed && Sealed.problem(value.sealed) ->
        "sealed: #{problem}"

      true ->
        nil
    end
  end

  defp range?({least, most}, low, high),
    do: Schema.integer?(least, low, high) and Schema.integer?(most, least, high)

  defp range?(_, _, _), do: false
end
