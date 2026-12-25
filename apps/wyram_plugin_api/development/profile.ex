defmodule Wyram.Character.Profile do
  @moduledoc """
  Opt-in, process-local step measurements. A terrain batch nested in
  Query.answer is charged only to the batch. The residual includes decoding,
  validation and the observer itself. Use unprofiled steps for budget checks.
  """
  require Logger

  @sink :wyram_step_profile
  @step {__MODULE__, :active}
  @records {__MODULE__, :records}
  @zero %{ns: 0, calls: 0}

  def level do
    case Process.get(@sink) do
      {level, _} -> level
      nil -> nil
    end
  end

  def collect(level, sink) when level in [:summary, :deep] and is_function(sink, 1) do
    Process.put(@sink, {level, sink})
    :ok
  end

  def stop do
    Process.delete(@sink)
    :ok
  end

  def record(level, work) do
    previous = Process.get(@sink)
    old = Process.put(@records, [])

    try do
      collect(level, &Process.put(@records, [&1 | Process.get(@records)]))
      result = work.()
      {result, Enum.reverse(Process.get(@records))}
    after
      restore(@sink, previous)
      restore(@records, old)
    end
  end

  defp restore(key, nil), do: Process.delete(key)
  defp restore(key, value), do: Process.put(key, value)

  def step(entries, work) do
    {level, sink} = Process.get(@sink)

    old =
      Process.put(@step, %{
        version: 1,
        level: level,
        creatures: length(entries),
        batch: Map.put(@zero, :items, 0),
        answer: Map.put(@zero, :questions, 0),
        callbacks: %{},
        read: @zero
      })

    try do
      {elapsed, result} = time(work)
      report = finish(Process.get(@step))
      emit(sink, Map.merge(report, %{step_ns: elapsed, completed: match?({:ok, _}, result)}))
      result
    after
      restore(@step, old)
    end
  end

  defp emit(sink, report) do
    sink.(report)
  catch
    kind, reason ->
      stop()
      Logger.warning("Profile receiver failed (#{kind}): #{inspect(reason)}")
  end

  defp finish(%{level: :summary} = report),
    do: Map.merge(report, %{callback: nil, callbacks: nil, read: nil})

  defp finish(report) do
    callbacks =
      for {{ability, phase}, count} <- Enum.sort(report.callbacks),
          do: Map.merge(count, %{ability: ability, phase: phase})

    total =
      Enum.reduce(callbacks, @zero, fn count, sum ->
        %{ns: count.ns + sum.ns, calls: count.calls + sum.calls}
      end)

    Map.merge(report, %{callback: total, callbacks: callbacks})
  end

  def measure(:answer, [], work), do: work.()

  def measure(:answer, queries, work) do
    before = Process.get(@step).batch.ns
    {ns, value} = time(work)
    profile = Process.get(@step)
    exclusive = ns - (profile.batch.ns - before)
    answer = profile.answer |> add(exclusive) |> Map.update!(:questions, &(&1 + length(queries)))
    Process.put(@step, %{profile | answer: answer})
    value
  end

  def measure(:batch, batch, work) do
    {ns, value} = time(work)
    profile = Process.get(@step)
    count = profile.batch |> add(ns) |> Map.update!(:items, &(&1 + length(batch)))
    Process.put(@step, %{profile | batch: count})
    value
  end

  def measure(:callback, key, work) do
    {ns, value} = time(work)
    profile = Process.get(@step)
    callbacks = Map.update(profile.callbacks, key, add(@zero, ns), &add(&1, ns))
    Process.put(@step, %{profile | callbacks: callbacks})
    value
  end

  def measure(:read, _, work) do
    {ns, value} = time(work)
    profile = Process.get(@step)
    Process.put(@step, %{profile | read: add(profile.read, ns)})
    value
  end

  defp add(count, ns), do: %{count | ns: count.ns + ns, calls: count.calls + 1}

  defp time(fun) do
    start = System.monotonic_time(:nanosecond)
    value = fun.()
    {System.monotonic_time(:nanosecond) - start, value}
  end

  def overhead(n) when n in 1..100_000 do
    {_, [record]} =
      record(:deep, fn ->
        step([], fn ->
          for _ <- 1..n, do: measure(:callback, {__MODULE__, :empty}, fn -> :ok end)
        end)
      end)

    %{floor_ns: record.callback.ns / n, cost_ns: record.step_ns / n}
  end
end
