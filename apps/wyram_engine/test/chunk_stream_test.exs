defmodule Wyram.Engine.ChunkStreamTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.ChunkStream

  test "unloads are bounded batches for capable clients and preserve legacy messages" do
    keys = for y <- -12..19, do: {11, y, 0}
    packets = ChunkStream.forget_packets(keys, 1)
    assert Enum.map(packets, &length(&1.keys)) == [16, 16]
    assert Enum.all?(packets, &(&1.type == "forget_chunks"))
    assert Enum.flat_map(packets, & &1.keys) == Enum.map(keys, &Tuple.to_list/1)
    assert ChunkStream.forget_packets([], 1) == []

    assert ChunkStream.forget_packets([{11, -12, 0}], 0) == [
             %{type: "forget", key: [11, -12, 0]}
           ]
  end

  test "full columns keep a circle of radius eleven and excludes square corners" do
    keys = ChunkStream.keys({-3, -1, 5}, {-192, 319}, 11, :columns)
    assert length(keys) == 377 * 32
    assert hd(keys) == {-3, -1, 5}
    assert {8, -12, 5} in keys
    assert {-14, 19, 5} in keys
    refute {8, -1, 16} in keys
    assert Enum.all?(keys, fn {x, _, z} -> (x + 3) ** 2 + (z - 5) ** 2 <= 121 end)

    assert MapSet.new(keys) ==
             MapSet.new(ChunkStream.keys({-3, 18, 5}, {-192, 319}, 11, :columns))
  end

  test "radius eleven is the default and invalid radii safely fall back" do
    assert ChunkStream.view_radius("11") == 11

    for value <- [nil, "0", "12", "invalid", "11junk"] do
      assert ChunkStream.view_radius(value) == 11
    end

    assert ChunkStream.view_radius("4") == 4
  end

  test "full columns hold all 32 layers and nearest chunks are prioritized" do
    keys = ChunkStream.keys({0, -1, 0}, {-192, 319}, 2, :columns)
    assert length(keys) == 416
    assert hd(keys) == {0, -1, 0}
    assert Enum.any?(keys, &(elem(&1, 1) == -12))
    assert Enum.any?(keys, &(elem(&1, 1) == 19))
    refute Enum.any?(keys, &(elem(&1, 1) in [-13, 20]))
    assert MapSet.new(keys) == MapSet.new(ChunkStream.keys({0, 18, 0}, {-192, 319}, 2, :columns))
  end

  test "a ball holds the same number of chunks however high the world is" do
    # 5,575 whole-numbered points lie within 11 of a point.
    for bounds <- [{-192, 319}, {-1024, 1023}] do
      assert length(ChunkStream.keys({-3, 1, 5}, bounds, 11, :ball)) == 5_575
    end

    keys = ChunkStream.keys({-3, 1, 5}, {-192, 319}, 11, :ball)
    assert hd(keys) == {-3, 1, 5}
    for key <- [{8, 1, 5}, {-3, 12, 5}, {-3, -10, 5}, {-3, 1, -6}], do: assert(key in keys)
    for key <- [{8, 2, 5}, {-3, 13, 5}, {-3, -11, 5}, {5, 9, 5}], do: refute(key in keys)

    far = Enum.map(keys, fn {x, y, z} -> (x + 3) ** 2 + (y - 1) ** 2 + (z - 5) ** 2 end)
    assert far == Enum.sort(far)
    assert Enum.uniq(keys) == keys
  end

  test "a ball holds exactly the chunks within its radius that lie in the world" do
    # `verification/lean/Near.lean` proves the parts of this for all numbers.
    for radius <- 1..11, {cx, cy, cz} = center <- [{0, 0, 0}, {-7, 12, 40}], low <- [-12, 5] do
      expected =
        for x <- -13..13,
            y <- -13..13,
            z <- -13..13,
            x * x + y * y + z * z <= radius * radius,
            (cy + y) in low..19,
            do: {cx + x, cy + y, cz + z}

      keys = ChunkStream.keys(center, {low * 16, 19 * 16 + 15}, radius, :ball)
      assert Enum.sort(keys) == Enum.sort(expected)
    end
  end

  test "a ball ends at the ends of the world" do
    keys = ChunkStream.keys({0, 19, 0}, {-192, 319}, 2, :ball)
    # 33 points lie within 2 of a point, 10 of them above it.
    assert length(keys) == 23
    assert Enum.all?(keys, fn {_, y, _} -> y in 17..19 end)
    # Whoever flies far above the world has nothing near.
    assert ChunkStream.keys({0, 40, 0}, {-192, 319}, 11, :ball) == []
  end
end
