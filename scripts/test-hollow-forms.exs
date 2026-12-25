# Ordinary implementation checks on both the installed catalog and the raw
# game builder. The proof audit runs each obligation independently.
defmodule HollowForms do
  alias Wyram.WorldGen.Structure

  def check(tree) do
    shaft(tree)
    gates(tree)
    arms(tree)
  end

  defp forms(tree) do
    for parts <- Structure.choices(tree), do: Structure.segments(%{tree | parts: parts})
  end

  def shaft(tree) do
    {small, large} = tree.scale
    true = tree.scale == {1.68, 2.0}
    true = tree.follow_ground and tree.offset == 0
    true = forms(tree) === forms(Structure.compact(tree))

    for form <- forms(tree) do
      {{+0.0, bottom, +0.0}, {+0.0, top, +0.0}, {radius, radius}, nil} = List.last(form)
      true = bottom * small <= -26 and radius * small >= 11.75

      # In shipped terrain a joint can be up to 290 blocks above dry
      # ground. Test the two ends of both linear height bounds (own radius
      # and half a distant cell diagonal). The cut must be last.
      for {{_, a, _}, {_, b, _}, {r, s}, block} <- form, block != nil, scale <- [small, large] do
        high = max(a, b) * scale + max(max(r, s) * scale, 11.32)
        true = high <= 151 * scale / 2
        if top * scale <= 290 + high + 1, do: raise("shaft ends below possible wood")
      end
    end
  end

  def gates(tree) do
    for form <- forms(tree) do
      cuts = form |> Enum.reverse() |> Enum.take_while(&(elem(&1, 3) == nil))

      for sign <- [-1, 1], x <- [15, 24, 33] do
        at = sign * x / 2
        gate = {{at, -12.0, 0.0}, {at, 4.0, 0.0}, {4.5, 4.0}, nil}
        unless gate in cuts, do: raise("missing clear gate at #{sign * x}")
      end

      # Past 37 along either path a solid is behind, beside or above
      # the dwarf. Include the half diagonal of any touched voxel.
      for {{x, y, z}, {u, v, w}, {r, s}, block} <- form, block != nil do
        margin = max(r, s) + 1
        behind = max(abs(x), abs(u)) + margin < 18.5
        beside = min(z, w) > margin or max(z, w) < -margin
        above = min(y, v) - max(r, s) >= 5

        unless behind or beside or above,
          do: raise("wood across the approach: #{inspect({x, y, z, u, v, w})}")
      end
    end
  end

  def arms(tree) do
    counts =
      for form <- forms(tree) do
        Enum.count(form, fn {_, _, {a, _}, block} ->
          a >= 2 and
            (block == Wyram.Blocks.Wood or
               match?(%Wyram.Block.Ref{plugin_id: "wyram", local_id: "wood"}, block))
        end)
      end

    unless counts == [0, 0, 0, 1, 0], do: raise("wrong surviving arms: #{inspect(counts)}")
  end
end
