defmodule Wyram.WorldGen.Caverns do
  @moduledoc """
  The grid that the rooms of all underworld biomes lie on, see `Wyram.WorldGen.Rooms`.

  Each cell of the grid is `spacing` blocks wide and holds at most one room on each level. Levels
  are `level` blocks high and lie above each other, from the roof of the underworld down.

  Two by two cells form a group. Passages and ramps join only rooms of the same group, so there is
  always rock between two groups. `closed` is the chance that nothing joins two levels of a group.
  Without any rooms, the grid changes nothing and costs nothing.
  """
  alias Wyram.WorldGen.{Rooms, Schema}

  defstruct spacing: 192, level: 100, closed: 0.35, salt: 301

  @type t :: %__MODULE__{}

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(value), do: Schema.problem(value, __MODULE__, &checks/1)

  defp checks(_) do
    [
      Schema.whole(:spacing, 160, 256),
      Schema.whole(:level, 80, 128),
      Schema.number(:closed, 0, 1),
      Schema.salt()
    ]
  end

  @doc "The widest radius and the largest height of a room that this grid has space for."
  @spec largest_room(t()) :: {pos_integer(), pos_integer()}
  # The same as `widest_room` and `highest_room` in worldgen/caverns.rs.
  def largest_room(value), do: {trunc(value.spacing * 0.3 - 9), value.level - 40}

  @doc false
  def problem_with(nil, _rooms), do: "need caverns: %Wyram.WorldGen.Caverns{}"

  def problem_with(value, %Rooms{radius: {_, radius}, height: {_, height}}) do
    {widest, highest} = largest_room(value)

    if radius > widest or height > highest,
      do:
        "are too large for caverns:, which allows a radius of #{widest} and a height of #{highest}"
  end
end
