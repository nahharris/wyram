defmodule Wyram.Engine.ClientStreamTest do
  use ExUnit.Case, async: false
  alias Wyram.Engine.{ChunkLoader, ClientPort, Sky, World}

  test "the player passes time and chooses the weather within limits" do
    port = make_ref()
    state = %{port: port, player: %{x: 1.5, y: 70.0, z: -2.5}}

    ask = fn packet ->
      data = {:data, Jason.encode!(packet)}
      assert {:noreply, ^state} = ClientPort.handle_info({port, data}, state)
      Sky.at({0, 0, 0})
    end

    :ok = Sky.set_hour(6)
    assert_in_delta ask.(%{type: "pass_time", hours: 3}).hour, 9.0, 0.1
    assert ask.(%{type: "set_weather", weather: "storm"}).weather == "storm"

    for bad <- [
          %{type: "pass_time", hours: -3},
          %{type: "pass_time", hours: "3"},
          %{type: "set_weather", weather: "frogs"},
          %{type: "set_weather", weather: 3}
        ] do
      assert %{weather: "storm", hour: hour} = ask.(bad)
      assert_in_delta hour, 9.0, 0.1
    end

    :ok = Sky.set_weather("changing")
  end

  test "the sky is sent every second until the client is gone" do
    assert {:noreply, _} = ClientPort.handle_info(:sky, %{port: make_ref(), player: nil})
    assert_receive :sky, 2_000
    assert {:noreply, _} = ClientPort.handle_info(:sky, %{port: nil, player: nil})
    refute_receive :sky, 1_100
  end

  test "the actual client coordinator answers while its region owner is suspended" do
    region = World.region_pid(400, 400)
    original = :sys.get_state(ClientPort)
    :ok = :sys.suspend(region)
    ref = make_ref()

    :sys.replace_state(ClientPort, fn state ->
      %{
        state
        | port: make_ref(),
          stream_ref: ref,
          loader: ChunkLoader.new() |> ChunkLoader.reset([{400, 0, 400}])
      }
    end)

    try do
      send(ClientPort, {:stream_batch, ref})
      caller = Task.async(fn -> ClientPort.snapshot() end)
      assert %{connected: true} = Task.await(caller, 1_000)
      assert map_size(:sys.get_state(ClientPort).loader.tasks) == 1
    after
      :sys.replace_state(ClientPort, fn state ->
        ChunkLoader.cancel(state.loader)
        original
      end)

      :sys.resume(region)
    end
  end
end
