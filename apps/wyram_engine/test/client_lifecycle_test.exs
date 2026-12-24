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

  test "the client changes its view distance within limits" do
    port = make_ref()
    old = ChunkStream.keys({0, 0, 0}, {0, 511}, 3)

    state =
      Map.merge(state(port), %{
        center: {0, 0, 0},
        bounds: {0, 511},
        view_radius: 3,
        sent: MapSet.new(old),
        loader: ChunkLoader.new(),
        stream_ref: nil,
        forget_protocol: 1,
        distant_protocol: 0
      })

    ask = fn near, rings ->
      packet = Jason.encode!(%{type: "view", near: near, rings: rings})
      {:noreply, state} = ClientPort.handle_info({port, {:data, packet}}, state)
      state
    end

    nearer = ask.(2, 0)
    assert nearer.view_radius == 2
    assert nearer.sent == MapSet.new(ChunkStream.keys({0, 0, 0}, {0, 511}, 2))
    assert length(ask.(4, 0).loader.pending) > length(old)

    for {near, rings} <- [{0, 1}, {12, 1}, {5, 9}, {2.5, 1}],
        do: assert(ask.(near, rings) == state)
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

    refute log =~ "warning"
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
