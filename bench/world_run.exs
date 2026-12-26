defmodule Wyram.Bench.WorldRun do
  @moduledoc """
  The route, the numbers and the comparison of the world run.

  `bench/world_route.exs` plays the route in the real game and `bench/compare.exs`
  compares two of its results. `docs/benchmarking.md` explains every number.
  """
  alias Wyram.Bench.Metrics

  @kind "world_run"
  @schema 1

  # Free air above hills near the coast.
  @seed 2026
  @place {896.5, 768.5}
  @start 120
  # The game starts here, too far away to share any terrain with the place.
  @away {4992.5, 768.5}
  @climb 96
  # Every flight ends in the middle of a chunk. At a border, it is chance whether the next
  # chunks are asked for in time to be counted.
  @sideways 152
  @rings 3
  @near 11

  # Just above a dense canopy on the Surface of seed 2026.
  @woodland {1096.5, 1640.5}
  @flights ~w(rest up down sideways woodland_rest woodland_turn)

  # How far two runs of the same version may lie apart: a share of the older value, and
  # an amount that always counts as equal. The documentation tells how they were found.
  # The first ending that fits a name counts.
  @spread [
    {"started_ms", 0.25, 100},
    {"first_frame_ms", 0.50, 2_000},
    {"startup.drawn_ms", 0.50, 2_000},
    {"undrawn_ms", 0.25, 50},
    {"drawn_ms", 0.25, 300},
    {"memory_mb", 0.06, 20},
    {"frame_p50_ms", 0.12, 0.2},
    {"frame_p95_ms", 0.20, 0.5},
    {"frame_p99_ms", 0.30, 1.0},
    {"gpu_p50_ms", 0.12, 0.2},
    {"gpu_missing_percent", 0.0, 5},
    {"undrawn_columns", 0.0, 0},
    {"waiting_columns", 0.15, 50}
  ]

  def kind, do: @kind
  def schema, do: @schema

  @doc "Everything that two runs must share to be compared."
  def workload(scene \\ "flight")

  def workload("woodland") do
    %{
      seed: @seed,
      place: Tuple.to_list(@woodland),
      away: Tuple.to_list(@away),
      start: 76,
      turn_ms: 5_000,
      near: @near,
      rings: @rings
    }
  end

  def workload("flight") do
    {x, z} = @place

    %{
      seed: @seed,
      place: [x, z],
      away: Tuple.to_list(@away),
      start: @start,
      climb: @climb,
      sideways: @sideways,
      near: @near,
      rings: @rings
    }
  end

  @doc "Where the flight goes. A world too low for it gets a shorter climb near its top."
  @spec route({integer(), integer()}, String.t()) :: map()
  def route(bounds, scene \\ "flight")

  def route(_, "woodland") do
    {x, z} = @woodland
    {away_x, away_z} = @away
    workload = workload("woodland")
    %{away: %{x: away_x, z: away_z}, x: x, z: z, start: workload.start, turn_ms: workload.turn_ms}
  end

  def route({_low, high}, "flight") do
    {x, z} = @place
    {away_x, away_z} = @away
    top = min(@start + @climb, high - 8)

    %{
      away: %{x: away_x, z: away_z},
      x: x,
      z: z,
      start: min(@start, top - 32),
      top: top,
      sideways: @sideways
    }
  end

  @doc """
  Turns captured frames into numbers. `marks` lists when each phase began, as
  milliseconds since 1970, and ends with the end of the run.
  """
  @spec summary([map()], [{String.t(), number()}]) :: %{String.t() => number()}
  def summary(frames, marks) do
    lost = List.last(frames)["dropped_samples"]
    if lost > 0, do: raise("the capture lost #{lost} frames")

    # Align before splitting phases. A result often arrives across a boundary.
    receipts =
      for frame <- frames,
          receipt <- frame["timing_results"] || [],
          into: %{},
          do: {receipt["frame_id"], receipt}

    frames =
      Enum.map(frames, fn
        %{"timing_results" => _, "frame_id" => id} = frame ->
          receipt = receipts[id]

          frame
          |> Map.put("gpu_render_ms", receipt["render_ms"])
          |> Map.put("pass_times", pass_times(receipt))

        legacy ->
          legacy
      end)

    marks
    |> Enum.zip(tl(marks))
    |> Enum.flat_map(fn {{phase, from}, {_, to}} ->
      inside = Enum.filter(frames, &(&1["at_ms"] >= from and &1["at_ms"] < to))
      if inside == [], do: raise("no frames were captured while #{phase}")

      for {name, value} <- phase(phase, inside, from), do: {"#{phase}.#{name}", value}
    end)
    |> Map.new()
  end

  # A partial receipt may contain good stamps, but including them would
  # compare different sets of frames. Repeated labels share one frame budget.
  defp pass_times(%{"status" => "ready", "passes" => [_ | _] = passes}) do
    Enum.reduce_while(passes, %{}, fn
      %{"name" => name, "ms" => ms}, totals when is_binary(name) and is_number(ms) ->
        {:cont, Map.update(totals, name, ms, &(&1 + ms))}

      _, _ ->
        {:halt, nil}
    end)
  end

  defp pass_times(_), do: nil

  defp pass_metrics(frames) do
    samples = for %{"pass_times" => times} when is_map(times) <- frames, do: times

    medians =
      samples
      |> Enum.flat_map(&Map.to_list/1)
      |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
      |> Enum.map(fn {name, times} ->
        {"pass.#{name}.gpu_p50_ms", Metrics.percentile(times, 50)}
      end)

    missing = (length(frames) - length(samples)) * 100 / length(frames)
    [{"gpu_missing_percent", missing} | medians]
  end

  @doc "Whether a frame showed everything around the player as it should be."
  def finished?(frame), do: frame["waiting_columns"] == 0 and near_finished?(frame)

  @doc "Whether a frame shows the column where the flight begins."
  def arrived?(frame, place \\ @place) do
    {x, z} = place
    frame["column"] == [floor(x / 16), floor(z / 16)]
  end

  @doc "What the player of the run asked for before it flies: nothing."
  def grounded, do: %{requests: 0, waited: 0}

  @doc """
  Asks for flight in one tick of the run. Each request switches flight on or off, so nothing
  more is asked while the player flies. One that had no answer after five ticks was lost,
  because the ground was not loaded.
  """
  def ask_to_fly(asked, :fly), do: %{asked | waited: 0}
  def ask_to_fly(%{waited: 0} = asked, _), do: %{requests: asked.requests + 1, waited: 5}
  def ask_to_fly(asked, _), do: %{asked | waited: asked.waited - 1}

  defp near_finished?(frame),
    do:
      frame["waiting_near_columns"] == 0 and frame["dirty_chunks"] == 0 and
        frame["in_flight"] == 0

  defp phase("startup", frames, from) do
    [
      {"first_frame_ms", hd(frames)["at_ms"] - from},
      {"drawn_ms", first("startup", frames, &finished?/1) - from}
    ]
  end

  defp phase(phase, frames, from) when phase in ["loading", "woodland_loading"] do
    # The first frames after the teleport still show the old place.
    place = if phase == "loading", do: @place, else: @woodland
    frames = Enum.filter(frames, &arrived?(&1, place))

    [
      {"near_drawn_ms", first("loading", frames, &near_finished?/1) - from},
      {"drawn_ms", first("loading", frames, &finished?/1) - from}
    ]
  end

  defp phase("catch_up", frames, from),
    do: [{"drawn_ms", first("catch_up", frames, &finished?/1) - from}]

  defp phase(phase, frames, _from) when phase in @flights do
    times = Enum.map(frames, & &1["frame_ms"])
    undrawn = Enum.filter(frames, &((&1["undrawn_columns"] || 0) > 0))

    gpu =
      case for %{"gpu_render_ms" => time} when is_number(time) <- frames, do: time do
        [] -> []
        times -> [{"gpu_p50_ms", Metrics.percentile(times, 50)}]
      end

    [
      {"frame_p50_ms", Metrics.percentile(times, 50)},
      {"frame_p95_ms", Metrics.percentile(times, 95)},
      {"frame_p99_ms", Metrics.percentile(times, 99)},
      {"undrawn_columns", most(frames, "undrawn_columns")},
      {"undrawn_ms", undrawn |> Enum.map(& &1["frame_ms"]) |> Enum.sum()},
      {"waiting_columns", most(frames, "waiting_columns")}
    ] ++ gpu ++ pass_metrics(frames)
  end

  defp first(phase, frames, done?) do
    case Enum.find(frames, done?) do
      nil -> raise "#{phase} never finished; last frame: #{inspect(List.last(frames))}"
      frame -> frame["at_ms"]
    end
  end

  defp most(frames, field), do: frames |> Enum.map(&(&1[field] || 0)) |> Enum.max()

  @doc "Names what got worse or better by more than two runs of one version usually differ."
  @spec compare(map(), map()) :: %{
          rows: [{String.t(), number(), number(), :worse | :better | :same}],
          worse: [String.t()],
          better: [String.t()],
          warnings: [String.t()]
        }
  def compare(old, new) do
    {before, now} = {old["metrics"], new["metrics"]}

    rows =
      for name <- before |> Map.keys() |> Enum.sort(), is_map_key(now, name) do
        {name, before[name], now[name], verdict(name, before[name], now[name])}
      end

    names = fn wanted -> for {name, _, _, ^wanted} <- rows, do: name end
    warnings = warnings(old, new)
    %{rows: rows, worse: names.(:worse), better: names.(:better), warnings: warnings}
  end

  @doc "A number with as many digits as are useful."
  def show(value) when is_float(value) and value < 100,
    do: :erlang.float_to_binary(value, decimals: 2)

  def show(value), do: value |> round() |> to_string()

  defp verdict(name, old, new) do
    {_, share, amount} =
      Enum.find(@spread, fn {ending, _, _} -> String.ends_with?(name, ending) end)

    allowed = max(old * share, amount)

    cond do
      new - old > allowed -> :worse
      old - new > allowed -> :better
      true -> :same
    end
  end

  defp warnings(old, new) do
    different =
      for part <- ["computer", "workload"],
          {key, value} <- old[part],
          new[part][key] != value,
          do: "#{part} differs in #{key}: #{inspect(value)} and #{inspect(new[part][key])}"

    busy =
      for {result, which} <- [{old, "first"}, {new, "second"}],
          result["busy"],
          do: "the computer was busy with other work during the #{which} run"

    lost =
      for {one, other, which} <- [{old, new, "second"}, {new, old, "first"}],
          name <- Map.keys(one["metrics"]) -- Map.keys(other["metrics"]),
          do: "the #{which} result lacks #{name}"

    different ++ busy ++ lost
  end
end
