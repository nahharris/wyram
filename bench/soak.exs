defmodule Wyram.Bench.Soak do
  @moduledoc """
  Compare retained bytes at equivalent, fully drained checkpoints. A spike
  during streaming is expected. Persistent growth must survive three windows.
  """

  @minimum 12
  @budgets %{gpu_handles: 8 * 1024 * 1024, beam: 32 * 1024 * 1024}

  def report(rows, requested, warmup, dropped) do
    complete =
      length(rows) == requested and requested >= @minimum and warmup >= 2 and dropped == 0

    counters =
      Map.new(@budgets, fn {key, budget} ->
        values = Enum.map(rows, & &1[key])
        {key, check(values, budget, complete)}
      end)

    labels = Enum.map(counters, fn {_, counter} -> counter.verdict end)

    verdict =
      cond do
        not complete or :incomplete in labels -> :incomplete
        :growth in labels -> :growth
        :unstable in labels -> :unstable
        true -> :stable_reuse
      end

    %{verdict: verdict, minimum_cycles: @minimum, minimum_warmup: 2, counters: counters}
  end

  defp check(values, budget, complete) do
    if complete and Enum.all?(values, &(is_integer(&1) and &1 >= 0)) do
      n = div(length(values), 3)
      early = values |> Enum.take(n) |> median()
      middle = values |> Enum.drop(n) |> Enum.drop(-n) |> median()
      late = values |> Enum.take(-n) |> median()
      delta = late - early

      verdict =
        cond do
          delta > budget and early < middle and middle < late -> :growth
          Enum.max(values) - early > budget -> :unstable
          true -> :stable_reuse
        end

      %{
        verdict: verdict,
        budget_bytes: budget,
        window_medians: [early, middle, late],
        delta_bytes: delta,
        high_water_bytes: Enum.max(values)
      }
    else
      %{verdict: :incomplete, budget_bytes: budget}
    end
  end

  defp median(values), do: Enum.at(Enum.sort(values), div(length(values), 2))
end
