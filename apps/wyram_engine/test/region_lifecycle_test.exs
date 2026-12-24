defmodule Wyram.Engine.RegionLifecycleTest do
  use ExUnit.Case, async: false
  alias Wyram.Engine.{Paths, PluginManager, RegionSave, World}

  # Two checks: the first only notices that the region was used since the last one.
  defp check_idle(pid), do: for(_ <- 1..2, do: send(pid, :idle_check))

  test "an idle region unloads and its edits survive in the next owner" do
    prism = PluginManager.blocks()["test_addon:prism"]
    assert {:ok, revision} = World.set_block(8_000, 90, 8_000, prism)
    assert :ok = World.save()
    pid = World.region_pid(500, 500)
    monitor = Process.monitor(pid)
    check_idle(pid)
    assert_receive {:DOWN, ^monitor, :process, ^pid, :normal}, 5_000
    assert World.get_block(8_000, 90, 8_000) == prism
    assert World.get_chunk(500, 5, 500).revision == revision
    assert World.region_pid(500, 500) != pid
  end

  defp save_path(region),
    do: RegionSave.path(Path.join(Paths.data_dir(), "worlds/default"), region)

  test "edits are found from afar, whether or not their region is loaded" do
    prism = PluginManager.blocks()["test_addon:prism"]
    region = {170, 170}
    assert World.edited_chunks([region, {171, 170}]) == []
    assert Registry.lookup(Wyram.Engine.RegionRegistry, region) == []
    World.get_block(10_880, 90, 10_880)
    assert World.edited_chunks([region]) == []

    # Edits count at once, even before they are saved.
    {:ok, _} = World.set_block(10_880, 90, 10_880, prism)
    assert [{{680, 5, 680}, data}] = World.edited_chunks([region])
    pid = World.region_pid(680, 680)
    :ok = DynamicSupervisor.terminate_child(Wyram.Engine.RegionSupervisor, pid)
    assert World.edited_chunks([{171, 170}, region]) == [{{680, 5, 680}, data}]
    assert Registry.lookup(Wyram.Engine.RegionRegistry, region) == []
  end

  test "edits reach the disk in one background write soon after they are made" do
    prism = PluginManager.blocks()["test_addon:prism"]
    path = save_path({150, 150})
    for x <- 0..9, do: {:ok, _} = World.set_block(9_600 + x, 90, 9_600, prism)
    refute File.exists?(path)
    assert eventually(fn -> File.exists?(path) end)
    assert {:ok, %{chunks: chunks, clean: false}} = RegionSave.read(path)
    assert %{{600, 5, 600} => %{revision: 10}} = chunks
    assert map_size(chunks) == 1
  end

  test "a region that closes in order records that its liquids are settled" do
    prism = PluginManager.blocks()["test_addon:prism"]
    {:ok, _} = World.set_block(9_280, 90, 9_280, prism)
    assert :ok = World.save()
    assert {:ok, %{clean: false}} = RegionSave.read(save_path({145, 145}))
    pid = World.region_pid(580, 580)
    monitor = Process.monitor(pid)
    check_idle(pid)
    assert_receive {:DOWN, ^monitor, :process, ^pid, :normal}, 5_000
    assert {:ok, %{clean: true, pending: []}} = RegionSave.read(save_path({145, 145}))
  end

  test "liquid work that is waiting survives an orderly stop" do
    position = {155 * 64, 0, 155 * 64}
    due = System.monotonic_time(:millisecond) + 3_600_000
    World.schedule_liquids([position], due)
    pid = World.region_pid(620, 620)
    :ok = DynamicSupervisor.terminate_child(Wyram.Engine.RegionSupervisor, pid)

    assert {:ok, %{pending: [^position], clean: true}} =
             RegionSave.read(save_path({155, 155}))

    World.region_pid(620, 620)
    late = System.monotonic_time(:millisecond) + 60_000

    assert eventually(fn ->
             {found, _} = World.liquid_frontier({155, 155}, late, 64)
             position in found
           end)
  end

  test "a damaged region file is set aside and the region stays playable" do
    path = save_path({160, 160})
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, "damaged")

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        assert World.get_block(10_240, 0, 10_240) ==
                 PluginManager.blocks()["test_terrain:slate"]
      end)

    assert log =~ "r.160.160.bin"
    refute File.exists?(path)
    assert [name] = Enum.filter(File.ls!(Path.dirname(path)), &(&1 =~ "r.160.160.bin.damaged-"))
    kept = Path.join(Path.dirname(path), name)
    assert File.read!(kept) == "damaged"
  end

  defp eventually(check, attempts \\ 300) do
    cond do
      check.() ->
        true

      attempts == 0 ->
        false

      true ->
        Process.sleep(10)
        eventually(check, attempts - 1)
    end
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

  test "a region in use forgets chunks that nobody asked for, but never an edit" do
    prism = PluginManager.blocks()["test_addon:prism"]
    {x, z} = {580 * 16, 600 * 16}
    pid = World.region_pid(580, 600)
    kept = fn -> pid |> :sys.get_state() |> Map.fetch!(:chunks) |> Map.keys() |> Enum.sort() end
    World.get_chunks(for y <- 0..31, do: {580, y, 600})
    ground = World.get_block(x, 0, z)
    {:ok, revision} = World.set_block(x, 500, z, prism)
    assert length(kept.()) == 32

    # Everything was asked for since the last check.
    send(pid, :idle_check)
    assert length(kept.()) == 32
    World.get_block(x, 0, z)
    send(pid, :idle_check)
    assert kept.() == [{580, 0, 600}, {580, 31, 600}]
    World.get_block(x, 100, z)
    send(pid, :idle_check)
    assert kept.() == [{580, 6, 600}, {580, 31, 600}]

    # Whatever is asked for again is the same as before.
    assert World.get_block(x, 0, z) == ground
    assert World.get_block(x, 500, z) == prism
    assert World.get_chunk(580, 31, 600).revision == revision
    assert World.region_pid(580, 600) == pid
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
