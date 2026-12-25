Code.require_file("route_session.exs", __DIR__)
Code.require_file("soak.exs", __DIR__)

defmodule Wyram.Bench.Scene do
  @moduledoc """
  A lap streams away from the test site, reloads the site and holds the view.
  Cold means absent from the near renderer, not a cleared filesystem cache.
  """
  import Wyram.Bench.RouteSession
  alias Wyram.Bench.{Soak, WorldRun}
  alias Wyram.Engine.{Native, PluginManager, Sky, World}

  def run(scenario, level, warmup, samples, output) do
    path = System.fetch_env!("WYRAM_CLIENT_METRICS")
    started = now()
    {:ok, _} = Application.ensure_all_started(:wyram_engine)
    route = WorldRun.route(World.generation().bounds)
    client = String.to_integer(client_pid())
    {:ok, watch} = Native.watch_process(client)
    away(path, route)
    ready = now()
    visits = if scenario == "scene", do: [{12, "clear"}, {1, "fog"}], else: [{12, "clear"}]

    checkpoints =
      for n <- 1..(warmup + samples), {hour, weather} <- visits do
        :ok = Sky.set_weather(weather)
        :ok = Sky.set_hour(hour)
        away(path, route)
        # Allow a full sky publish interval before entering the test site.
        hover_until(now() + 1100)
        before = now()
        move(route.x, route.start, route.z)
        wait_until_drawn(path, "site", &WorldRun.arrived?/1)
        settled = now()
        hover_until(settled + 750)
        finish = now()

        %{
          lap: n,
          hour: hour,
          weather: weather,
          start: before,
          settled: settled,
          finish: finish,
          beam: :erlang.memory(:total),
          warmup: n <= warmup
        }
      end

    versions = PluginManager.plugin_versions()
    drain = now()
    :ok = Application.stop(:wyram_engine)
    wait_for_exit(watch, now() + 10_000)
    end_ms = now()
    frames = path |> File.stream!() |> Enum.map(&compact/1)
    dropped = List.last(frames)["dropped_samples"]

    receipts =
      for row <- frames,
          receipt <- row["timing_results"] || [],
          into: %{},
          do: {receipt["frame_id"], receipt["render_ms"]}

    rows = Enum.map(checkpoints, &phases(&1, frames, receipts))
    measured = Enum.reject(rows, & &1.warmup)

    times =
      measured
      |> Enum.chunk_every(length(visits))
      |> Enum.map(fn lap ->
        Enum.sum_by(lap, &(&1.settled - &1.start))
      end)

    adapter =
      path |> String.replace_suffix(".jsonl", ".adapter.json") |> File.read!() |> Jason.decode!()

    settings = %{
      seed: WorldRun.workload().seed,
      route: route,
      near: 3,
      rings: 3,
      visits: Enum.map(visits, &Tuple.to_list/1),
      level: level,
      warmup: warmup,
      laps: samples,
      viewport: [adapter["width"], adapter["height"]],
      gpu: adapter["adapter"],
      driver: adapter["driver_info"],
      plugin_versions: versions
    }

    report = %{
      scenario: scenario,
      version: 1,
      settings: settings,
      parity: %{
        visits: Enum.map(measured, &[&1.hour, &1.weather, &1.warm.column, &1.warm.loaded]),
        complete: true
      },
      samples_ms: times,
      startup_ms: ready - started,
      drain_ms: end_ms - drain,
      dropped: dropped,
      details: %{
        checkpoints: rows,
        raw_frames: path,
        adapter: adapter,
        soak: if(scenario == "soak", do: Soak.report(measured, samples, warmup, dropped))
      },
      limitations: [
        "Even minimal capture uses frame telemetry to verify arrival and GPU coverage. Summary adds the event log. Deep enables stack requests but this route does not sample stacks.",
        "Cold starts after leaving the near view. World generation, shader and OS caches can remain warm.",
        "Site load latency includes polling and telemetry flush delay. Steady frames are measured separately.",
        "GPU allocation counts describe logical resources. Physical VRAM and driver caching are unavailable.",
        "The route uses the diagnostic performance build. It cannot establish release FPS or zero runtime cost."
      ]
    }

    File.write!(output, Jason.encode!(report), [:exclusive])
  end

  defp away(path, route) do
    move(route.away.x, route.start, route.away.z)
    column = [floor(route.away.x / 16), floor(route.away.z / 16)]
    wait_until_drawn(path, "away", &(&1["column"] == column))
  end

  # Keep large draw lists on disk. Calculate GPU time from samples issued
  # in this interval, including those returned after the interval ended.
  defp compact(line) do
    row = Jason.decode!(line)

    row
    |> Map.take(
      ~w(frame_id at_ms frame_ms dropped_samples uploaded_bytes inbound_wire_bytes loaded_chunks column dirty_chunks in_flight waiting_columns waiting_near_columns timing_results)
    )
    |> Map.put("live_bytes", get_in(row, ["resources", "live_bytes"]))
    |> Map.put("totals", get_in(row, ["resources", "total"]))
  end

  defp phases(point, frames, receipts) do
    inside = Enum.filter(frames, &(&1["at_ms"] >= point.start and &1["at_ms"] < point.finish))
    {cold, warm} = Enum.split_while(inside, &(&1["at_ms"] < point.settled))
    last = List.last(warm)
    true = WorldRun.arrived?(last) and WorldRun.finished?(last)

    Map.merge(point, %{
      cold: summary(cold, receipts),
      warm: summary(warm, receipts),
      gpu_handles: last["live_bytes"],
      cumulative: last["totals"]
    })
  end

  defp summary(rows, receipts) do
    times = Enum.map(rows, & &1["frame_ms"]) |> Enum.sort()
    gpu = for row <- rows, ms = receipts[row["frame_id"]], is_number(ms), do: ms
    last = List.last(rows)
    span = Enum.sum(times)
    bytes = Enum.sum_by(rows, & &1["uploaded_bytes"])

    %{
      frames: length(times),
      column: last["column"],
      loaded: last["loaded_chunks"],
      gpu_handles: last["live_bytes"],
      gpu_samples: length(gpu),
      gpu_missing: length(times) - length(gpu),
      gpu_p50_ms: percentile(Enum.sort(gpu), 50),
      frame_p50_ms: percentile(times, 50),
      frame_p95_ms: percentile(times, 95),
      frame_p99_ms: percentile(times, 99),
      frames_over_16_67_ms: Enum.count(times, &(&1 > 1000 / 60)),
      uploaded_bytes: bytes,
      upload_bytes_per_s: if(span > 0, do: bytes * 1000 / span),
      wire_bytes: Enum.sum_by(rows, & &1["inbound_wire_bytes"])
    }
  end

  defp percentile([], _), do: nil
  defp percentile(values, p), do: Enum.at(values, ceil(p * length(values) / 100) - 1)
end

[scenario, level, warmup, samples, output] = System.argv()

Wyram.Bench.Scene.run(
  scenario,
  level,
  String.to_integer(warmup),
  String.to_integer(samples),
  output
)
