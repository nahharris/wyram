defmodule Wyram.Engine.Submerged do
  @moduledoc """
  Blocks that share their place with a liquid.

  One place holds one block number. So `Wyram.Engine.BlockRegistry` gives every block that
  leaves room in its place one more state for each liquid, named as in
  `Wyram.Block.Submerged`. For liquids that state is the source of the liquid, and for bodies
  it is the block.

  Only a source stays around a block. A block that is put into flowing liquid takes the whole
  place. Otherwise taking it out again would leave a source where there was none.

  `put/3` uses no protocols, like `Wyram.Engine.LiquidFlow`, so that it can be proven.
  """

  @doc """
  What a place holds after an edit puts `id` where `old` was, by the table of liquids. An `id`
  of 0 takes out what is there: a submerged block leaves its liquid behind.
  """
  @spec put(non_neg_integer(), non_neg_integer(), map()) :: non_neg_integer()
  def put(id, old, liquids) do
    liquid = Map.get(liquids, old)

    cond do
      is_nil(liquid) -> id
      liquid.level != 0 -> id
      id == 0 -> left(old, liquid.source)
      true -> kept(id, Map.get(Map.get(liquids, liquid.source).submerged, id))
    end
  end

  @doc "The handle of every submerged block, with that of the liquid around it."
  @spec liquids(map()) :: [{pos_integer(), pos_integer()}]
  def liquids(liquids) do
    for {source, %{submerged: held}} <- liquids,
        submerged <- Map.values(held),
        do: {submerged, source}
  end

  defp left(source, source), do: 0
  defp left(_submerged, source), do: source

  defp kept(id, nil), do: id
  defp kept(_id, submerged), do: submerged
end
