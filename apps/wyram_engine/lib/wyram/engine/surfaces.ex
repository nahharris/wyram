defmodule Wyram.Engine.Surfaces do
  @moduledoc "What bodies feel on each side of each block, by the block's handle."
  alias Wyram.Character.Touch
  alias Wyram.Plugin.Providers.Surface

  @type table :: %{pos_integer() => %{(Touch.side() | nil) => Touch.t()}}

  @doc "The touches of installed blocks, ready for the collision results."
  @spec table([map()], %{String.t() => pos_integer()}) :: table()
  def table(blocks, ids),
    do: Map.new(blocks, &{Map.fetch!(ids, &1.id), touches(&1.id, &1.descriptor[:surface])})

  defp touches(name, surface) do
    sides =
      Map.new(Surface.sides(), fn side ->
        felt = Map.new(surface || %{}, fn {field, sides} -> {field, Map.fetch!(sides, side)} end)
        {side, struct!(%Touch{block: name, side: side}, felt)}
      end)

    # A line that starts inside of a block meets none of its sides.
    Map.put(sides, nil, %Touch{block: name})
  end

  @doc "Turns what the native collision reports for one axis into a touch. Nothing stays nil."
  @spec touch({non_neg_integer(), Touch.side() | nil, float()} | nil, table()) :: Touch.t() | nil
  def touch(nil, _table), do: nil

  def touch({handle, side, area}, table) do
    case table do
      %{^handle => %{^side => touch}} -> %{touch | area: area}
      _ -> %Touch{side: side, area: area}
    end
  end
end
