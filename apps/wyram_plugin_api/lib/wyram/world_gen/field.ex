defmodule Wyram.WorldGen.Field do
  @moduledoc "A deterministic, world-space coherent noise field. Scale is in blocks; salt separates random streams."
  alias Wyram.WorldGen.Schema
  defstruct scale: 256.0, octaves: 3, salt: 0
  @type t :: %__MODULE__{scale: number(), octaves: integer(), salt: non_neg_integer()}
  def new!(attrs), do: Schema.new!(__MODULE__, attrs)

  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(value, least \\ 16), do: Schema.problem(value, __MODULE__, &checks(&1, least))

  defp checks(_, least),
    do: [Schema.number(:scale, least, 8192), Schema.whole(:octaves, 1, 5), Schema.salt()]
end
