defmodule Wyram.Engine.ChunkDataTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.{ChunkData, Native}

  test "a single block reads and writes like a chunk full of it" do
    full = ChunkData.full(<<44, 1>>)
    assert full == :binary.copy(<<300::little-16>>, 4096)
    assert ChunkData.full(full) == full
    places = [{0, 0, 0}, {15, 15, 15}, {3, 9, 12}]

    for data <- [<<44, 1>>, full] do
      assert {:ok, 300} = Native.read_block(data, 15, 0, 7)
      assert {:error, _} = Native.read_block(data, 16, 0, 0)
      assert {:ok, [300, 300, 300]} = Native.read_blocks(data, places)
      assert {:ok, positions} = Native.liquid_positions(data, [300])
      assert length(positions) == 4096
      assert {:ok, []} = Native.liquid_positions(data, [1])
      assert {:ok, edited} = Native.write_block(data, 3, 9, 12, 7)
      assert byte_size(edited) == 8192
      assert {:ok, [300, 300, 7]} = Native.read_blocks(edited, places)
      assert {:ok, ^edited} = Native.compare_write_blocks(data, [{3, 9, 12, 300, 7}])
      assert {:error, _} = Native.compare_write_blocks(data, [{3, 9, 12, 1, 7}])
    end
  end

  test "bodies stand on a single block and fall through single air" do
    chunks = [{{0, -1, 0}, <<1, 0>>}, {{0, 0, 0}, ChunkData.air()}]
    query = {{8.0, 0.5, 8.0}, {1.0, -2.0, 0.0}, 0.3, 1.8}
    assert {:ok, [result]} = Native.sweep_bodies(chunks, [query])
    assert {{9.0, y, 8.0}, {false, true, false}, false, {nil, %{side: :top}, nil}} = result
    assert_in_delta y, 0.0, 1.0e-6
  end

  test "data that ends within a byte is refused" do
    for bits <- [15, 65_535] do
      assert_raise ArgumentError, fn -> ChunkData.full(<<0::size(bits)>>) end
    end
  end

  test "data of any other size is refused" do
    for data <- [<<>>, <<1>>, <<1, 0, 0>>, :binary.copy(<<0>>, 8191)] do
      assert_raise ArgumentError, ~r/#{byte_size(data)} bytes/, fn -> ChunkData.full(data) end
      assert {:error, _} = Native.read_block(data, 0, 0, 0)
      assert {:error, _} = Native.write_block(data, 0, 0, 0, 1)
      assert {:error, _} = Native.liquid_positions(data, [1])
      assert {:error, _} = Native.sweep_bodies([{{0, 0, 0}, data}], [])
    end
  end
end
