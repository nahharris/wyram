defmodule Wyram.Engine.ChunkWireTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.{ChunkData, ChunkWire}

  test "bounded packets encode coordinates, revisions, packed bytes, single blocks and explicit empty replacement" do
    packed = :binary.copy(<<7>>, 8192)
    air = :binary.copy(<<0>>, 8192)
    empty = ChunkData.air()

    wire =
      ChunkWire.encode([
        {{-1, -12, 0}, %{revision: 18_446_744_073_709_551_615, data: packed}},
        {{0, 19, 0}, %{revision: 2, data: air}},
        {{4, -9, -7}, %{revision: 0, data: <<3, 1>>}},
        {{4, 19, -7}, %{revision: 0, data: empty}}
      ])
      |> IO.iodata_to_binary()

    assert <<"WYC2", 4::16, -1::signed-32, -12::signed-32, 0::signed-32,
             18_446_744_073_709_551_615::64, 8192::16, ^packed::binary-size(8192), 0::signed-32,
             19::signed-32, 0::signed-32, 2::64, 0::16, 4::signed-32, -9::signed-32,
             -7::signed-32, 0::64, 2::16, 3, 1, 4::signed-32, 19::signed-32, -7::signed-32, 0::64,
             0::16>> = wire

    assert byte_size(wire) == 6 + 4 * 22 + 8192 + 2

    assert_raise ArgumentError, fn ->
      ChunkWire.encode(List.duplicate({{0, 0, 0}, %{revision: 0, data: air}}, 17))
    end

    for data <- [<<1>>, <<1, 0, 0>>, binary_part(packed, 0, 8190)] do
      assert_raise ArgumentError, fn ->
        ChunkWire.encode([{{0, 0, 0}, %{revision: 0, data: data}}])
      end
    end
  end
end
