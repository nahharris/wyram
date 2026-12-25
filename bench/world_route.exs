# Starts the real game in a fixed place, waits until everything is drawn, and flies up,
# down and sideways. Started by scripts/bench-world.ps1, which prepares the environment.
Code.require_file("metrics.exs", __DIR__)
Code.require_file("world_run.exs", __DIR__)

defmodule Wyram.Bench.WorldRoute do
  @moduledoc false
  alias Wyram.Bench.WorldRun
  alias Wyram.Engine.{Characters, ClientPort, Native, PluginManager, Sky, World}

  @tick 50
  @rest_ms 5_000
  @patience_ms 180_000
  @pitch -0.35
  # Work of other programs, in percent of all processors, that makes a result unreliable.
  # An otherwise idle computer shows about 9, mostly from drawing the window.
  @busy_percent 15

  def run do
    capture = System.fetch_env!("WYRAM_CLIENT_METRICS")
    output = System.fetch_env!("WYRAM_WORLD_RUN_OUTPUT")
    workload = WorldRun.workload()
    System.put_env("WYRAM_SEED", to_string(workload.seed))
    System.put_env("WYRAM_NEAR_VIEW_RADIUS", to_string(workload.near))
    System.put_env("WYRAM_DISTANT_RINGS", to_string(workload.rings))

    before = usage([System.pid()], ["-Computer"])

    launched = now()
    {:ok, _} = Application.ensure_all_started(:wyram_engine)
    started = now()
    bounds = World.generation().bounds
    route = WorldRun.route(bounds)
    move(route.away.x, route.start, route.away.z)
    :ok = Sky.set_weather("clear")
    ids = [System.pid(), client_pid()]
    wait_until_drawn(capture, "startup")
    loading = now()
    move(route.x, route.start, route.z)
    wait_until_drawn(capture, "loading", &WorldRun.arrived?/1)
    loaded = usage(ids)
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
    finished = now()
    done = usage(ids)
    versions = PluginManager.plugin_versions()

    {:ok, client} = ids |> List.last() |> String.to_integer() |> Native.watch_process()
    :ok = Application.stop(:wyram_engine)
    wait_for_exit(client, now() + 10_000)

    marks = [
      {"startup", launched},
      {"loading", loading},
      {"rest", rest},
      {"up", up},
      {"down", down},
      {"sideways", sideways},
      {"catch_up", landed},
      {"end", finished}
    ]

    frames = capture |> File.stream!() |> Enum.map(&Jason.decode!/1)
    adapter = capture |> String.replace_suffix(".jsonl", ".adapter.json") |> read_json()

    metrics =
      WorldRun.summary(frames, marks)
      |> Map.merge(memory(loaded, done))
      |> Map.put("startup.engine_started_ms", started - launched)

    others = %{loading: others_percent(before, loaded), flight: others_percent(loaded, done)}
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

  defp move(x, y, z) do
    :ok = ClientPort.teleport(x, y, z, 0.0, @pitch)
    Process.put(:flight, {Characters.snapshot().epoch, 1_000_000, WorldRun.grounded()})
  end

  defp now, do: System.system_time(:microsecond) / 1000

  # The player hovers meanwhile, because gravity never waits.
  defp wait_until_drawn(capture, phase, right? \\ fn _ -> true end) do
    wait_until_drawn(capture, phase, right?, now())
  end

  defp wait_until_drawn(capture, phase, right?, since) do
    steer(%{})
    Process.sleep(@tick)
    frame = last_frame(capture)

    cond do
      # Older frames may still show the previous phase.
      frame && frame["at_ms"] >= since && right?.(frame) && WorldRun.finished?(frame) ->
        :ok

      now() > since + @patience_ms ->
        raise "#{phase} never finished; last frame: #{inspect(frame)}"

      true ->
        wait_until_drawn(capture, phase, right?, since)
    end
  end

  # The client writes a few frames at a time, so this lags a little. The numbers come
  # from the times inside the frames.
  defp last_frame(capture) do
    with {:ok, %{size: size}} when size > 0 <- File.stat(capture),
         {:ok, file} <- :file.open(capture, [:read, :binary, :raw]) do
      from = max(0, size - 16_384)
      {:ok, bytes} = :file.pread(file, from, size - from)
      :ok = :file.close(file)

      # The last part is incomplete or empty, and so may be the first.
      case bytes |> String.split("\n") |> Enum.drop(-1) |> List.last() do
        nil -> nil
        line -> line |> Jason.decode() |> decoded()
      end
    else
      _ -> nil
    end
  end

  defp decoded({:ok, frame}), do: frame
  defp decoded(_), do: nil

  defp hover_until(time) do
    if now() < time do
      steer(%{})
      Process.sleep(@tick)
      hover_until(time)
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

  defp steer(controls) do
    {epoch, sequence, asked} = Process.get(:flight)
    asked = WorldRun.ask_to_fly(asked, Characters.snapshot().mode)
    Process.put(:flight, {epoch, sequence + 1, asked})

    %{
      "forward" => 0.0,
      "right" => 0.0,
      "yaw" => 0.0,
      "pitch" => @pitch,
      "running" => true,
      "jump" => false,
      "flight_request" => asked.requests
    }
    |> Map.merge(controls)
    |> Map.merge(%{"sequence" => sequence, "epoch" => epoch})
    |> Characters.input()
  end

  # The client writes the last frames while it closes.
  defp wait_for_exit(client, deadline) do
    case Native.process_status(client) do
      {:ok, status} when is_integer(status) ->
        :ok

      {:ok, nil} ->
        if now() > deadline, do: raise("the game window did not close")
        Process.sleep(@tick)
        wait_for_exit(client, deadline)
    end
  end

  defp client_pid do
    client = System.fetch_env!("WYRAM_CLIENT") |> String.to_charlist()
    port = Enum.find(Port.list(), &(Port.info(&1, :name) == {:name, client}))
    if is_nil(port), do: raise("the game window did not open")
    {:os_pid, pid} = Port.info(port, :os_pid)
    to_string(pid)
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

Wyram.Bench.WorldRoute.run()
