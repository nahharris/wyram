defmodule Wyram.Engine.LiquidFlowTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.LiquidFlow

  # source=10, horizontal levels=11..13, falling=14; another liquid uses 20..24.
  defp table do
    for source <- [10, 20], level <- 0..4, into: %{} do
      {source + level,
       %{
         source: source,
         level: level,
         max_level: 3,
         flow_ms: 100,
         falling: level == 4,
         variants: [source, source + 1, source + 2, source + 3, source + 4]
       }}
    end
  end

  defp step(id, above, sides), do: LiquidFlow.next(id, above, sides, table())

  test "sources persist, falling takes priority, and different liquids never overwrite" do
    assert step(10, 0, []) == 10
    assert step(0, 10, [{20, 1}]) == 14
    assert step(20, 10, []) == 20
    assert step(1, 10, []) == 1
    assert step(21, 10, []) == 0
  end

  test "only supported liquid spreads sideways with diminishing strength" do
    assert step(0, 0, [{10, 1}]) == 11
    assert step(0, 0, [{11, 1}]) == 12
    assert step(0, 0, [{12, 1}]) == 13
    assert step(0, 0, [{13, 1}]) == 0
    assert step(0, 0, [{10, 0}]) == 0
    assert step(0, 0, [{14, 1}]) == 11
    assert step(0, 0, [{14, 14}]) == 0
  end

  test "flow drains without supply and equal-strength ties use persistent source order" do
    assert step(11, 0, []) == 0
    assert step(14, 0, []) == 0
    assert step(11, 0, [{11, 1}]) == 12
    assert step(0, 0, [{20, 1}, {10, 1}]) == step(0, 0, [{10, 1}, {20, 1}])
    assert step(11, 0, [{20, 1}]) == 0
  end

  test "a block that is no liquid stays as it is and gives nothing to the cells around it" do
    # 1 stands for the water of an island: it looks like water, but it is not in the table.
    for above <- [0, 1, 10, 14],
        side <- [0, 1, 10, 11, 14],
        do: assert(step(1, above, [{side, 1}, {side, 0}]) == 1)

    assert step(0, 1, [{1, 1}, {1, 0}]) == 0
    assert step(11, 1, [{1, 1}]) == 0
  end

  # What `Liquid.stays` and `Liquid.quiet` prove for all blocks, tried here for a few.
  test "a still block never changes, and no liquid comes from nothing" do
    ids = [0, 1, 2, 10, 11, 13, 14, 20, 24]
    still = Enum.filter(ids, &LiquidFlow.still?(&1, table()))
    assert still == [1, 2]

    for id <- still, above <- ids, side <- ids, below <- ids do
      assert step(id, above, [{side, below}, {above, side}, {below, above}]) == id
    end

    for id <- [0 | still], above <- still, side <- [0 | still], below <- ids do
      assert step(id, above, [{side, below}, {above, below}, {side, id}, {0, below}]) == id
    end
  end
end
