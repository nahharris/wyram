Code.require_file("../bench/soak.exs", __DIR__)
alias Wyram.Bench.Soak

# Compare identical starting and ending allocation sizes after reuse with
# an accumulating 2 MiB per lap, and refuse to judge a partial or lossy run.
reuse = for n <- 1..12, do: %{gpu_handles: 100_000_000 + rem(n, 2), beam: 123}
growing = for n <- 1..12, do: %{gpu_handles: 100_000_000 + n * 2_097_152, beam: 123}
%{verdict: :stable_reuse} = Soak.report(reuse, 12, 2, 0)
%{verdict: :growth} = Soak.report(growing, 12, 2, 0)
%{verdict: :incomplete} = Soak.report(tl(growing), 12, 2, 0)
%{verdict: :incomplete} = Soak.report(reuse, 12, 2, 1)
%{verdict: :incomplete} = Soak.report(reuse, 12, 0, 0)
%{verdict: :incomplete} = Soak.report([%{hd(reuse) | beam: nil} | tl(reuse)], 12, 2, 0)

%{verdict: :unstable} =
  Soak.report(List.replace_at(reuse, 7, %{hd(reuse) | beam: 90_000_000}), 12, 2, 0)
