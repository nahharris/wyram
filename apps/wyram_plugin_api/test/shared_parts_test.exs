defmodule Wyram.SharedPartsTest do
  use ExUnit.Case, async: true
  alias Wyram.Block.Ref
  alias Wyram.Plugin.SharedParts
  alias Wyram.WorldGen.{Part, Structure}

  defp skeleton(seed) do
    for i <- 1..200, do: %Part{block: Ref.new!("game", "bone"), to: {i, seed, 0}, radius: 1.5}
  end

  defp remains(preference) do
    Structure.new!(%{
      parts: skeleton(1),
      alternatives: [skeleton(2), skeleton(1)],
      distance: 600,
      preference: preference
    })
  end

  # The same lists of parts lie in every biome that the remains belong to, in the world
  # that lists the biomes, in the game, and in each copy that the interface keeps.
  defp artifact(structures \\ &remains/1) do
    biomes =
      for {id, preference} <- [desert: 1.0, woods: 0.15, depths: 1.0, sea: 0.1] do
        %{id: id, structures: [structures.(preference)], tuple: {1, [structures.(preference)]}}
      end

    content = Enum.map(biomes, &%{kind: :biome, data: &1}) ++ [%{kind: :worldgen, data: biomes}]
    game = %{worldgen: %{biomes: biomes}}

    %{
      magic: :wyram_plugin_catalog,
      catalog: %{content: content, game: game},
      interface: %{compiled_content: content, compiled_game: game}
    }
  end

  defp bytes(term), do: byte_size(:erlang.term_to_binary(term, [:deterministic]))

  test "packing stores each list of parts once, and unpacking gives back the same artifact" do
    artifact = artifact()
    packed = SharedParts.pack(artifact)

    # Check every reference directly. The size of the rest of the catalog
    # also includes placement settings repeated in each biome and interface.
    first = {"wyram:shared", 0}
    second = {"wyram:shared", 1}

    references =
      artifact(fn preference ->
        %{remains(preference) | parts: first, alternatives: [second, first]}
      end)

    assert packed.shared === [skeleton(1), skeleton(2)]
    assert Map.delete(packed, :shared) === references
    assert bytes(packed) * 20 < bytes(artifact)
    assert {:ok, unpacked} = SharedParts.unpack(packed)
    assert unpacked === artifact
    assert SharedParts.pack(unpacked) === packed
  end

  test "an artifact without structures stays as it is" do
    artifact = artifact(fn _ -> :none end)
    assert SharedParts.pack(artifact) === artifact
    assert SharedParts.unpack(artifact) === {:ok, artifact}
  end

  test "parts that look like a reference survive" do
    odd = fn preference -> %{remains(preference) | parts: {"wyram:shared", 7}} end
    artifact = artifact(odd)
    assert {:ok, unpacked} = artifact |> SharedParts.pack() |> SharedParts.unpack()
    assert unpacked === artifact
  end

  test "references to parts that are not there are refused" do
    packed = SharedParts.pack(artifact())

    for shared <- [[], [hd(packed.shared)], :none, Map.new([{0, 1}])] do
      assert {:error, :invalid_shared_parts} = SharedParts.unpack(%{packed | shared: shared})
    end
  end

  test "an artifact that would grow beyond the limit is refused before it is built" do
    spans = :binary.copy(<<1>>, 16_000)
    large = for _ <- 1..4_000, do: %{block: nil, spans: spans}
    structure = %{remains(1.0) | parts: {"wyram:shared", 0}, alternatives: []}
    copies = for _ <- 1..3, do: structure
    packed = %{magic: :wyram_plugin_catalog, catalog: %{content: copies}, shared: [large]}

    assert {:error, :shared_parts_too_large} = SharedParts.unpack(packed)
    assert {:ok, _} = SharedParts.unpack(%{packed | catalog: %{content: [structure]}})
  end
end
