# Starts the real game in a fixed place, waits until everything is drawn, and flies up,
# down and sideways. Started by scripts/bench-world.ps1, which prepares the environment.
Code.require_file("route_session.exs", __DIR__)

defmodule Wyram.Bench.WorldRoute do
  @moduledoc false
  import Wyram.Bench.RouteSession
  alias Wyram.Bench.WorldRun
  alias Wyram.Engine.{Characters, ClientPort, Native, PluginManager, Sky, World}

  @tick 50
  @rest_ms 5_000
  # Work of other programs, in percent of all processors, that makes a result unreliable.
  # An otherwise idle computer shows about 9, mostly from drawing the window.
  @busy_percent 15

  def run(scene) do
    capture = System.fetch_env!("WYRAM_CLIENT_METRICS")
    output = System.fetch_env!("WYRAM_WORLD_RUN_OUTPUT")
    workload = WorldRun.workload(scene)
    System.put_env("WYRAM_SEED", to_string(workload.seed))
    System.put_env("WYRAM_NEAR_VIEW_RADIUS", to_string(workload.near))
    System.put_env("WYRAM_DISTANT_RINGS", to_string(workload.rings))

    before = usage([System.pid()], ["-Computer"])

    launched = now()
    {:ok, _} = Application.ensure_all_started(:wyram_engine)
    started = now()
    bounds = World.generation().bounds
    route = WorldRun.route(bounds, scene)
    move(route.away.x, route.start, route.away.z)
    :ok = Sky.set_weather("clear")
    ids = [System.pid(), client_pid()]
    wait_until_drawn(capture, "startup")
    loading = now()
    move(route.x, route.start, route.z)
    wait_until_drawn(capture, "loading", &WorldRun.arrived?(&1, {route.x, route.z}))
    loaded = usage(ids)
    phases = measure(route, capture, loading)
    {"end", finished} = List.last(phases)
    done = usage(ids)
    versions = PluginManager.plugin_versions()

    {:ok, client} = ids |> List.last() |> String.to_integer() |> Native.watch_process()
    :ok = Application.stop(:wyram_engine)
    wait_for_exit(client, now() + 10_000)

    marks = [{"startup", launched} | phases]

    # The ledger also holds large resource and draw lists. Leave those on disk.
    frames =
      for line <- File.stream!(capture) do
        Map.take(Jason.decode!(line), ~w(frame_id at_ms build_profile dropped_samples column
          waiting_columns waiting_near_columns dirty_chunks in_flight frame_ms undrawn_columns
          timing_results gpu_render_ms))
      end

    adapter = capture |> String.replace_suffix(".jsonl", ".adapter.json") |> read_json()

    metrics =
      WorldRun.summary(frames, marks)
      |> Map.merge(memory(loaded, done))
      |> Map.put("startup.engine_started_ms", started - launched)

    others = %{scene => others_percent(loaded, done), "loading" => others_percent(before, loaded)}
    other_games = Enum.any?([before, loaded, done], &(&1["other_games"] > 0))

    result = %{
      kind: WorldRun.kind(),
      schema: WorldRun.schema(),
      timestamp_utc: DateTime.utc_now() |> DateTime.to_iso8601(),
      commit: git(["rev-parse", "HEAD"]),
      dirty_worktree: git(["status", "--porcelain"]) != "",
      build_profile: hd(frames)["build_profile"],
      busy: other_games or Enum.any?(Map.values(others), &(&1 > @busy_percent)),
      other_games: other_games,
      other_programs_percent: others,
      computer:
        Map.merge(before["computer"], %{
          gpu: adapter["adapter"],
          gpu_driver: adapter["driver_info"],
          window: [adapter["width"], adapter["height"]]
        }),
      workload: workload,
      bounds: Tuple.to_list(bounds),
      route: route,
      plugin_versions: versions,
      seconds: (finished - launched) / 1000,
      metrics: metrics
    }

    File.mkdir_p!(Path.dirname(output))
    File.write!(output, Jason.encode!(result, pretty: true))
    report(result, others, output, capture)
  end

  defp measure(%{turn_ms: duration} = route, _capture, loading) do
    # Gravity can move the player while the site loads. Reset once over loaded ground.
    move(route.x, route.start, route.z)
    hover_until(now() + 1_000)
    rest = now()
    hover_until(rest + @rest_ms)
    turn = now()
    turn_until(turn, duration)

    [
      {"woodland_loading", loading},
      {"woodland_rest", rest},
      {"woodland_turn", turn},
      {"end", now()}
    ]
  end

  defp measure(route, capture, loading) do
    rest = now()
    hover_until(rest + @rest_ms)
    up = now()
    fly(%{"jump" => true}, &(&1.y >= route.top))
    down = now()
    fly(%{"sneaking" => true}, &(&1.y <= route.start))
    sideways = now()
    fly(%{"forward" => 1.0}, &(&1.z <= route.z - route.sideways))
    landed = now()
    wait_until_drawn(capture, "catch_up")

    [
      {"loading", loading},
      {"rest", rest},
      {"up", up},
      {"down", down},
      {"sideways", sideways},
      {"catch_up", landed},
      {"end", now()}
    ]
  end

  defp turn_until(start, duration) do
    fraction = min((now() - start) / duration, 1.0)
    yaw = 2 * :math.pi() * fraction
    ClientPort.benchmark_yaw(yaw)
    steer(%{"yaw" => yaw})

    if fraction < 1 do
      Process.sleep(@tick)
      turn_until(start, duration)
    end
  end

  defp fly(controls, arrived?), do: fly(controls, arrived?, nil, 0)

  defp fly(controls, arrived?, last, stuck) do
    steer(controls)
    Process.sleep(@tick)
    body = Characters.snapshot()
    place = {body.x, body.y, body.z}
    stuck = if place == last, do: stuck + 1, else: 0

    cond do
      arrived?.(body) -> :ok
      stuck * @tick > 5_000 -> raise "something blocks the route at #{inspect(place)}"
      true -> fly(controls, arrived?, place, stuck)
    end
  end

  defp usage(ids, options \\ []) do
    script = Path.expand("../scripts/process-usage.ps1", __DIR__)
    command = ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", script]
    {json, 0} = System.cmd("powershell", command ++ ids_option(ids) ++ options)
    Jason.decode!(json)
  end

  defp ids_option([]), do: []
  defp ids_option(ids), do: ["-Ids", Enum.join(ids, ",")]

  defp memory(loaded, done) do
    for {program, index} <- [{"engine", 0}, {"client", 1}],
        {name, usage, field} <- [
          {"loaded_memory_mb", loaded, "memory_mb"},
          {"peak_memory_mb", done, "peak_memory_mb"}
        ],
        into: %{},
        do: {"#{program}.#{name}", Enum.at(usage["processes"], index)[field]}
  end

  defp others_percent(from, to) do
    own = fn usage -> usage["processes"] |> Enum.map(& &1["cpu_s"]) |> Enum.sum() end
    busy = to["busy_s"] - from["busy_s"] - (own.(to) - own.(from))
    Float.round(100 * busy / (to["total_s"] - from["total_s"]), 1)
  end

  defp read_json(path), do: path |> File.read!() |> Jason.decode!()

  defp git(arguments) do
    directory = File.cwd!() |> String.replace("\\", "/")
    {output, 0} = System.cmd("git", ["-c", "safe.directory=#{directory}" | arguments])
    String.trim(output)
  end

  defp report(result, others, output, capture) do
    for {name, value} <- Enum.sort(result.metrics),
        do: IO.puts("#{String.pad_trailing(name, 28)} #{WorldRun.show(value)}")

    if result.busy,
      do:
        IO.puts(
          "Unreliable: other programs or another game used the computer (#{inspect(others)} %)"
        )

    IO.puts("Frames: #{capture}\nResult: #{output}")
  end
end

Wyram.Bench.WorldRoute.run(List.first(System.argv(), "flight"))
