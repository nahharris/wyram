defmodule Wyram.Engine.PackedAddressTest do
  use ExUnit.Case, async: false

  alias Wyram.Engine.{ChunkData, PluginManager, World}

  test "edits across negative chunk seams reach the specified packed bytes" do
    prism = PluginManager.blocks()["test_addon:prism"]

    # Construct world positions from known chunks and offsets. Read the raw
    # snapshot so a shared addressing mistake in set_block/get_block cannot pass.
    for cx <- [-501, -500], cz <- [-501, -500], x <- [0, 1, 15], z <- [0, 7, 15] do
      y = 3
      offset = 2 * (256 * y + 16 * z + x)
      before = ChunkData.full(World.get_chunk(cx, 5, cz).data)
      refute binary_part(before, offset, 2) == <<prism::little-16>>
      assert {:ok, _} = World.set_block(16 * cx + x, 80 + y, 16 * cz + z, prism)
      # An edited chunk is always full, so these are the stored bytes.
      edited = World.get_chunk(cx, 5, cz).data
      assert binary_part(edited, offset, 2) == <<prism::little-16>>
    end
  end
end
