defmodule Wyram.Engine.PlayTest do
  use ExUnit.Case, async: false
  alias Wyram.Engine.{Control, Paths, Play}

  setup do
    directory = Path.join(Paths.data_dir(), "play-test")
    File.mkdir_p!(directory)
    start_supervised!(Play)
    start_supervised!({Control, directory: directory, port: 0, capacity: 64})
    :ok
  end

  # Stands in for a request that the client has not answered yet.
  defp waiting(id, command) do
    reference = make_ref()
    tester = self()

    :sys.replace_state(Play, fn state ->
      %{
        state
        | next: id + 1,
          waiting: Map.put(state.waiting, id, {{tester, reference}, "tester", command})
      }
    end)

    reference
  end

  defp report(id, outcome, more \\ %{}) do
    Play.report(Map.merge(%{"request" => id, "outcome" => outcome, "input" => id * 10}, more))
  end

  test "without a client nobody can play" do
    assert %{ok: false, error: "client_unavailable"} =
             Play.request("tester", %{"command" => "take"})

    assert %{ok: false, error: "unknown_script"} = Play.status(1)
  end

  test "a script is followed from its answer to the takeover that ends it" do
    reference = waiting(1, "start")
    report(1, "started", %{"turn" => 3})
    assert_receive {^reference, %{ok: true, script: 1, turn: 3}}
    report(1, "picture", %{"picture" => %{"frame" => 5}})
    assert %{state: "running", first_input: 10, pictures: [%{"frame" => 5}]} = Play.status(1)
    report(1, "interrupted", %{"reason" => "person_plays", "input" => 12})
    assert %{state: "interrupted", reason: "person_plays", last_input: 12} = Play.status(1)
  end

  test "the history tells play from interventions and names who asked" do
    reference = waiting(1, "start")
    report(1, "refused", %{"reason" => "old_turn"})
    assert_receive {^reference, %{ok: false, error: "old_turn"}}
    assert %{ok: false} = Play.status(1)

    assert %{events: [%{actor: "tester", op: "start", outcome: "refused", script: 1}]} =
             Wyram.Engine.Trace.read(0, "play", nil)

    assert %{events: []} = Wyram.Engine.Trace.read(0, "intervention", nil)
  end

  test "old scripts are forgotten and strange reports change nothing" do
    for id <- 1..20 do
      waiting(id, "start")
      report(id, "started")
    end

    report(99, "finished")
    Play.report(%{"request" => 20})
    assert %{ok: false} = Play.status(4)
    assert %{ok: true} = Play.status(5)
    assert %{state: "running"} = Play.status(20)
  end
end
