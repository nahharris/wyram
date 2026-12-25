defmodule Wyram.WorldGen.Carver do
  @moduledoc """
  A bounded density carver, applied before surfaces and features. Kinds: caves or rift.

  `min_y` and `max_y` may lie beyond the world. The lowest layer of a world is never opened.
  """
  alias Wyram.WorldGen.{Field, Schema}

  defstruct kind: :caves,
            field: %Field{scale: 48.0, octaves: 2, salt: 71},
            threshold: 0.68,
            min_y: -1016,
            max_y: 176,
            surface_buffer: 8

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(value), do: Schema.problem(value, __MODULE__, &checks/1)

  defp checks(value) do
    [
      {:kind, &(&1 in [:caves, :rift]), ":caves or :rift"},
      {:field, &Field.problem/1},
      Schema.number(:threshold, 0.5, 0.95),
      Schema.whole(:min_y, -4096, 4095),
      {:max_y, &Schema.integer?(&1, value.min_y, 4095), "a whole number from min_y: to 4095"},
      Schema.whole(:surface_buffer, 0, 32)
    ]
  end
end
