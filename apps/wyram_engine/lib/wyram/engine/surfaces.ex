defmodule Wyram.Engine.Surfaces do
  @moduledoc "What bodies feel on each side of each block, by the block's handle."
  alias Wyram.Character.Touch
  alias Wyram.Plugin.Providers.Surface

  @type table :: %{pos_integer() => %{(Touch.side() | nil) => Touch.t()}}

  @doc "The touches of installed blocks, ready for the collision results."
  @spec table([map()], %{String.t() => pos_integer()}) :: table()
  def table(blocks, ids),
    do:
      Map.new(
        blocks,
        &{Map.fetch!(ids, &1.id), touches(Map.get(&1, :submerged, &1.id), &1.descriptor)}
      )

  defp touches(name, descriptor) do
    surface = descriptor[:surface]
    connecting = match?(%{primitive: :connecting}, descriptor[:geometry])
    # A line that starts inside of a block meets none of its sides.
    Map.new([nil | Surface.sides()], fn side ->
      {side,
       struct!(
         %Touch{block: name, side: side, connecting: connecting},
         Surface.felt(surface, side)
       )}
    end)
  end

  @doc "The handles of the blocks that grappling hooks don't hold on to."
  @spec refusing_hooks(table()) :: [pos_integer()]
  def refusing_hooks(table), do: for({handle, %{nil => %{hooks: false}}} <- table, do: handle)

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
