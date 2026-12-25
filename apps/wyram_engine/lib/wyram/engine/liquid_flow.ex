defmodule Wyram.Engine.LiquidFlow do
  @moduledoc """
  Pure source-driven flow rules over a single immutable neighborhood.

  The rules use plain recursion and no protocols, so the proofs in
  `verification/lean/Liquid.lean` are about this very code.
  """

  @doc """
  Whether a block never flows: it is not air, and the table of liquids does not know it.
  `next/4` leaves such a block as it is, whatever lies around it. The catalog asks this of
  the blocks of every waterfall, with the same table.
  """
  def still?(id, table), do: id != 0 and is_nil(Map.get(table, id))

  @doc """
  Whether a step of the flow may turn one block into another. Only air and liquid that flows
  come and go. So the flow takes no source, no submerged block and no solid one, and makes
  none, even if its answer is about a place that has changed since.
  """
  def may_write?(old, new, table), do: flows?(old, table) and flows?(new, table)

  defp flows?(0, _table), do: true

  defp flows?(id, table) do
    liquid = Map.get(table, id)
    not is_nil(liquid) and liquid.level > 0
  end

  def next(id, above, sides, table) do
    current = Map.get(table, id)

    cond do
      current && current.level == 0 -> id
      id != 0 and is_nil(current) -> id
      true -> supplied(current, above, sides, table)
    end
  end

  defp supplied(current, above, sides, table) do
    top = Map.get(table, above)

    if top && same_liquid?(current, top) do
      last(top.variants)
    else
      case strongest(sides, current, table, nil) do
        nil -> 0
        {_level, _identity, id} -> id
      end
    end
  end

  # The strongest supply from the sides: the lowest level, then the order of the sources.
  defp strongest([], _current, _table, best), do: best

  defp strongest([{neighbor, below} | rest], current, table, best) do
    offer = side_supply(neighbor, below, current, table)
    strongest(rest, current, table, stronger(offer, best))
  end

  defp stronger(nil, best), do: best
  defp stronger(offer, nil), do: offer
  defp stronger(offer, best), do: min(offer, best)

  defp side_supply(neighbor, below, current, table) do
    side = Map.get(table, neighbor)

    if side && same_liquid?(current, side) && supported?(below, Map.get(table, below)),
      do: attenuate(side),
      else: nil
  end

  defp attenuate(side) do
    level = if side.falling, do: 1, else: side.level + 1

    if level <= side.max_level,
      do: {level, Map.get(side, :identity, side.source), at(side.variants, level)},
      else: nil
  end

  defp same_liquid?(nil, _), do: true
  defp same_liquid?(current, other), do: current.source == other.source
  defp supported?(0, _), do: false
  defp supported?(_, nil), do: true
  defp supported?(_, liquid), do: liquid.level == 0

  defp last([]), do: nil
  defp last([id]), do: id
  defp last([_ | rest]), do: last(rest)

  defp at([], _), do: nil
  defp at([id | _], 0), do: id
  defp at([_ | rest], index), do: at(rest, index - 1)
end
