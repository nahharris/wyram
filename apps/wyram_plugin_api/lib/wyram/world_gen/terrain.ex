defmodule Wyram.WorldGen.Terrain do
  @moduledoc "Local relief, erosion valleys and buildable shelves. Strengths range from zero to one; dimensions are blocks."
  alias Wyram.WorldGen.Schema

  defstruct roughness: 12.0,
            valley_depth: 20.0,
            plains_strength: 0.8,
            shelf_height: 8,
            shelf_strength: 0.65

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(value), do: Schema.problem(value, __MODULE__, &checks/1)

  defp checks(_) do
    [
      Schema.number(:roughness, 0, 32),
      Schema.number(:valley_depth, 0, 64),
      Schema.number(:plains_strength, 0, 1),
      Schema.whole(:shelf_height, 2, 16),
      Schema.number(:shelf_strength, 0, 1)
    ]
  end
end
