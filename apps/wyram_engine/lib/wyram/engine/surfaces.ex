defmodule Wyram.Engine.Surfaces do
  @moduledoc "What bodies feel on each side of each block, by the block's handle."
  alias Wyram.Character.Touch
  alias Wyram.Plugin.Providers.Surface

  @type table :: %{pos_integer() => %{(Touch.side() | nil) => Touch.t()}}

  @type passages :: %{
          fills: [{pos_integer(), pos_integer(), float()}],
          slowing: %{pos_integer() => float()}
        }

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

  @doc """
  The blocks that slow a body that passes through them. `fills` is what the native immersion reads: a
  body is in such a block as it is in a full cell of a liquid. Liquids themselves slow a body by their
  thickness, so they aren't here.
  """
  @spec passages([map()], %{String.t() => pos_integer()}) :: passages()
  def passages(blocks, ids) do
    slowing =
      for %{descriptor: %{collision: %{primitive: :none}} = descriptor} = block <- blocks,
          is_map_key(block, :submerged) or not is_map_key(descriptor, :liquid),
          %{slowing: slowing} when slowing > 0 <- [descriptor[:surface]],
          into: %{},
          do: {Map.fetch!(ids, block.id), slowing}

    %{fills: for({handle, _} <- slowing, do: {handle, handle, 1.0}), slowing: slowing}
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
