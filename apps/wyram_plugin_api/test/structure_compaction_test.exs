defmodule Wyram.StructureCompactionTest do
  use ExUnit.Case, async: true
  alias Wyram.Block.Ref
  alias Wyram.WorldGen.{Part, Structure}

  test "every choice keeps its ordered segments across openings and repeated materials" do
    blocks = [nil, Ref.new!("game", "bone"), Ref.new!("game", "stone")]

    for a <- blocks, b <- blocks, c <- blocks, d <- blocks, e <- blocks do
      parts = [
        %Part{block: a, from: {2, 0, 0}, mirror: true},
        %Part{block: b, radius: {1, 0}, via: {1, 2, 3}, to: {3, 4, 5}},
        %Part{block: c, repeat: 3, step: {1, 0, 0}},
        %{block: d, spans: [{{5, 2, 1}, {4, 1, 0}, {0.5, 2}}, {{0, 1, 2}, {1, 2, 3}, {2, 0}}]},
        %Part{block: e, radius: 0.75}
      ]

      source = Structure.new!(%{parts: parts, alternatives: [Enum.reverse(parts), [hd(parts)]]})
      packed = Structure.compact(source)
      assert :ok == Structure.validate(packed)
      assert expand(packed) === expand(source)
      assert expand(Structure.compact(packed)) === expand(source)
      assert length(packed.parts) == length(Enum.chunk_by(parts, & &1.block))
    end
  end

  defp expand(structure) do
    for parts <- Structure.choices(structure), do: Structure.segments(%{structure | parts: parts})
  end
end
