defmodule Wyram.Engine.LiquidScheduleTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.LiquidSimulation

  test "due regions run on the next step however many others are waiting" do
    waiting = Map.new(1..5_000, &{{&1, 0}, 10_000})
    active = Map.merge(waiting, %{{9_000, 0} => 95, {9_001, 0} => 100})
    assert LiquidSimulation.select(active, 100, 8) == [{9_000, 0}, {9_001, 0}]
  end

  test "a busy step is bounded and serves the longest waiting regions first" do
    active = Map.new(1..20, &{{&1, 0}, 100 - &1})
    assert LiquidSimulation.select(active, 100, 3) == [{20, 0}, {19, 0}, {18, 0}]
  end
end
