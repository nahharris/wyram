defmodule Wyram.Engine.StacksTest do
  # A capture changes how deep the whole emulator records stacks.
  use ExUnit.Case, async: false

  alias Wyram.Engine.{Paths, Stacks}

  setup do
    directory = Path.join(Paths.data_dir(), "stacks-#{System.unique_integer([:positive])}")
    on_exit(fn -> File.rm_rf!(directory) end)
    %{path: Path.join(directory, "native.json")}
  end

  test "the known busy path is recovered from root to leaf with its source", %{path: path} do
    depth = :erlang.system_flag(:backtrace_depth, 8)
    on_exit(fn -> :erlang.system_flag(:backtrace_depth, depth) end)

    result = capture(%{"workload" => "known", "duration_ms" => 400}, path)
    engine = result["engine"]
    assert %{"recovered" => true, "samples" => samples} = engine["known"]
    assert samples > 0

    # The default depth of 8 would lose the root of this path without a word.
    stack = Enum.find(engine["stacks"], &has?(&1, "Known.mix/2"))
    assert length(stack["frames"]) > 8
    refute stack["truncated"]
    assert hd(stack["frames"])["symbol"] =~ "Known.run/0"
    leaf = List.last(stack["frames"])
    assert leaf["file"] =~ "stacks_known.ex"
    assert is_integer(leaf["line"])
    assert :erlang.system_flag(:backtrace_depth, 8) == 8
  end

  test "a waiting process is never charged with the stack it waits in", %{path: path} do
    waiting = spawn_link(fn -> Process.sleep(:infinity) end)
    Process.register(waiting, :stacks_test_waiting)
    busy = spawn_link(fn -> spin(1) end)
    Process.register(busy, :stacks_test_busy)
    engine = capture(%{"duration_ms" => 200}, path)["engine"]
    for pid <- [waiting, busy], do: Process.unlink(pid) && Process.exit(pid, :kill)

    seen = Enum.map(engine["stacks"], & &1["process"])
    assert ":stacks_test_busy" in seen
    refute ":stacks_test_waiting" in seen
  end

  test "missing native stacks are unavailable, not empty", %{path: path} do
    assert %{"status" => "unavailable", "reason" => "not_configured"} = unanswered(nil)
    assert %{"status" => "unavailable", "reason" => "not_listening"} = missing = unanswered(path)
    refute Map.has_key?(missing, "samples")
    refute Map.has_key?(missing, "stacks")
    refute File.exists?(path <> ".request")
  end

  test "only the answer to this capture is accepted", %{path: path} do
    # An earlier capture left its answer, and a late client repeats it.
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, Jason.encode!(answer("0000000000000000")))
    client(path, fn _ -> answer("0000000000000000") end)

    assert %{"status" => "unavailable", "reason" => "timed_out"} =
             capture(%{"duration_ms" => 50}, path, deadline_ms: 400)["native"]

    client(path, fn request -> answer(request["id"]) end)
    native = capture(%{"duration_ms" => 50}, path)["native"]
    assert %{"status" => "captured", "samples" => 3, "gaps" => 2} = native
    assert [%{"count" => 3, "frames" => [_, %{"file" => nil, "line" => nil}]}] = native["stacks"]
  end

  test "a malformed native answer is reported as such", %{path: path} do
    client(path, fn request -> %{id: request["id"], status: "captured", stacks: "none"} end)

    assert %{"status" => "unavailable", "reason" => "invalid_response"} =
             capture(%{"duration_ms" => 50}, path)["native"]
  end

  test "one capture can be searched again without sampling anew", %{path: path} do
    client(path, fn request -> answer(request["id"]) end)
    first = capture(%{"duration_ms" => 200, "workload" => "known"}, path)

    again =
      Stacks.run(%{"op" => "stacks", "id" => first["id"], "search" => "KNOWN.MIX"}, path: path)

    again = again |> Jason.encode!() |> Jason.decode!()
    assert again["started_ms"] == first["started_ms"]
    assert again["engine"]["samples"] == first["engine"]["samples"]
    assert again["engine"]["matched_samples"] in 1..first["engine"]["samples"]
    assert Enum.all?(again["engine"]["stacks"], &has?(&1, "Known.mix/2"))
    assert %{"samples" => 3, "matched_samples" => 0, "stacks" => []} = again["native"]

    # What the reply leaves out is counted, and stays in the evidence.
    short = Stacks.run(%{"id" => first["id"], "limit" => 0}, path: path)
    assert short["engine"]["omitted_stacks"] == short["engine"]["matched_stacks"]
    evidence = first["files"]["evidence"] |> File.read!() |> Jason.decode!()
    assert length(evidence["engine"]["stacks"]) == short["engine"]["matched_stacks"]
    assert evidence["request"]["workload"] == "known"
    assert evidence["engine"]["limitations"] != []
  end

  test "the flame graph has both samplers apart, and escapes symbols", %{path: path} do
    client(path, fn request -> answer(request["id"]) end)
    result = capture(%{"duration_ms" => 200, "workload" => "known"}, path)
    svg = File.read!(result["files"]["flame_graph"])
    assert String.starts_with?(svg, "<svg ")
    assert String.ends_with?(svg, "</svg>")
    refute svg =~ "layers<true>"
    assert svg =~ "Known.mix/2"
    assert svg =~ "layers&lt;true&gt;"
    assert svg =~ "Engine: #{result["engine"]["samples"]} samples"
    assert svg =~ "Native: 3 samples"
  end

  test "requests are bounded, and a capture ID is no path", %{path: path} do
    for wrong <- [
          %{"duration_ms" => 60_000},
          %{"duration_ms" => "1"},
          %{"interval_ms" => 0},
          %{"workload" => "rm"},
          %{"search" => String.duplicate("a", 200)},
          %{"limit" => -1},
          %{"id" => "../../control"}
        ] do
      assert Stacks.run(wrong, path: path) == %{ok: false, error: "invalid_request"}
    end

    assert Stacks.run(%{"id" => "0123456789abcdef"}, path: path).error == "unknown_capture"
  end

  test "a second capture is refused while one runs", %{path: path} do
    first = Task.async(fn -> capture(%{"duration_ms" => 400}, path) end)
    Process.sleep(100)
    assert Stacks.run(%{"duration_ms" => 50}, path: nil) == %{ok: false, error: "capture_busy"}
    assert Task.await(first)["ok"]
  end

  defp spin(n), do: spin(rem(n * 31 + 7, 65_537))

  defp has?(stack, text), do: Enum.any?(stack["frames"], &((&1["symbol"] || "") =~ text))

  defp unanswered(path), do: capture(%{"duration_ms" => 50}, path)["native"]

  # As a client of the control socket sees it.
  defp capture(request, path, options \\ []) do
    request = Map.merge(%{"op" => "stacks", "limit" => 500}, request)
    result = request |> Stacks.run([path: path] ++ options) |> Jason.encode!() |> Jason.decode!()
    assert %{"ok" => true} = result
    result
  end

  # Stands in for the game: takes one request and writes what `reply` makes of it.
  defp client(path, reply) do
    start_supervised!(
      {Task,
       fn ->
         request = take(path <> ".request")
         File.write!(path <> ".new", Jason.encode!(reply.(request)))
         File.rename!(path <> ".new", path)
       end},
      id: make_ref()
    )
  end

  defp take(path) do
    case File.read(path) do
      {:ok, text} ->
        File.rm!(path)
        Jason.decode!(text)

      _ ->
        Process.sleep(5)
        take(path)
    end
  end

  defp answer(id) do
    %{
      id: id,
      status: "captured",
      samples: 3,
      gaps: 2,
      stacks: [
        %{
          count: 3,
          process: "stacks-known",
          frames: [
            %{symbol: "chunk_mesh::layers<true>", file: "chunk_mesh.rs", line: 208},
            %{symbol: nil, file: nil, line: nil}
          ]
        }
      ]
    }
  end
end
