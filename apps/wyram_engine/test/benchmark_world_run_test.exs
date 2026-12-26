Code.require_file(Path.expand("../../../bench/metrics.exs", __DIR__))
Code.require_file(Path.expand("../../../bench/world_run.exs", __DIR__))

defmodule Wyram.Engine.BenchmarkWorldRunTest do
  use ExUnit.Case, async: true
  alias Wyram.Ability.{Fly, Walk}
  alias Wyram.Bench.WorldRun
  alias Wyram.Character.{Definition, Input, State, Step}

  defp frame(at, options \\ []) do
    Map.merge(
      %{
        "at_ms" => at,
        "frame_ms" => 10.0,
        "gpu_render_ms" => 2.0,
        "dirty_chunks" => 0,
        "in_flight" => 0,
        "undrawn_columns" => 0,
        "waiting_columns" => 0,
        "waiting_near_columns" => 0,
        "dropped_samples" => 0,
        "column" => [56, 48]
      },
      Map.new(options, fn {key, value} -> {to_string(key), value} end)
    )
  end

  # Every tick of the run is two or three steps of the game. Requests during the first ones
  # are lost, as they are while the ground is not loaded.
  test "the player of the run starts to fly and keeps flying" do
    fly = %Fly{}
    player = Definition.player()
    body = State.new(player.body, [fly, %Walk{}], {0.5, 500.0, 0.5})

    air = fn queries ->
      free = fn {at, by, _, _} -> {add(at, by), {false, false, false}, false, {nil, nil, nil}} end
      {:ok, Enum.map(queries, free)}
    end

    {body, _} =
      Enum.reduce(1..40, {body, WorldRun.grounded()}, fn tick, {body, asked} ->
        asked = WorldRun.ask_to_fly(asked, body.mode)
        input = %{Input.idle() | flight_request: asked.requests, jump_held: true}

        body =
          Enum.reduce(1..3, body, fn _, body ->
            {:ok, %{"player" => next}} = Step.advance([{"player", body, input}], air)
            if tick <= 3, do: body, else: next
          end)

        {body, asked}
      end)

    assert body.mode == :fly
    # Full speed for most of 37 ticks with three steps each.
    assert elem(body.position, 1) > 500 + 0.8 * fly.speed * 37 * 3 * State.tick_ms() / 1000
  end

  defp add({x, y, z}, {dx, dy, dz}), do: {x + dx, y + dy, z + dz}

  test "starting ends once every column has its own terrain and no mesh is outstanding" do
    frames = [
      frame(1_300, undrawn_columns: nil, waiting_columns: nil, waiting_near_columns: nil),
      frame(1_400, undrawn_columns: 9, waiting_columns: 30, waiting_near_columns: 5),
      frame(1_500, waiting_columns: 12),
      frame(1_600, dirty_chunks: 3),
      frame(1_700, in_flight: 1),
      frame(1_800),
      frame(1_900, waiting_columns: 4),
      frame(2_500)
    ]

    metrics = WorldRun.summary(frames, [{"startup", 1_000}, {"rest", 2_000}, {"end", 3_000}])
    assert metrics["startup.first_frame_ms"] == 300
    assert metrics["startup.drawn_ms"] == 800
  end

  test "loading counts from the teleport and ignores frames of the old place" do
    frames = [
      frame(1_010, column: [900, 900]),
      frame(1_020, waiting_columns: 90, waiting_near_columns: 40),
      frame(1_600, waiting_columns: 50),
      frame(1_900)
    ]

    metrics = WorldRun.summary(frames, [{"loading", 1_000}, {"end", 2_000}])
    assert metrics["loading.near_drawn_ms"] == 600
    assert metrics["loading.drawn_ms"] == 900
  end

  test "each phase reports its own frame times and what was missing" do
    flight =
      for at <- 1..100,
          do:
            frame(2_000 + at * 10,
              frame_ms: at / 1,
              gpu_render_ms: if(rem(at, 2) == 0, do: 4.0),
              undrawn_columns: if(at in [3, 4], do: at, else: 0),
              waiting_columns: at
            )

    marks = [{"loading", 0}, {"up", 2_005}, {"catch_up", 3_005}, {"end", 4_000}]
    metrics = WorldRun.summary([frame(1_000) | flight] ++ [frame(3_255)], marks)

    assert metrics["up.frame_p50_ms"] == 50.0
    assert metrics["up.frame_p95_ms"] == 95.0
    assert metrics["up.frame_p99_ms"] == 99.0
    assert metrics["up.gpu_p50_ms"] == 4.0
    assert metrics["up.undrawn_columns"] == 4
    assert metrics["up.undrawn_ms"] == 7.0
    assert metrics["up.waiting_columns"] == 100
    assert metrics["catch_up.drawn_ms"] == 250
  end

  test "a GPU result received after a phase boundary stays in the issuing phase" do
    first = frame(1000, frame_id: 1, timing_results: [])
    second = frame(2000, frame_id: 2, timing_results: [%{"frame_id" => 1, "render_ms" => 7.0}])
    metrics = WorldRun.summary([first, second], [{"up", 0}, {"down", 2000}, {"end", 3000}])
    assert metrics["up.gpu_p50_ms"] == 7.0
    refute Map.has_key?(metrics, "down.gpu_p50_ms")
  end

  test "late named passes use the issuing frame, summing repeats before taking medians" do
    pass = fn name, ms -> %{"name" => name, "ms" => ms} end

    ready = fn id, times ->
      %{"frame_id" => id, "status" => "ready", "render_ms" => 8.0, "passes" => times}
    end

    receipts = [
      ready.(1, [pass.("Shadow", 2), pass.("Shadow", 3), pass.("Interface", 0)]),
      ready.(2, [pass.("Shadow", 6)]),
      ready.(3, [pass.("Shadow", 1), pass.("New pass", 4)]),
      %{
        "frame_id" => 4,
        "status" => "partial",
        "render_ms" => 7,
        "passes" => [pass.("Shadow", 1), pass.("Interface", nil)]
      },
      ready.(5, [pass.("Shadow", nil)]),
      ready.(6, []),
      %{"frame_id" => 7, "status" => "missing", "passes" => []}
    ]

    first = for id <- 1..8, do: frame(id, frame_id: id, timing_results: [])
    frames = first ++ [frame(9, frame_id: 9, timing_results: receipts)]
    metrics = WorldRun.summary(frames, [{"woodland_rest", 1}, {"woodland_turn", 9}, {"end", 10}])
    assert metrics["woodland_rest.pass.Shadow.gpu_p50_ms"] == 5
    assert metrics["woodland_rest.pass.Interface.gpu_p50_ms"] == 0
    assert metrics["woodland_rest.pass.New pass.gpu_p50_ms"] == 4
    assert metrics["woodland_rest.gpu_p50_ms"] == 8
    assert metrics["woodland_rest.gpu_missing_percent"] == 62.5
    assert metrics["woodland_turn.gpu_missing_percent"] == 100
    refute Map.has_key?(metrics, "woodland_turn.pass.Shadow.gpu_p50_ms")
  end

  test "a missing interface stamp leaves the measured scene total available" do
    receipt = %{
      "frame_id" => 1,
      "status" => "partial",
      "render_ms" => 7.0,
      "passes" => [%{"name" => "Shadow", "ms" => 3.0}, %{"name" => "Interface", "ms" => nil}]
    }

    frames = [
      frame(1, frame_id: 1, timing_results: []),
      frame(2, frame_id: 2, timing_results: [receipt])
    ]

    metrics = WorldRun.summary(frames, [{"rest", 1}, {"end", 2}])
    assert metrics["rest.gpu_p50_ms"] == 7.0
    assert metrics["rest.gpu_missing_percent"] == 100
    refute Map.has_key?(metrics, "rest.pass.Shadow.gpu_p50_ms")
  end

  test "Woodland loading waits for the fixed column and leaves the flight unchanged" do
    assert WorldRun.workload() == %{
             seed: 2026,
             place: [896.5, 768.5],
             away: [4992.5, 768.5],
             start: 120,
             climb: 96,
             sideways: 152,
             near: 11,
             rings: 3
           }

    assert WorldRun.workload("woodland").seed == 2026

    assert %{x: 1096.5, z: 1640.5, start: 76, turn_ms: 5000} =
             WorldRun.route({-1024, 1023}, "woodland")

    frames = [frame(10), frame(20, column: [68, 102])]
    metrics = WorldRun.summary(frames, [{"woodland_loading", 0}, {"end", 30}])
    assert metrics["woodland_loading.drawn_ms"] == 20
  end

  test "a capture that lost frames or never finished is refused" do
    marks = [{"loading", 0}, {"end", 2_000}]

    assert_raise RuntimeError, ~r/lost 3 frames/, fn ->
      WorldRun.summary([frame(1_000, dropped_samples: 3)], marks)
    end

    assert_raise RuntimeError, ~r/loading.*never finished/, fn ->
      WorldRun.summary([frame(1_000, waiting_columns: 1)], marks)
    end
  end

  test "the same route is flown in every world that has room for it" do
    assert WorldRun.route({-192, 319}) == WorldRun.route({-1024, 1023})
    %{start: start, top: top} = WorldRun.route({-64, 127})
    assert start < top and top < 127
  end

  defp result(metrics, options \\ %{}) do
    Map.merge(
      %{
        "kind" => "world_run",
        "schema" => 1,
        "commit" => "abc",
        "busy" => false,
        "computer" => %{"cpu" => "A"},
        "workload" => %{"rings" => 3},
        "bounds" => [-192, 319],
        "metrics" => metrics
      },
      options
    )
  end

  test "a comparison names what got worse and ignores the usual spread" do
    old = %{"loading.drawn_ms" => 10_000, "up.frame_p50_ms" => 4.0, "up.undrawn_columns" => 0}
    new = %{"loading.drawn_ms" => 20_000, "up.frame_p50_ms" => 4.01, "up.undrawn_columns" => 0}

    assert %{worse: ["loading.drawn_ms"], better: [], warnings: []} =
             WorldRun.compare(result(old), result(new))

    assert %{worse: [], better: ["loading.drawn_ms"]} =
             WorldRun.compare(result(new), result(old))

    holes = %{new | "up.undrawn_columns" => 200}
    assert "up.undrawn_columns" in WorldRun.compare(result(old), result(holes)).worse

    short = &result(%{"up.undrawn_ms" => &1})
    assert WorldRun.compare(short.(0), short.(200)).worse == ["up.undrawn_ms"]
  end

  test "named passes use GPU spread and older results still compare their shared totals" do
    name = "up.pass.Shadow.gpu_p50_ms"
    old = result(%{"up.gpu_p50_ms" => 6.0})

    run = fn ms ->
      result(%{name => ms, "up.gpu_p50_ms" => 6.0, "up.gpu_missing_percent" => 2.0})
    end

    assert WorldRun.compare(run.(3), run.(3.35)).worse == []
    assert WorldRun.compare(run.(3), run.(3.4)).worse == [name]
    assert WorldRun.compare(run.(0), run.(0.2)).worse == []
    assert WorldRun.compare(run.(0.3), run.(0)).better == [name]

    assert %{rows: [{"up.gpu_p50_ms", 6.0, 6.0, :same}], warnings: warnings} =
             WorldRun.compare(old, run.(3))

    assert Enum.any?(warnings, &String.contains?(&1, name))
  end

  test "a faster version that draws more frames is not worse for losing as many times" do
    summary = fn count, lost ->
      receipts = for id <- (lost + 1)..count, do: receipt(id)
      frames = for id <- 1..count, do: frame(id, frame_id: id, timing_results: [])
      last = frame(count + 1, frame_id: count + 1, timing_results: receipts)
      WorldRun.summary(frames ++ [last], [{"rest", 1}, {"end", count + 1}])
    end

    name = "rest.gpu_missing_percent"
    slow = result(Map.take(summary.(100, 2), [name]))
    fast = result(Map.take(summary.(200, 4), [name]))
    blind = result(Map.take(summary.(200, 40), [name]))
    assert WorldRun.compare(slow, fast).worse == []
    assert WorldRun.compare(slow, blind).worse == [name]
  end

  defp receipt(id) do
    passes = [%{"name" => "World", "ms" => 1.0}]
    %{"frame_id" => id, "status" => "ready", "render_ms" => 1.0, "passes" => passes}
  end

  test "a comparison warns about results that cannot be trusted together" do
    metrics = %{"loading.drawn_ms" => 10_000}
    other = %{"busy" => true, "workload" => %{"rings" => 1}, "computer" => %{"cpu" => "B"}}
    warnings = WorldRun.compare(result(metrics), result(metrics, other)).warnings

    assert Enum.any?(warnings, &(&1 =~ "rings"))
    assert Enum.any?(warnings, &(&1 =~ "computer"))
    assert Enum.any?(warnings, &(&1 =~ "busy"))
    # The world may grow between two versions.
    taller = result(metrics, %{"bounds" => [-1024, 1023]})
    assert WorldRun.compare(result(metrics), taller).warnings == []
  end

  test "a missing measurement is named instead of passing" do
    result = WorldRun.compare(result(%{"loading.drawn_ms" => 1}), result(%{}))
    assert Enum.any?(result.warnings, &(&1 =~ "loading.drawn_ms"))
  end
end
