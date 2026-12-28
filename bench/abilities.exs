# Cost of one simulation step with 256 creatures, over real native collision.
# Needs no game data, plugins or window: mise run bench:abilities
Code.require_file(Path.join(__DIR__, "metrics.exs"))

# Stand-ins for abilities that do nothing special right now. They implement every callback and keep
# state, so nothing is skipped because it is missing.
modules =
  for number <- 1..15 do
    module = Module.concat(Wyram.Bench.Passive, "N#{number}")

    defmodule module do
      use Wyram.Ability,
        settings: [questions: {0, {:integer, 0, 8}}],
        state: %{held: false, steps: 0}

      @impl true
      def queries(%{settings: %{questions: 0}}), do: %{}
      def queries(turn), do: Map.new(1..turn.settings.questions, &{&1, Query.support(turn)})

      @impl true
      def update(turn),
        do: %{turn | state: %{held: turn.input.rolling, steps: turn.state.steps + 1}}

      @impl true
      def move(%{state: %{held: true}} = turn), do: Turn.move(turn, mode: :held)
      def move(turn), do: turn

      @impl true
      def settle(%{contact: %{landed: true}} = turn),
        do: %{turn | state: %{turn.state | steps: 0}}

      def settle(turn), do: turn
    end

    module
  end

defmodule Wyram.Bench.Careful do
  use Wyram.Ability

  @impl true
  def arrival_queries(turn), do: %{floor: Query.support(turn, from: turn.arrival.position)}

  @impl true
  def arrive(turn), do: if(turn.answers.floor.grounded, do: turn, else: Turn.stay(turn))
end

defmodule Wyram.Bench.Abilities do
  alias Wyram.Bench.Metrics
  alias Wyram.Character.{Input, Step}

  @creatures 256
  @warmup 100

  def terrain do
    ground = :binary.copy(<<1::little-16>>, 4096)
    air = :binary.copy(<<0>>, 8192)

    chunks =
      for x <- -1..4, y <- -1..0, z <- -1..4, do: {{x, y, z}, if(y < 0, do: ground, else: air)}

    fn queries ->
      Process.put(:calls, Process.get(:calls, 0) + 1)
      Wyram.Engine.Native.sweep_bodies(chunks, queries)
    end
  end

  # Every creature runs in its own small circle, so it stays grounded, moving and on the terrain.
  def measure(build, samples, input \\ %{}) do
    terrain = terrain()

    creatures =
      for n <- 0..(@creatures - 1),
          do: {n, %{build.({2.5 + rem(n, 16) * 4, 0.0, 2.5 + div(n, 16) * 4}) | grounded: true}}

    warm =
      Enum.reduce(1..@warmup, creatures, fn n, all ->
        all |> step(n, terrain, input) |> elem(1)
      end)

    Process.put(:calls, 0)

    {_, times} =
      Enum.reduce(1..samples, {warm, []}, fn n, {all, times} ->
        {time, all} = step(all, @warmup + n, terrain, input)
        {all, [time / 1000 | times]}
      end)

    Map.put(Metrics.summary(times), :native_calls_per_step, Process.get(:calls) / samples)
  end

  def step(creatures, number, terrain, input) do
    run = %{Input.idle() | forward: 1.0, running: true, yaw: rem(number, 63) * 0.1}
    input = Map.merge(run, input)
    entries = Enum.map(creatures, fn {id, creature} -> {id, creature, input} end)
    {time, {:ok, next}} = :timer.tc(fn -> Step.advance(entries, terrain) end)
    true = map_size(next) == @creatures
    {time, Map.to_list(next)}
  end
end

alias Wyram.Ability.{Fly, Jump, Walk}
alias Wyram.Bench.Abilities
alias Wyram.Character.{Body, Definition, State}

passive = fn count, questions ->
  modules
  |> Enum.take(count)
  |> Enum.zip(questions)
  |> Enum.map(fn {m, q} -> struct!(m, questions: q) end)
end

able = fn abilities -> &State.new(%Body{}, abilities, &1) end
none = List.duplicate(0, 14)
samples = System.get_env("WYRAM_BENCH_SAMPLES", "200") |> String.to_integer()

cases = [
  {"all built-in abilities", able.([%Fly{} | Definition.player().abilities]), samples},
  # A press of the key that lasts, and a look at the ground, which the hook holds on.
  {"all built-in abilities, hooks attached", able.([%Fly{} | Definition.player().abilities]),
   samples, %{gadget_request: 1, pitch: -0.7}},
  {"jump and walk", able.([%Jump{}, %Walk{}]), samples},
  {"nine abilities", able.(passive.(7, none) ++ [%Jump{}, %Walk{}]), samples},
  {"nine abilities, eight questions",
   able.(passive.(7, [2 | List.duplicate(1, 6)]) ++ [%Jump{}, %Walk{}]), samples},
  {"nine abilities, one arrival question",
   able.([struct!(Wyram.Bench.Careful) | passive.(6, none)] ++ [%Jump{}, %Walk{}]), samples},
  {"sixteen abilities, 112 questions",
   able.(passive.(14, List.duplicate(8, 14)) ++ [%Jump{}, %Walk{}]), div(samples, 8)}
]

if output = System.get_env("WYRAM_DENSE_OUTPUT") do
  Code.require_file("dense.exs", __DIR__)
  Wyram.Bench.Dense.run(cases, output)
else
  IO.puts("256 grounded, running creatures; milliseconds per step")

  results =
    for entry <- cases do
      [name | arguments] = Tuple.to_list(entry)

      result =
        Task.async(fn -> apply(Abilities, :measure, arguments) end) |> Task.await(:infinity)

      IO.puts(
        String.pad_trailing(name, 42) <>
          "median #{:erlang.float_to_binary(result.p50_ms, decimals: 2)}  " <>
          "p95 #{:erlang.float_to_binary(result.p95_ms, decimals: 2)}  " <>
          "native calls #{round(result.native_calls_per_step)}"
      )

      {name, result}
    end

  if output = System.get_env("WYRAM_BENCH_OUTPUT") do
    File.mkdir_p!(Path.dirname(output))
    File.write!(output, Jason.encode!(Map.new(results)))
  end
end
