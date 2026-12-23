defmodule Wyram.Engine.RegionLifecycleTest do
  use ExUnit.Case, async: false
  alias Wyram.Engine.{PluginManager, World}

  # Two checks: the first only notices that the region was used since the last one.
  defp check_idle(pid), do: for(_ <- 1..2, do: send(pid, :idle_check))

  test "an idle region unloads and its edits survive in the next owner" do
    prism = PluginManager.blocks()["test_addon:prism"]
    assert {:ok, revision} = World.set_block(8_000, 90, 8_000, prism)
    pid = World.region_pid(500, 500)
    monitor = Process.monitor(pid)
    check_idle(pid)
    assert_receive {:DOWN, ^monitor, :process, ^pid, :normal}
    assert World.get_block(8_000, 90, 8_000) == prism
    assert World.get_chunk(500, 5, 500).revision == revision
    assert World.region_pid(500, 500) != pid
  end

  test "only a region that unloaded cleanly reopens without rechecking its liquids" do
    pid = World.region_pid(580, 580)
    assert {_, false} = World.open_region({145, 145})
    monitor = Process.monitor(pid)
    check_idle(pid)
    assert_receive {:DOWN, ^monitor, :process, ^pid, :normal}
    assert {_, true} = World.open_region({145, 145})
    assert {_, false} = World.open_region({145, 145})
  end

  test "a region in use stays loaded" do
    pid = World.region_pid(520, 520)
    send(pid, :idle_check)
    World.get_block(520 * 16, 0, 520 * 16)
    send(pid, :idle_check)
    World.get_block(520 * 16, 0, 520 * 16)
    assert World.region_pid(520, 520) == pid
  end

  test "a region with scheduled liquid work stays loaded and reports when it is due" do
    position = {540 * 16, 0, 540 * 16}
    assert [{{135, 135}, 5_000}] = World.schedule_liquids([position], 5_000)
    pid = World.region_pid(540, 540)
    check_idle(pid)
    assert {[], 5_000} = World.liquid_frontier({135, 135}, 4_999, 8)
    assert World.region_pid(540, 540) == pid
    assert {[^position], nil} = World.liquid_frontier({135, 135}, 5_000, 8)
  end

  test "an operation that races with an unload reaches the next owner" do
    pid = World.region_pid(560, 560)
    monitor = Process.monitor(pid)
    :ok = :sys.suspend(pid)
    check_idle(pid)
    reader = Task.async(fn -> World.get_block(560 * 16, 0, 560 * 16) end)
    # The read is queued behind the unload before the owner is allowed to run.
    wait_for_queue(pid, 3)
    :ok = :sys.resume(pid)
    assert Task.await(reader) == PluginManager.blocks()["test_terrain:slate"]
    assert_receive {:DOWN, ^monitor, :process, ^pid, :normal}
  end

  defp wait_for_queue(pid, length) do
    if Process.info(pid, :message_queue_len) < {:message_queue_len, length} do
      Process.sleep(1)
      wait_for_queue(pid, length)
    end
  end
end
