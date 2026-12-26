# Ordinary implementation checks on both the installed catalog and the raw
# game builder. The proof audit runs each obligation independently.
defmodule HollowForms do
  alias Wyram.WorldGen.Structure

  # The species of each form, in the order of the choices.
  @hollow ~w(archwood broadmast wellheart wellheart archwood)
  @living ~w(archwood wellheart broadmast)
  # Any living trunk counts as an arm, also one of a wood that does not belong here.
  @logs ~w(archwood_log wellheart_log broadmast_log mantle_oak_log wood)

  def check(tree) do
    shaft(tree)
    gates(tree)
    arms(tree)
    species(tree)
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
      # and half a ring-four cell diagonal). The cut must be last.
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
        Enum.count(form, fn {_, _, {a, _}, block} -> a >= 2 and name(block) in @logs end)
      end

    unless counts == [0, 0, 0, 1, 0], do: raise("wrong surviving arms: #{inspect(counts)}")
  end

  # A hollow tree is one species throughout, whatever grows on it. Only the
  # form with a surviving arm has living wood, and that is of the same species.
  def species(tree) do
    for {form, {kind, number}} <- Enum.zip(forms(tree), Enum.with_index(@hollow, 1)) do
      alive = if number == 4, do: ~w(#{kind}_log #{kind}_branch #{kind}_leaves), else: []
      oak = ~w(mantle_oak_log mantle_oak_root mantle_oak_branch mantle_oak_leaves)

      expect(
        form,
        ["weathered_" <> kind, kind <> "_root", "forest_loam_grass"] ++ alive ++ oak,
        number
      )

      # The arm is as thick as before, and no sapling comes near it.
      for {_, _, {a, _}, block} <- form, a >= 2 and name(block) in @logs do
        true = name(block) == kind <> "_log"
      end
    end

    true = length(forms(tree)) == length(@hollow)
  end

  @doc "Each form of the living trees is one species, down to its root tips."
  def living(tree) do
    for {form, {kind, number}} <- Enum.zip(forms(tree), Enum.with_index(@living, 1)) do
      expect(form, for(part <- ~w(log root branch leaves), do: "#{kind}_#{part}"), number)
    end

    true = length(forms(tree)) == length(@living)
  end

  defp expect(form, names, number) do
    found = for {_, _, _, block} <- form, block != nil, uniq: true, do: name(block)

    unless Enum.sort(found) == Enum.sort(names),
      do: raise("form #{number} is made of #{inspect(found)} instead of #{inspect(names)}")
  end

  # The installed catalog holds references. The raw builder holds modules, which
  # the proof audit does not even load.
  defp name(nil), do: nil
  defp name(%{local_id: id}), do: id
  defp name(module), do: module |> Module.split() |> List.last() |> Macro.underscore()
end
