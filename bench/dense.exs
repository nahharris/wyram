defmodule Wyram.Bench.Dense do
  @moduledoc "Version 1 uses the same circles and native collision as bench:abilities."
  alias Wyram.Bench.Abilities
  alias Wyram.Character.Profile

  def run(cases, output) do
    [level, warmup, count, variant] = System.argv()
    level = Map.fetch!(%{"minimal" => nil, "summary" => :summary, "deep" => :deep}, level)
    warmup = String.to_integer(warmup)
    count = String.to_integer(count)

    index =
      Map.fetch!(
        %{"nine" => 3, "questions" => 4, "arrival" => 5, "builtins" => 0, "pair" => 2},
        variant
      )

    {name, build, _} = Enum.fetch!(cases, index)

    start = now()
    terrain = Abilities.terrain()

    bodies =
      for n <- 0..255 do
        position = {2.5 + rem(n, 16) * 4, 0.0, 2.5 + div(n, 16) * 4}
        {n, %{build.(position) | grounded: true}}
      end

    abilities = Enum.map(elem(hd(bodies), 1).abilities, & &1.ability)
    if variant == "nine", do: 9 = length(abilities)
    ready = now()
    {warm, _} = play(bodies, 1..warmup//1, level, terrain)
    Process.put(:calls, 0)
    steady = now()
    {final, samples} = play(warm, (warmup + 1)..(warmup + count), level, terrain)
    drain = now()

    true =
      length(final) == 256 and
        Enum.all?(final, fn {_, body} ->
          not body.unavailable and body.sequence == warmup + count and
            not Enum.any?(body.abilities, & &1.failed)
        end)

    calls = Process.get(:calls)

    parity = %{
      final_sha256: digest(final),
      warm_sha256: digest(warm),
      native_batches: calls,
      completed: length(final)
    }

    times = Enum.map(samples, &elem(&1, 0))
    median = Enum.at(Enum.sort(times), div(count - 1, 2))

    report = %{
      version: 1,
      scenario: "abilities",
      settings: %{
        variant: name,
        abilities: abilities,
        creatures: 256,
        warmup: warmup,
        steps: count,
        path: "grounded circles, yaw 0.1 every step modulo 63",
        seed: 0
      },
      startup_ms: ready - start,
      drain_ms: now() - drain,
      samples_ms: times,
      parity: parity,
      dropped: 0,
      details: %{
        warmup_ms: steady - ready,
        level: level || :minimal,
        median_ms: median,
        budget_ms: if(variant == "nine", do: 5),
        within_budget: if(variant == "nine" and is_nil(level), do: median <= 5.0),
        profiles: Enum.map(samples, &elem(&1, 1))
      },
      limitations: [
        "One simulation step only, excluding input construction, streaming and presentation. No FPS inference.",
        "Callback wall times include clock overhead. Batch time includes native boundary costs. Only the minimal nine-ability run judges the budget."
      ]
    }

    File.write!(output, Jason.encode!(report), [:exclusive])
  end

  defp play(bodies, range, level, terrain) do
    Enum.map_reduce(range, bodies, fn n, current ->
      run = fn -> Abilities.step(current, n, terrain, %{}) end

      {{us, next}, profile} =
        if level do
          {result, [record]} = Profile.record(level, run)
          {result, record}
        else
          {run.(), nil}
        end

      {{us / 1000, profile}, next}
    end)
    |> then(fn {samples, final} -> {final, samples} end)
  end

  defp digest(bodies) do
    bytes = :erlang.term_to_binary(Enum.sort(bodies), [:deterministic])
    :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)
  end

  defp now, do: System.monotonic_time(:microsecond) / 1000
end
