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

  test "every signed word survives in order, with the exact two ends and radii" do
    # Use different words in each field so even a symmetric swap in both
    # encoder and decoder cannot pass the independent wire comparison.
    for first <- -32_768..32_767//1024 do
      words = first..(first + 1023)

      spans =
        for i <- words do
          {{i / 128, -1.5, 2.0}, {0.25, 3.5, -4.0}, {0.0, 64.0}}
        end

      bytes =
        for i <- words, into: <<>> do
          <<i::signed-16, -192::signed-16, 256::16, 32::16, 448::16, -512::signed-16, 0::16,
            8192::16>>
        end

      run = %{block: nil, spans: bytes}
      assert Part.compact_spans(spans) === bytes
      assert :ok == Part.validate(run)
      assert Part.segments(run) === Part.segments(%{run | spans: spans})
    end
  end

  test "one inexact measurement keeps the entire run as a list" do
    plain = {{1.0, 2.0, 3.0}, {4.0, 5.0, 6.0}, {7.0, 8.0}}

    for value <- [256.0, -256.0078125, 1 / 256, 1, -0.0], field <- 0..7 do
      [x, y, z, a, b, c, r, s] =
        List.replace_at([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0], field, value)

      spans = [plain, {{x, y, z}, {a, b, c}, {r, s}}, plain]
      assert Part.compact_spans(spans) === spans
    end
  end

  test "a partial record cannot disappear from the end of an accepted choice" do
    for count <- [0, 1, 1023], tail <- 1..15 do
      run = %{block: nil, spans: :binary.copy(<<0>>, 16 * count + tail)}
      assert {:error, :invalid_worldgen} == Part.validate(run)
      assert {:error, :invalid_worldgen} == Structure.validate(%Structure{parts: [run]})
    end
  end

  defp expand(structure) do
    for parts <- Structure.choices(structure), do: Structure.segments(%{structure | parts: parts})
  end
end
