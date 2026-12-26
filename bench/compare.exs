# Compares two results of `mise run bench` or two of `mise run bench:world`.
Code.require_file("metrics.exs", __DIR__)
Code.require_file("world_run.exs", __DIR__)
alias Wyram.Bench.WorldRun

[baseline_path, candidate_path] = System.argv()
baseline = baseline_path |> File.read!() |> Jason.decode!()
candidate = candidate_path |> File.read!() |> Jason.decode!()
world? = baseline["kind"] == WorldRun.kind()
schema = if world?, do: WorldRun.schema(), else: 2

if baseline["kind"] != candidate["kind"] or baseline["schema"] != schema or
     candidate["schema"] != schema,
   do: raise("the results come from different benchmarks or from an older version of them")

IO.puts("baseline: #{baseline["commit"]} (#{baseline["timestamp_utc"]})")
IO.puts("candidate: #{candidate["commit"]} (#{candidate["timestamp_utc"]})")

change = fn old, new ->
  if old > 0, do: "#{Float.round((new / old - 1) * 100, 1)}%", else: "n/a"
end

if world? do
  result = WorldRun.compare(baseline, candidate)

  width =
    Enum.reduce(result.rows, 28, fn {name, _, _, _}, width ->
      max(width, String.length(name) + 2)
    end)

  for {name, old, new, verdict} <- result.rows do
    values = String.pad_trailing("#{WorldRun.show(old)} -> #{WorldRun.show(new)}", 22)
    note = if verdict == :same, do: "", else: "  #{verdict}"
    IO.puts("#{String.pad_trailing(name, width)}#{values}#{change.(old, new)}#{note}")
  end

  Enum.each(result.warnings, &IO.puts("warning: #{&1}"))
  if result.better != [], do: IO.puts("Better: #{Enum.join(result.better, ", ")}")

  if result.worse == [],
    do: IO.puts("Nothing got worse by more than the usual spread."),
    else: IO.puts("Worse: #{Enum.join(result.worse, ", ")}")
else
  if baseline["workload"] != candidate["workload"], do: IO.puts("warning: workloads differ")

  for metric <- ["serial_chunks", "parallel_chunks", "warm_block_read", "block_edit"] do
    old = baseline["metrics"][metric]["p50_ms"]
    new = candidate["metrics"][metric]["p50_ms"]

    IO.puts(
      "#{metric}: #{Float.round(old * 1.0, 3)} -> #{Float.round(new * 1.0, 3)} ms (#{change.(old, new)})"
    )
  end
end
