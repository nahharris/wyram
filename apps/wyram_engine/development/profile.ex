defmodule Wyram.Engine.Profile do
  @moduledoc """
  A short, single-owner capture. Process status is sampled, not inferred from
  a slow reply. Probe latency overlaps those samples. A private OTP trace
  session observes collections without changing another profiler's flags.
  """
  alias Wyram.Engine.{Characters, ClientPort, StreamSupervisor}

  @owners %{"characters" => Characters, "client" => ClientPort}
  @states ~w(running runnable waiting suspended garbage_collecting exiting unavailable)a

  def run(request) do
    duration = Map.get(request, "duration_ms", 120)
    name = Map.get(request, "owner", "characters")

    if duration in 50..1000 and (name == "workload" or is_map_key(@owners, name)) do
      # Keep late receipts out of the control socket process.
      task = Task.Supervisor.async_nolink(StreamSupervisor, fn -> capture(name, duration) end)

      case Task.yield(task, 2000) || Task.shutdown(task, :brutal_kill) do
        {:ok, result} -> result
        _ -> %{ok: false, error: "profile_unavailable"}
      end
    else
      %{ok: false, error: "invalid_request"}
    end
  end

  defp target("workload") do
    {:ok, pid} = Task.Supervisor.start_child(StreamSupervisor, &workload/0)
    pid
  end

  defp target(name), do: Process.whereis(@owners[name])

  # A reproducible stall on an isolated supervised child. Never suspend a
  # game process. The message sits in the queue while the child is waiting.
  defp workload do
    receive do
      :start ->
        Process.sleep(35)
        :erlang.garbage_collect()

        receive do
          {:"$gen_cast", {:profile_ping, from}} -> send(from, {:ping, now()})
        after
          1000 -> :ok
        end

        burn(now() + 15_000)
    after
      1000 -> :ok
    end
  end

  defp burn(deadline) do
    if now() < deadline, do: burn(deadline)
  end

  defp capture(name, duration) do
    case target(name) do
      nil ->
        %{ok: false, error: "owner_unavailable"}

      pid ->
        ref = Process.monitor(pid)
        start = now()

        try do
          session = :trace.session_create(:wyram_profile, self(), [])

          samples =
            try do
              :trace.process(session, pid, true, [:garbage_collection, :monotonic_timestamp])
              if name == "workload", do: send(pid, :start)
              GenServer.cast(pid, {:profile_ping, self()})
              collect(pid, start + duration * 1000, [])
            after
              # Stop the producer before draining. The target may already be gone.
              :trace.session_destroy(session)
            end

          stop = now()
          result = receipts(ref, %{ping: nil, supervision: [], gc: [], omitted: 0})
          report(name, pid, start, stop, samples, result)
        after
          Process.demonitor(ref, [:flush])
        end
    end
  end

  defp collect(pid, deadline, acc) do
    sample =
      case Process.info(pid, [:status, :message_queue_len, :memory, :reductions]) do
        nil ->
          %{status: :unavailable}

        info ->
          %{
            status: info[:status],
            messages: info[:message_queue_len],
            memory_bytes: info[:memory],
            reductions: info[:reductions]
          }
      end

    at = now()

    acc = [
      Map.merge(sample, %{time_us: at, runnable_total: :erlang.statistics(:run_queue)}) | acc
    ]

    if at >= deadline or length(acc) >= 501 do
      Enum.reverse(acc)
    else
      Process.sleep(2)
      collect(pid, deadline, acc)
    end
  end

  defp receipts(ref, result) do
    receive do
      {:ping, at} ->
        receipts(ref, %{result | ping: at})

      {:DOWN, ^ref, :process, _, reason} ->
        event = %{event: :down, reason: if(reason == :normal, do: :normal, else: :abnormal)}
        receipts(ref, %{result | supervision: [event]})

      {:trace_ts, _, _, _, _} when length(result.gc) >= 512 ->
        receipts(ref, %{result | omitted: result.omitted + 1})

      {:trace_ts, _, kind, _, timestamp} ->
        # OTP 29 trace timestamps use nanoseconds even on 10 MHz Windows clocks.
        event = %{
          event: kind,
          time_us: System.convert_time_unit(timestamp, :nanosecond, :microsecond)
        }

        receipts(ref, %{result | gc: [event | result.gc]})
    after
      0 -> result
    end
  end

  defp report(name, pid, start, stop, samples, result) do
    [first | _] = samples
    times = Map.new(@states, &{&1, 0})
    times = %{times | unavailable: first.time_us - start}

    times =
      Enum.zip(samples, tl(samples) ++ [%{time_us: stop}])
      |> Enum.reduce(times, fn {a, b}, totals ->
        Map.update(totals, a.status, b.time_us - a.time_us, &(&1 + b.time_us - a.time_us))
      end)

    replacement = if name != "workload", do: target(name)

    events =
      if replacement && replacement != pid,
        do: result.supervision ++ [%{event: :replacement, pid: inspect(replacement)}],
        else: result.supervision

    %{
      ok: true,
      owner: name,
      pid: inspect(pid),
      time_us: start,
      supervisor:
        if(name == "workload", do: inspect(StreamSupervisor), else: "Wyram.Engine.Supervisor"),
      elapsed_us: stop - start,
      sampled_us: times,
      samples: samples,
      mailbox_us: if(result.ping, do: result.ping - start),
      supervision: events,
      gc: %{
        completed: Enum.count(result.gc, &(&1.event in [:gc_minor_end, :gc_major_end])),
        events: Enum.reverse(result.gc),
        omitted: result.omitted
      },
      schedulers: System.schedulers_online(),
      limitations: [
        "Sampled status estimates elapsed intervals. Short transitions may be missed.",
        "Waiting includes selective receive. Runnable means eligible for scheduling. VM queue depth is shared.",
        "Probe delay includes scheduling. GC events may overlap running samples. Lock ownership and OS preemption unavailable."
      ]
    }
  end

  defp now, do: System.monotonic_time(:microsecond)
end
