defmodule Wyram.Engine.TickClockTest do
  use ExUnit.Case, async: true
  alias Wyram.Engine.TickClock

  test "a late wake keeps the original schedule instead of drifting" do
    assert TickClock.next(1_000, 1_012, 20) == 1_020
  end

  test "a short stall is repaid with immediate ticks" do
    assert TickClock.next(1_000, 1_090, 20) == 1_020
  end

  test "a long stall drops its backlog instead of fast-forwarding the game" do
    assert TickClock.next(1_000, 5_000, 20) == 5_020
  end
end
