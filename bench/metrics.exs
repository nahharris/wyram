defmodule Wyram.Bench.Metrics do
  @moduledoc "Small, dependency-free summaries for repeatable local benchmarks."

  def summary([_ | _] = samples) do
    %{
      samples_ms: samples,
      p50_ms: percentile(samples, 50),
      p95_ms: percentile(samples, 95),
      mean_ms: Enum.sum(samples) / length(samples)
    }
  end

  @doc "The smallest sample that is not exceeded by `percent` of them."
  def percentile([_ | _] = samples, percent) when percent in 1..100,
    do: samples |> Enum.sort() |> Enum.at(ceil(length(samples) * percent / 100) - 1)
end
