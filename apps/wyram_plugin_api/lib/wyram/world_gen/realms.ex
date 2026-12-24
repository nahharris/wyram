defmodule Wyram.WorldGen.Realms do
  @moduledoc """
  The heights of the four realms, counted from the sea level. Each biome belongs to one realm.

  Land reaches up to `highest_land` and the sea floor down to `deepest_sea`. `underworld`
  and `skies` are `{lowest, highest}`. The underworld lies below everything: at least 96
  blocks below the ground, so it starts deeper where the sea is deep. The skies hold
  islands. Heights may lie beyond the world, which then has less of that realm.
  """
  alias Wyram.WorldGen.Schema

  @names [:surface, :ocean, :underworld, :skies]
  @farthest 4096

  defstruct highest_land: 500,
            deepest_sea: -300,
            underworld: {-1000, -100},
            skies: {500, 1000}

  @type name :: :surface | :ocean | :underworld | :skies
  @type t :: %__MODULE__{}

  @doc "The realms, in the order in which their biomes are listed."
  @spec names() :: [name()]
  def names, do: @names

  def new!(attrs), do: Schema.new!(__MODULE__, attrs)
  def validate(value), do: Schema.result(problem(value) == nil)

  @doc false
  def problem(value) do
    cond do
      not Schema.complete?(value, __MODULE__) ->
        "fields are missing or unknown"

      not Schema.integer?(value.highest_land, 1, @farthest) ->
        "highest_land lies above the sea, from 1 to #{@farthest}"

      not Schema.integer?(value.deepest_sea, -@farthest, -1) ->
        "deepest_sea lies below the sea, from -#{@farthest} to -1"

      not range?(value.underworld, -@farthest, -1) ->
        "underworld is {lowest, highest}, both from -#{@farthest} to -1"

      not range?(value.skies, 1, @farthest) ->
        "skies is {lowest, highest}, both from 1 to #{@farthest}"

      true ->
        nil
    end
  end

  defp range?({low, high}, least, most),
    do: Schema.integer?(low, least, most) and Schema.integer?(high, low + 1, most)

  defp range?(_, _, _), do: false
end
