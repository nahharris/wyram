defmodule Wyram.Engine.ControlTest do
  use ExUnit.Case, async: false

  alias Wyram.Character.Definition
  alias Wyram.Engine.{Characters, ClientPort, Control, Paths, PluginManager, World}

  test "a delayed GPU sample belongs only to its issuing frame" do
    ep = connect_session()
    path = Path.join(Paths.data_dir(), "frame-test.jsonl")
    previous = System.get_env("WYRAM_CLIENT_METRICS")

    on_exit(fn ->
      if previous,
        do: System.put_env("WYRAM_CLIENT_METRICS", previous),
        else: System.delete_env("WYRAM_CLIENT_METRICS")
    end)

    System.put_env("WYRAM_CLIENT_METRICS", path)
    receipt = %{frame_id: 1, render_ms: 4, status: "ready"}

    rows = [
      %{frame_id: 1, timing: "pending"},
      %{frame_id: 2, timing: "skipped", timing_results: [receipt], gpu_render_ms: 4}
    ]

    File.write!(path, [Enum.map(rows, &[Jason.encode!(&1), "\n"]), ~s({"frame_id":3)])
    assert %{"gpu" => %{"render_ms" => 4}} = request(ep, %{op: "frame", frame_id: 1})

    assert %{"gpu" => %{"render_ms" => nil, "status" => "skipped"}, "frame" => row} =
             request(ep, %{op: "frame"})

    refute Map.has_key?(row, "gpu_render_ms")
    assert %{"error" => "frame_unavailable"} = request(ep, %{op: "frame", frame_id: 3})
  end

  test "profile samples account for a delayed mailbox and the supervised worker exit" do
    ep = connect_session()
    assert %{"ok" => false} = request(ep, %{op: "profile", owner: "arbitrary"})
    assert %{"ok" => false} = request(ep, %{op: "profile", duration_ms: 50_000})

    result = request(ep, %{op: "profile", owner: "workload", duration_ms: 180})
    assert result["ok"]
    assert result["mailbox_us"] >= 20_000
    assert result["elapsed_us"] == Enum.sum(Map.values(result["sampled_us"]))
    assert result["sampled_us"]["waiting"] > 0
    assert Enum.any?(result["samples"], &(&1["messages"] > 0))
    assert Enum.any?(result["supervision"], &(&1["event"] == "down"))
    assert result["gc"]["completed"] >= 1
    assert result["gc"]["omitted"] == 0

    for event <- result["gc"]["events"] do
      assert event["time_us"] in result["time_us"]..(result["time_us"] + result["elapsed_us"])
    end

    assert result["limitations"] != []
    assert request(ep, %{op: "profile", owner: "characters"})["mailbox_us"] >= 0
  end

  test "a persisted revision has a region owner, a rejected player edit has only a rule" do
    ep = connect_session(64)
    rejected = request(ep, %{op: "player_edit", x: 10_000, y: 50, z: 0, block: 0})
    assert rejected["error"] == "out_of_reach"
    assert %{"events" => []} = request(ep, %{op: "trace", kind: "region_edit"})
    accepted = request(ep, %{op: "set_block", x: -17, y: 80, z: 3, block: "test_addon:prism"})
    assert accepted["ok"]
    assert :ok = World.save()
    report = request(ep, %{op: "edit", event: accepted["event"]})
    assert report["revision"] == accepted["revision"]
    assert report["chunk"] == [-2, 5, 0]
    assert report["owner"] != nil
    assert report["persistence"] == "saved"
    assert report["presentation"] == "unavailable"
    assert request(ep, %{op: "edit", event: rejected["event"]})["rule"] == "out_of_reach"
  end

  test "a session advertises only available operations and never its token" do
    endpoint = connect_session()
    result = request(endpoint, %{"op" => "session"})
    assert %{"ok" => true, "mode" => "headless", "build" => "test", "operations" => ops} = result
    assert "inspect" in ops
    refute "teleport" in ops
    assert result["plugins"]["test_terrain"] == "0.1.0"
    refute Jason.encode!(result) =~ endpoint["token"]
    assert %{"error" => "invalid_request"} = request(endpoint, %{"op" => "made_up"})
  end

  defp connect_session(capacity \\ 4) do
    directory = Path.join(Paths.data_dir(), "session-test")
    File.mkdir_p!(directory)
    start_supervised!({Control, directory: directory, port: 0, capacity: capacity})
    directory |> Path.join("control.json") |> File.read!() |> Jason.decode!()
  end

  defp jumper(height) do
    floor = Wyram.TestTerrain.build(fn {_, y, _} -> if y < 0, do: :stone end)
    player = %{Definition.player() | position: {0.5, height, 0.5}}

    owner =
      start_supervised!(
        {Characters,
         name: nil, tick: false, definitions: [player], collision: floor, publish: fn _ -> :ok end}
      )

    Characters.connect(owner)

    tick = fn ->
      send(owner, :tick)
      Characters.snapshot(owner)
    end

    input = %{
      "epoch" => 0,
      "sequence" => 1,
      "jump_request" => 1,
      "jump" => false,
      "forward" => 0.0,
      "right" => 0.0,
      "yaw" => 0.0,
      "pitch" => 0.0,
      "running" => false
    }

    {owner, tick, input}
  end

  test "one short jump identifies the consumed input and its authoritative snapshot" do
    ep = connect_session(16)
    {owner, tick, input} = jumper(0.0)
    assert tick.().grounded
    Characters.input(input, owner)
    jump = tick.()
    refute jump.grounded
    Characters.input(input, owner)
    tick.()
    %{"events" => events} = request(ep, %{"op" => "trace"})

    assert [
             %{
               "id" => cause,
               "press" => 1,
               "epoch" => 0,
               "input" => 1,
               "snapshot" => sequence,
               "outcome" => "takeoff"
             }
           ] = Enum.filter(events, &(&1["kind"] == "jump"))

    assert sequence == jump.sequence
    assert Enum.any?(events, &(&1["kind"] == "rejected_input"))
    refute Enum.any?(events, &(&1["kind"] == "present"))

    # Simulate the wire receipts of a client that skipped one snapshot. The
    # old epoch, an older snapshot and a duplicate cannot claim another frame.
    for {epoch, snapshot, frame} <- [
          {1, sequence, 1},
          {0, sequence - 1, 2},
          {0, sequence + 1, 3},
          {0, sequence + 1, 4}
        ] do
      packet = %{type: "input", epoch: epoch, jump_frame: [cause, snapshot, frame]}
      send(ClientPort, {nil, {:data, Jason.encode!(packet)}})
    end

    ClientPort.snapshot()

    assert %{
             "events" => [
               %{"id" => ^cause},
               %{"kind" => "present", "cause" => ^cause, "frame" => 3, "coalesced" => true}
             ]
           } =
             request(ep, %{"op" => "trace", "cause" => cause})

    # The cue lasts several ticks. A second press in mid-air does not launch again.
    Characters.input(%{input | "sequence" => 2, "jump_request" => 2}, owner)
    tick.()

    for _ <- 1..8, do: tick.()

    assert %{"events" => [%{"outcome" => "rejected"}]} =
             request(ep, %{"op" => "trace", "kind" => "jump_result"})

    assert %{"events" => [%{"outcome" => "takeoff"}, %{"outcome" => "buffered"}]} =
             request(ep, %{"op" => "trace", "kind" => "jump"})
  end

  test "a coalesced press before landing marks the later takeoff, never the waiting frame" do
    ep = connect_session(16)
    {owner, tick, input} = jumper(0.04)
    Characters.input(input, owner)
    Characters.input(%{input | "sequence" => 2}, owner)
    waiting = tick.()
    refute waiting.grounded

    assert %{"events" => [%{"input" => 1, "replaced_by" => 2}]} =
             request(ep, %{"op" => "trace", "kind" => "coalesced_input"})

    assert %{"events" => [%{"id" => cause, "input" => 2, "outcome" => "buffered"}]} =
             request(ep, %{"op" => "trace", "kind" => "jump"})

    for _ <- 1..5, do: tick.()

    assert %{"events" => [_, %{"id" => decision, "outcome" => "takeoff", "snapshot" => seq}]} =
             request(ep, %{"op" => "trace", "cause" => cause})

    assert seq > waiting.sequence

    for marker <- [cause, decision] do
      packet = %{type: "input", epoch: 0, jump_frame: [marker, seq, 7]}
      send(ClientPort, {nil, {:data, Jason.encode!(packet)}})
    end

    ClientPort.snapshot()

    assert %{"events" => [_, _, %{"kind" => "present", "snapshot" => ^seq}]} =
             request(ep, %{"op" => "trace", "cause" => cause})
  end

  test "a stalled control reader does not block the character owner or grow history" do
    ep = connect_session()
    {:ok, stalled} = :gen_tcp.connect({127, 0, 0, 1}, ep["port"], [:binary, active: false])
    :ok = :gen_tcp.send(stalled, ~s({"op":"trace"))
    for i <- 1..1000, do: Characters.input(%{"sequence" => i, "epoch" => -1})
    assert Characters.snapshot()
    :gen_tcp.close(stalled)

    assert %{"lost" => 996, "cursor" => 1000, "events" => events} =
             request(ep, %{"op" => "trace"})

    assert Enum.map(events, & &1["input"]) == [997, 998, 999, 1000]
  end

  test "bounded history reports loss and limits detail to a chosen operation" do
    ep = connect_session()
    assert %{"ok" => true} = request(ep, %{"op" => "capture", "focus" => "set_sky"})

    for i <- 1..6 do
      assert %{"ok" => true} =
               request(ep, %{"op" => "set_sky", "hour" => i, "extra" => "private"})
    end

    assert %{"cursor" => 6, "lost" => 2, "events" => events} = request(ep, %{"op" => "trace"})
    assert Enum.map(events, & &1["id"]) == [3, 4, 5, 6]
    assert List.last(events)["detail"] == %{"hour" => 6}

    assert %{"events" => [%{"id" => 6}], "lost" => 0} =
             request(ep, %{"op" => "trace", "after" => 5})

    assert %{"ok" => false} = request(ep, %{"op" => "trace", "after" => -1})
    assert %{"ok" => true} = request(ep, %{"op" => "capture", "focus" => "off"})
    request(ep, %{"op" => "set_sky", "hour" => 7})
    assert %{"events" => [event]} = request(ep, %{"op" => "trace", "after" => 6})
    refute Map.has_key?(event, "detail")
  end

  test "interventions retain initiator, outcome and order without untrusted request data" do
    ep = connect_session()
    command = %{"op" => "set_sky", "actor" => "builder", "hour" => 9}
    assert %{"ok" => true, "event" => first} = request(ep, command)
    assert %{"ok" => false, "event" => second} = request(ep, %{command | "hour" => -1})
    assert second > first
    assert %{"error" => "unauthorized"} = request(ep, Map.put(command, "token", "no"))

    assert %{
             "events" => [
               %{
                 "id" => ^first,
                 "kind" => "intervention",
                 "actor" => "builder",
                 "op" => "set_sky",
                 "ok" => true
               },
               %{"id" => ^second, "ok" => false, "error" => _}
             ]
           } = trace = request(ep, %{"op" => "trace"})

    refute Jason.encode!(trace) =~ ep["token"]

    assert %{"error" => "invalid_actor", "event" => rejected} =
             request(ep, %{command | "actor" => 42})

    assert %{"events" => [%{"actor" => "invalid", "ok" => false}]} =
             request(ep, %{"op" => "trace", "cause" => rejected})

    request(ep, %{command | "actor" => ep["token"]})
    refute Jason.encode!(request(ep, %{"op" => "trace"})) =~ ep["token"]
  end

  test "a hit from a script needs a valid hit and a creature to take it" do
    ep = connect_session()
    hit = %{op: "hit", creature: "nobody", part: "head", kind: "cut", harm: 0.2, push: [0, 2, 6]}
    assert %{"error" => "unknown_creature"} = request(ep, hit)

    for wrong <- [
          %{part: "tail"},
          %{kind: "magic"},
          %{harm: -1},
          %{speed: 3},
          %{push: [1, 2]},
          %{push: "up"}
        ] do
      assert %{"error" => "invalid_request"} = request(ep, Map.merge(hit, wrong))
    end
  end

  test "loopback control authenticates commands and inspects blocks by name" do
    directory = Path.join(Paths.data_dir(), "control-test")
    File.mkdir_p!(directory)
    pid = start_supervised!({Control, directory: directory, port: 0})
    endpoint = directory |> Path.join("control.json") |> File.read!() |> Jason.decode!()

    assert %{"ok" => true, "plugins" => plugins, "client_connected" => false} =
             request(endpoint, %{"op" => "status"})

    assert plugins == %{"test_terrain" => "0.1.0", "test_addon" => "0.1.0"}

    assert %{"ok" => false, "error" => "unauthorized"} =
             request(endpoint, %{"op" => "status", "token" => "wrong"})

    id = PluginManager.blocks()["test_addon:prism"]

    assert %{"ok" => true} =
             request(endpoint, %{
               "op" => "set_block",
               "x" => 8,
               "y" => 80,
               "z" => 8,
               "block" => "test_addon:prism"
             })

    assert World.get_block(8, 80, 8) == id

    assert %{"ok" => true, "blocks" => blocks} =
             request(endpoint, %{"op" => "inspect", "at" => [8, 80, 8], "radius" => 1})

    assert Enum.any?(blocks, fn block ->
             block == %{"x" => 8, "y" => 80, "z" => 8, "id" => id, "name" => "test_addon:prism"}
           end)

    send(
      ClientPort,
      {nil,
       {:data, Jason.encode!(%{type: "player", x: 8.5, y: 80.5, z: 8.5, yaw: 1.0, pitch: 0.0})}}
    )

    assert ClientPort.snapshot().player == nil

    assert %{"ok" => false, "error" => "no_player"} =
             request(endpoint, %{"op" => "inspect", "radius" => 0})

    assert %{"ok" => false, "error" => "invalid_request"} =
             request(endpoint, %{"op" => "inspect", "at" => [8, 80, 8], "radius" => 10})

    assert %{"ok" => false, "error" => "client_unavailable"} =
             request(endpoint, %{"op" => "teleport", "x" => 0, "y" => 80, "z" => 0})

    assert %{"ok" => true} = request(endpoint, %{"op" => "set_sky", "hour" => 18.5})
    assert %{"ok" => true} = request(endpoint, %{"op" => "set_sky", "weather" => "rain"})

    assert %{"sky" => %{"weather" => "rain", "hour" => hour}} =
             request(endpoint, %{"op" => "status"})

    assert_in_delta hour, 18.5, 0.1
    assert %{"ok" => true} = request(endpoint, %{"op" => "set_sky", "weather" => "changing"})

    for bad <- [%{}, %{"hour" => 24}, %{"hour" => "noon"}, %{"weather" => "frogs"}],
        do: assert(%{"ok" => false} = request(endpoint, Map.put(bad, "op", "set_sky")))

    assert Process.alive?(pid)
  end

  defp request(endpoint, command) do
    {:ok, socket} =
      :gen_tcp.connect(~c"127.0.0.1", endpoint["port"], [:binary, packet: :line, active: false])

    payload = Map.put_new(command, "token", endpoint["token"])
    :ok = :gen_tcp.send(socket, Jason.encode!(payload) <> "\n")
    {:ok, line} = :gen_tcp.recv(socket, 0, 5_000)
    :gen_tcp.close(socket)
    Jason.decode!(line)
  end
end
