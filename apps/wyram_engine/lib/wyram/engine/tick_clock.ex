defmodule Wyram.Engine.TickClock do
  @moduledoc """
  Absolute deadlines for fixed-step owners.

  Relative timers add every late wake to the next interval, so a 20 ms step runs
  at about 30 ms on Windows. Deadlines keep the average rate exact.
  """

  @max_lag_ms 100

  @doc "First deadline one interval from now, in monotonic milliseconds."
  @spec start(pos_integer()) :: integer()
  def start(interval), do: schedule(now() + interval)

  @doc "Schedules and returns the deadline that follows `deadline`."
  @spec advance(integer(), pos_integer()) :: integer()
  def advance(deadline, interval), do: deadline |> next(now(), interval) |> schedule()

  @doc "Short stalls catch up; beyond that the lost time is dropped, not fast-forwarded."
  @spec next(integer(), integer(), pos_integer()) :: integer()
  def next(deadline, now, interval) when now - deadline > @max_lag_ms, do: now + interval
  def next(deadline, _now, interval), do: deadline + interval

  defp schedule(deadline) do
    Process.send_after(self(), :tick, deadline, abs: true)
    deadline
  end

  defp now, do: System.monotonic_time(:millisecond)
end
