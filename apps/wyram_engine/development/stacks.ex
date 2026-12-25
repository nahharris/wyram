defmodule Wyram.Engine.Stacks do
  @moduledoc "Bounded stack capture and offline search of the same evidence."
  alias Wyram.Engine.{Paths, Stacks.Flame, Stacks.Known}

  @max_samples 256
  @depth 32

  def run(request, options \\ []) do
    path = Keyword.get(options, :path, System.get_env("WYRAM_STACKS"))
    folder = if path, do: Path.dirname(path), else: Path.join(Paths.data_dir(), "profiles")
    id = request["id"]
    duration = Map.get(request, "duration_ms", 300)
    interval = Map.get(request, "interval_ms", 5)
    workload = Map.get(request, "workload", "live")
    search = Map.get(request, "search", "")
    limit = Map.get(request, "limit", 30)

    cond do
      not (is_binary(search) and byte_size(search) <= 128 and limit in 0..500 and
             duration in 50..1500 and interval in 2..100 and workload in ~w(live known)) ->
        invalid()

      id != nil ->
        lookup(folder, id, search, limit)

      :global.set_lock({__MODULE__, self()}, [node()], 0) ->
        try do
          settings = %{duration_ms: duration, interval_ms: interval, workload: workload}
          id = Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
          capture(folder, path, id, settings, Keyword.get(options, :deadline_ms, duration + 1500))
          lookup(folder, id, search, limit)
        after
          :global.del_lock({__MODULE__, self()}, [node()])
        end

      true ->
        %{ok: false, error: "capture_busy"}
    end
  rescue
    File.Error -> %{ok: false, error: "capture_io"}
  end

  defp invalid, do: %{ok: false, error: "invalid_request"}

  defp files(folder, id) do
    base = Path.join(folder, "cpu-" <> id)
    %{evidence: base <> ".json", flame_graph: base <> ".svg"}
  end

  defp lookup(folder, id, search, limit) do
    if is_binary(id) and Regex.match?(~r/\A[0-9a-f]{16}\z/, id) do
      with {:ok, bytes} <- File.read(files(folder, id).evidence),
           {:ok, %{"id" => ^id} = data} <- Jason.decode(bytes) do
        for key <- ["engine", "native"], reduce: data do
          acc -> Map.update!(acc, key, &filter(&1, String.downcase(search), limit))
        end
      else
        _ -> %{ok: false, error: "unknown_capture"}
      end
    else
      invalid()
    end
  end

  defp filter(%{"stacks" => stacks} = side, search, limit) do
    matches =
      Enum.filter(stacks, fn stack ->
        Enum.any?(stack["frames"], fn frame ->
          String.contains?(String.downcase(frame["symbol"] || ""), search)
        end)
      end)

    Map.merge(side, %{
      "stacks" => Enum.take(matches, limit),
      "matched_stacks" => length(matches),
      "matched_samples" => Enum.sum_by(matches, & &1["count"]),
      "omitted_stacks" => max(0, length(matches) - limit)
    })
  end

  defp filter(side, _, _), do: side

  defp capture(folder, path, id, settings, timeout) do
    File.mkdir_p!(folder)
    deadline = now() + timeout
    started = System.system_time(:millisecond)

    if path do
      File.write!(path <> ".next", Jason.encode!(Map.put(settings, :id, id)))
      File.rename!(path <> ".next", path <> ".request")
    end

    engine = sample(settings)
    native = native(path, id, deadline)
    files = files(folder, id)

    result = %{
      ok: true,
      id: id,
      request: settings,
      started_ms: started,
      files: files,
      engine: engine,
      native: native
    }

    File.write!(files.flame_graph, Flame.svg(engine, native))
    File.write!(files.evidence, Jason.encode!(result))
  after
    if path, do: File.rm(path <> ".request")
  end

  defp sample(settings) do
    previous = :erlang.system_flag(:backtrace_depth, @depth)
    busy = if settings.workload == "known", do: spawn(Known, :run, [])

    try do
      targets = targets(busy)
      start = now()

      {counts, gaps} =
        observe(targets, start + settings.duration_ms, settings.interval_ms, %{}, 0, 0)

      stacks =
        for {{owner, frames}, count} <- counts do
          %{process: owner, count: count, frames: frames, truncated: length(frames) >= @depth}
        end

      known =
        Enum.sum_by(stacks, fn stack ->
          if Enum.any?(stack.frames, &String.contains?(&1.symbol, "Known.mix/2")),
            do: stack.count,
            else: 0
        end)

      %{
        status: :captured,
        samples: Enum.sum(Map.values(counts)),
        gaps: gaps,
        elapsed_ms: now() - start,
        stacks: Enum.sort_by(stacks, &(-&1.count)),
        known: %{recovered: known > 0, samples: known},
        limitations: [
          "Only processes observed running are sampled. A sample is not CPU time.",
          "At most 64 owners, 32 frames per stack and 256 observations. Short calls and native internals can be missed."
        ]
      }
    after
      if busy, do: Process.exit(busy, :kill)
      :erlang.system_flag(:backtrace_depth, previous)
    end
  end

  defp targets(busy) do
    named =
      for name <- Process.registered(),
          String.starts_with?(Atom.to_string(name), ["Elixir.Wyram.", "stacks_test_"]),
          pid = Process.whereis(name),
          is_pid(pid),
          pid != self(),
          do: {pid, inspect(name)}

    regions =
      Registry.select(Wyram.Engine.RegionRegistry, [{{:"$1", :"$2", :_}, [], [{{:"$2", :"$1"}}]}])

    known = if busy, do: [{busy, "known"}], else: []

    Enum.take(
      known ++ named ++ Enum.map(regions, fn {pid, key} -> {pid, "Region " <> inspect(key)} end),
      64
    )
  end

  defp observe(targets, deadline, interval, counts, n, gaps) do
    {counts, n, gaps} =
      Enum.reduce(targets, {counts, n, gaps}, fn {pid, owner}, {acc, num, lost} ->
        case Process.info(pid, [:status, :current_stacktrace]) do
          [status: :running, current_stacktrace: [_ | _] = stack] when num < @max_samples ->
            key = {owner, stack |> Enum.map(&frame/1) |> Enum.reverse()}
            {Map.update(acc, key, 1, &(&1 + 1)), num + 1, lost}

          nil ->
            {acc, num, lost + 1}

          _ ->
            {acc, num, lost}
        end
      end)

    if now() >= deadline or n >= @max_samples do
      {counts, gaps}
    else
      Process.sleep(interval)
      observe(targets, deadline, interval, counts, n, gaps)
    end
  end

  defp frame({module, function, arity, meta}) do
    size = if is_list(arity), do: length(arity), else: arity

    %{
      symbol: "#{inspect(module)}.#{function}/#{size}",
      file: meta[:file] && to_string(meta[:file]),
      line: meta[:line]
    }
  end

  defp native(nil, _, _), do: unavailable("not_configured")

  defp native(path, id, deadline) do
    cond do
      now() >= deadline ->
        unavailable(if(File.exists?(path <> ".request"), do: "not_listening", else: "timed_out"))

      File.exists?(path <> ".request") and not File.exists?(path <> ".listening") ->
        Process.sleep(30)

        if File.exists?(path <> ".request") and not File.exists?(path <> ".listening"),
          do: unavailable("not_listening"),
          else: native(path, id, deadline)

      true ->
        case File.read(path) do
          {:ok, bytes} -> decode(bytes, path, id, deadline)
          _ -> retry(path, id, deadline)
        end
    end
  end

  defp decode(bytes, path, id, deadline) do
    case Jason.decode(bytes) do
      {:ok, %{"id" => ^id, "status" => "captured", "samples" => n, "stacks" => stacks} = result}
      when is_list(stacks) and n in 0..256 ->
        if Enum.all?(stacks, &valid_stack?/1) and Enum.sum_by(stacks, & &1["count"]) == n,
          do: result,
          else: unavailable("invalid_response")

      {:ok, %{"id" => ^id}} ->
        unavailable("invalid_response")

      _ ->
        retry(path, id, deadline)
    end
  end

  defp valid_stack?(%{"count" => count, "frames" => frames})
       when count in 1..256 and is_list(frames) do
    length(frames) in 1..64 and
      Enum.all?(frames, fn
        %{"symbol" => sym} -> is_nil(sym) or is_binary(sym)
        _ -> false
      end)
  end

  defp valid_stack?(_), do: false

  defp retry(path, id, deadline) do
    Process.sleep(15)
    native(path, id, deadline)
  end

  defp now, do: System.monotonic_time(:millisecond)
  defp unavailable(why), do: %{status: :unavailable, reason: why}
end
