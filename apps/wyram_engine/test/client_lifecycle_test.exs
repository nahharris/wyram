defmodule Wyram.Engine.ClientLifecycleTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureLog
  alias Wyram.Engine.{ChunkLoader, ChunkStream, ClientPort, DistantTerrain}

  defp state(port) do
    %{
      port: port,
      sent: MapSet.new(),
      center: {0, 0},
      distant: DistantTerrain.new(11, 0),
      player: nil,
      exit_status: nil,
      exit_waiters: []
    }
  end

  # A connected client in the middle of a world, with every chunk sent.
  defp playing(port, shape, near) do
    keys = ChunkStream.keys({0, 16, 0}, {0, 511}, near, shape)

    Map.merge(state(port), %{
      center: {0, 16, 0},
      bounds: {0, 511},
      shape: shape,
      view_radius: near,
      sent: MapSet.new(keys),
      loader: %ChunkLoader{wanted: MapSet.new(keys), revisions: Map.new(keys, &{&1, 0})},
      stream_ref: nil,
      forget_protocol: 1,
      distant_protocol: 0
    })
  end

  defp ask(state, near, rings, extra \\ %{}) do
    packet = Jason.encode!(Map.merge(%{type: "view", near: near, rings: rings}, extra))
    {:noreply, state} = ClientPort.handle_info({state.port, {:data, packet}}, state)
    state
  end

  test "the view packet fits every loaded radius and detail distance to the shared limits" do
    table = Path.expand("../../../test/fixtures/rings.json", __DIR__)
    state = %{playing(make_ref(), :ball, 2) | center: nil}

    for [detail, least, most] <- table |> File.read!() |> Jason.decode!(),
        near <- 2..min(16, detail)//1,
        wish <- 0..5 do
      extra = if near == detail, do: %{}, else: %{detail: detail}
      view = ask(state, near, wish, extra)
      assert view.view_radius == near
      count = min(max(wish, least), most)
      plan = view.distant.rings
      assert length(plan) == count + if(near < detail, do: 1, else: 0)
      assert hd(plan) == if(near < detail, do: {1, 0, detail}, else: {2, 0, detail * 2})
      assert elem(List.last(plan), 2) == detail * 2 ** count
    end
  end

  test "detail changes only the tile plan and missing detail restores the old view" do
    state = playing(make_ref(), :ball, 3)
    for value <- [2, 45, 3.5, nil, "22"], do: assert(ask(state, 3, 3, %{detail: value}) == state)
    old = ask(state, 3, 3)
    assert ask(state, 3, 3, %{detail: 3}).distant.rings == old.distant.rings
    wide = ask(state, 3, 5, %{detail: 22})
    assert wide.sent == old.sent

    assert wide.distant.rings == [
             {1, 0, 22},
             {2, 0, 44},
             {4, 44, 88},
             {8, 88, 176},
             {16, 176, 352}
           ]

    assert ask(wide, 3, 3).distant.rings == old.distant.rings
  end

  test "the client changes its view distance within limits" do
    for shape <- [:ball, :columns] do
      state = playing(make_ref(), shape, 5)
      nearer = ask(state, 2, 4)
      assert nearer.view_radius == 2
      assert nearer.sent == MapSet.new(ChunkStream.keys(state.center, state.bounds, 4, shape))
      assert nearer.loader.pending == []
      assert ask(nearer, 4, 4).loader.pending == []

      assert ask(nearer, 5, 4).loader.pending ==
               ChunkStream.keys(state.center, state.bounds, 5, shape) --
                 MapSet.to_list(nearer.sent)

      for {near, rings} <- [{0, 1}, {17, 1}, {5, 6}, {5, 9}, {2.5, 1}],
          do: assert(ask(state, near, rings) == state)
    end
  end

  test "distant terrain is always on in generated worlds, and never in others" do
    rings = fn state -> length(state.distant.rings) end
    state = playing(make_ref(), :ball, 3)
    assert List.last(ask(state, 11, 5).distant.rings) == {32, 176, 352}
    widest = ask(state, 16, 5)
    assert widest.view_radius == 16
    assert List.last(widest.distant.rings) == {16, 128, 256}
    assert {16, 16, 0} in widest.loader.pending
    refute {16, 16, 1} in widest.loader.pending
    assert rings.(ask(state, 11, 0)) == 1
    assert rings.(ask(state, 11, 3)) == 3
    assert rings.(ask(state, 2, 1)) == 4
    assert rings.(ask(playing(make_ref(), :columns, 3), 11, 3)) == 0
  end

  test "normal close releases waiters without warning and retains status for late callers" do
    port = make_ref()
    tag = make_ref()
    assert {:noreply, waiting} = ClientPort.handle_call(:await_exit, {self(), tag}, state(port))

    log =
      capture_log(fn ->
        assert {:noreply, closed} = ClientPort.handle_info({port, {:exit_status, 0}}, waiting)
        assert_receive {^tag, {:ok, 0}}

        assert {:reply, {:ok, 0}, ^closed} =
                 ClientPort.handle_call(:await_exit, {self(), make_ref()}, closed)

        assert closed.port == nil
        assert closed.exit_waiters == []
      end)

    # Other tests log at the same time, so ask only for the message of the client.
    refute log =~ "Native client exited"
  end

  test "failed close retains the native failure status" do
    port = make_ref()

    capture_log(fn ->
      assert {:noreply, closed} = ClientPort.handle_info({port, {:exit_status, 7}}, state(port))

      assert {:reply, {:ok, 7}, ^closed} =
               ClientPort.handle_call(:await_exit, {self(), make_ref()}, closed)
    end)
  end

  test "headless startup cannot wait forever for a nonexistent client" do
    missing = state(nil)

    assert {:reply, {:error, :client_unavailable}, ^missing} =
             ClientPort.handle_call(:await_exit, {self(), make_ref()}, missing)
  end
end
