# World update stress: construction, liquid flow, drainage and demolition across a region
# boundary, repeated in cycles. Run it through scripts/measure-world.ps1.
#
# Obligation, for whoever compares these numbers: a cycle is timed only if
#   1. every construction edit was acknowledged and the whole site reads back as built,
#   2. water settled at exactly the expected levels on both sides of the boundary,
#   3. removing the sources left no liquid and no pending liquid work,
#   4. demolition returned the site to the air it started as.
# The expected cells are stated from the channel's shape, not from the flow rules' code.
# A run that fails any of these stops without writing a result, so cost is never compared
# over outcomes that differ. A run that does nothing fails too: 1 and 2 need blocks present.
Code.require_file(Path.join(__DIR__, "metrics.exs"))

alias Wyram.Bench.Metrics
alias Wyram.Engine.{LiquidSimulation, PluginManager, World}

env = &System.fetch_env!("WYRAM_WORLD_UPDATES_" <> &1)
output = env.("OUTPUT")
level = env.("LEVEL")
warmup = env.("WARMUP") |> String.to_integer()
sample_count = env.("SAMPLES") |> String.to_integer()
lanes = env.("LANES") |> String.to_integer()
timeout_ms = env.("TIMEOUT_MS") |> String.to_integer()
true = level in ["minimal", "summary", "deep"]
true = warmup >= 0 and sample_count >= 1 and lanes in 1..6 and timeout_ms >= 100
poll_ms = 10

fail = fn stage, reason ->
  IO.puts(:stderr, Jason.encode!(%{scenario: "world", failed: stage, reason: reason}))
  System.halt(1)
end

blocks = PluginManager.placeable()
water = Map.fetch!(blocks, "wyram:water")
stone = Map.fetch!(blocks, "wyram:stone")
liquids = PluginManager.liquids()
max_level = liquids[water].max_level

# The channel runs along x and crosses the region boundary at x = 64. A region is 64 blocks
# wide, so the lanes, 8 blocks apart in z, all lie in the same two regions.
west = 56
east = 70
source_x = 60
z_base = 500
lane_zs = for lane <- 0..(lanes - 1), do: z_base - 8 * lane
interior_xs = (west + 1)..(east - 1)
true = Integer.floor_div(source_x, 64) != Integer.floor_div(east, 64)
regions = [{0, 7}, {1, 7}]
region_chunks = [{3, 31}, {4, 31}]

true =
  Enum.all?(lane_zs, &(Integer.floor_div(Integer.floor_div(&1 - 2, 16), 4) == 7)) and
    Integer.floor_div(Integer.floor_div(z_base + 2, 16), 4) == 7

site = fn y0 ->
  for x <- (west - 1)..(east + 1),
      y <- (y0 - 2)..(y0 + 1),
      z <- (List.last(lane_zs) - 2)..(z_base + 2),
      do: {x, y, z}
end

lane_of = fn z -> Enum.find(lane_zs, &(abs(z - &1) <= 1)) end

# What a built site holds: a stone floor under each lane and a one-block wall around a
# one-block-wide channel. Everything else in the site is air.
built = fn {x, y, z}, y0 ->
  lane = lane_of.(z)

  cond do
    is_nil(lane) or x < west or x > east -> :air
    y == y0 - 1 -> :stone
    y == y0 and (z != lane or x in [west, east]) -> :stone
    true -> :air
  end
end

# What settled water looks like: a source, then one level weaker per block of distance
# along the channel, and nothing past the weakest level.
flowing = fn {x, y, z} = position, y0 ->
  distance = abs(x - source_x)

  cond do
    y != y0 or z not in lane_zs or x not in interior_xs -> built.(position, y0)
    distance == 0 -> {:water, 0}
    distance <= max_level -> {:water, distance}
    true -> :air
  end
end

classify = fn id ->
  liquid = liquids[id]

  cond do
    id == 0 -> :air
    id == stone -> :stone
    id == water -> {:water, 0}
    not is_nil(liquid) and liquid.source == water and not liquid.falling -> {:water, liquid.level}
    true -> {:other, id}
  end
end

now = fn -> System.monotonic_time(:microsecond) / 1000 end

# The simulation handles one message at a time, so reading its state also waits for any
# wake-up it was still handing to a region.
backlog = fn ->
  simulation = :sys.get_state(LiquidSimulation)
  owners = Enum.map(region_chunks, fn {cx, cz} -> World.region_pid(cx, cz) end)
  pending = owners |> Enum.map(&map_size(:sys.get_state(&1).pending)) |> Enum.sum()

  mailbox =
    [Process.whereis(LiquidSimulation) | owners]
    |> Enum.map(fn pid ->
      {:message_queue_len, length} = Process.info(pid, :message_queue_len)
      length
    end)
    |> Enum.sum()

  %{pending: pending, active: map_size(simulation.active), mailbox: mailbox}
end

idle? = &(&1.pending == 0 and &1.active == 0 and &1.mailbox == 0)

cost = fn ->
  pids =
    [self(), Process.whereis(LiquidSimulation)] ++
      Enum.map(region_chunks, fn {cx, cz} -> World.region_pid(cx, cz) end)

  Enum.map(pids, fn pid ->
    info = Process.info(pid, [:reductions, :memory])
    {info[:reductions], info[:memory]}
  end)
end

# Waits for the watched cells to hold what is expected and then for liquid work to run
# out. Summary and deep runs also read the backlog at every poll.
settle = fn watched, expected, stage ->
  started = now.()
  deadline = started + timeout_ms

  Enum.reduce_while(Stream.cycle([nil]), {false, 0, %{pending: 0, active: 0, mailbox: 0}, []}, fn
    _, {matched, quiet, peak, timeline} ->
      matched =
        matched or
          Enum.all?(World.get_blocks(watched), fn {position, id} ->
            classify.(id) == expected.(position)
          end)

      seen = if matched or level != "minimal", do: backlog.()
      quiet = if matched and idle?.(seen), do: quiet + 1, else: 0

      peak =
        if seen,
          do: Map.new(peak, fn {key, value} -> {key, max(value, seen[key])} end),
          else: peak

      timeline =
        if level == "deep" and seen,
          do: [
            [Float.round(now.() - started, 1), seen.pending, seen.active, seen.mailbox] | timeline
          ],
          else: timeline

      cond do
        # Two quiet readings in a row: nothing was on its way between the first and second.
        quiet >= 2 ->
          {:halt, %{peak: peak, timeline: Enum.reverse(timeline)}}

        now.() > deadline ->
          fail.(stage, if(matched, do: "liquid work never ran out", else: "cells never matched"))

        true ->
          Process.sleep(poll_ms)
          {:cont, {matched, quiet, peak, timeline}}
      end
  end)
end

# Reads the whole site, margins included, so a leak or a stray block cannot hide.
verify = fn cells, expected, stage ->
  observed = World.get_blocks(cells)

  wrong =
    for position <- cells, classify.(observed[position]) != expected.(position), do: position

  if wrong != [] do
    [{x, y, z} | _] = wrong
    fail.(stage, "#{length(wrong)} cells differ, first at #{x},#{y},#{z}")
  end

  observed
end

place = fn edits, stage ->
  Enum.each(edits, fn {{x, y, z}, id} ->
    case World.set_block(x, y, z, id) do
      {:ok, _} -> :ok
      other -> fail.(stage, "edit at #{x},#{y},#{z} answered #{inspect(other)}")
    end
  end)

  length(edits)
end

digest = fn observed, y0 ->
  observed
  |> Enum.map(fn {{x, y, z}, id} -> {{x - west, y - y0, z - z_base}, classify.(id)} end)
  |> Enum.sort()
  |> inspect(limit: :infinity)
  |> then(&:crypto.hash(:sha256, &1))
  |> Base.encode16(case: :lower)
end

# The site must start as air, with air around it, so that nothing but this workload acts
# on it. The first candidate height that is clear is used.
%{bounds: {_low, high}} = World.generation()

y0 =
  Enum.find(Enum.map(1..8, &(high - 8 * &1)), fn y ->
    Enum.all?(World.get_blocks(site.(y)), fn {_, id} -> id == 0 end)
  end) || fail.("setup", "no clear site below the top of the world")

cells = site.(y0)
interior = for z <- lane_zs, x <- interior_xs, do: {x, y0, z}

structure =
  Enum.sort_by(
    for(position <- cells, built.(position, y0) == :stone, do: position),
    fn {x, y, z} -> {y, z, x} end
  )

sources = for z <- lane_zs, do: {source_x, y0, z}
empty = fn _ -> :air end
as_built = &built.(&1, y0)
as_flowing = &flowing.(&1, y0)
true = idle?.(backlog.())
{startup_ms, _} = :erlang.statistics(:wall_clock)

phase = fn name, edits, watched, expected ->
  before = cost.()
  started = now.()
  count = place.(edits, name)
  acted = now.()
  settled = settle.(watched, expected, name)
  finished = now.()
  spent = cost.()
  observed = verify.(cells, expected, name)

  %{
    name: name,
    edits: count,
    act_ms: acted - started,
    settle_ms: finished - acted,
    ms: finished - started,
    reductions: Enum.zip_with(before, spent, fn {was, _}, {is, _} -> is - was end) |> Enum.sum(),
    memory_bytes: spent |> Enum.map(&elem(&1, 1)) |> Enum.sum(),
    peak: settled.peak,
    timeline: settled.timeline,
    digest: digest.(observed, y0),
    observed: observed
  }
end

cycle = fn ->
  construction = structure
  liquid = water
  removal = Enum.map(sources, &{&1, 0})

  [
    phase.("construction", Enum.map(construction, &{&1, stone}), structure, as_built),
    phase.("flow", Enum.map(sources, &{&1, liquid}), interior, as_flowing),
    phase.("drainage", removal, interior, as_built),
    phase.("demolition", structure |> Enum.reverse() |> Enum.map(&{&1, 0}), structure, empty)
  ]
end

cycles = for _ <- 1..(warmup + sample_count), do: cycle.()
[first | _] = cycles
digests = fn phases -> Enum.map(phases, & &1.digest) end

if Enum.any?(cycles, &(digests.(&1) != digests.(first))),
  do: fail.("parity", "cycles ended in different states")

measured = Enum.drop(cycles, warmup)
samples = Enum.map(measured, fn phases -> phases |> Enum.map(& &1.ms) |> Enum.sum() end)

# What is still owed after the last cycle: unsaved region edits and any liquid work.
drain_started = now.()

case World.save() do
  :ok -> :ok
  other -> fail.("drain", "save answered #{inspect(other)}")
end

settle.(interior, empty, "drain")
drain_ms = now.() - drain_started
verify.(cells, empty, "drain")

[_, flow, _, _] = first
wet = for {{x, _, _} = position, id} <- flow.observed, position in interior, id != 0, do: x

levels =
  for x <- interior_xs, do: with({:water, level} <- flowing.({x, y0, z_base}, y0), do: level)

parity = %{
  cycles_identical: true,
  lanes: lanes,
  regions: Enum.map(regions, &Tuple.to_list/1),
  boundary_x: 64,
  construction: %{edits: length(structure), stone_cells: length(structure)},
  flow: %{
    sources: length(sources),
    liquid_cells: length(wet),
    west_region_cells: Enum.count(wet, &(&1 < 64)),
    east_region_cells: Enum.count(wet, &(&1 >= 64)),
    lane_levels: Enum.map(levels, &if(&1 == :air, do: nil, else: &1))
  },
  drainage: %{drained_cells: length(wet), remaining_liquid_cells: 0, pending_liquid_work: 0},
  demolition: %{edits: length(structure), remaining_blocks: 0},
  digests: Map.new(first, &{&1.name, &1.digest})
}

true = parity.flow.west_region_cells > 0 and parity.flow.east_region_cells > 0

by_phase = fn field ->
  Map.new(first, fn %{name: name} ->
    {name,
     Enum.map(measured, fn phases ->
       Enum.find(phases, &(&1.name == name)) |> Map.fetch!(field)
     end)}
  end)
end

median = fn field ->
  Map.new(by_phase.(field), fn {name, values} -> {name, Metrics.percentile(values, 50)} end)
end

per_second = fn count, ms -> if ms > 0, do: count * 1000 / ms end
act = median.(:act_ms)
phase_ms = median.(:ms)

minimal = %{cycle_ms: Metrics.summary(samples) |> Map.delete(:samples_ms), phase_p50_ms: phase_ms}

summary =
  Map.merge(minimal, %{
    phase_ms: Map.new(by_phase.(:ms), fn {name, values} -> {name, Metrics.summary(values)} end),
    act_p50_ms: act,
    settle_p50_ms: median.(:settle_ms),
    cost: %{
      reductions_p50: median.(:reductions),
      memory_bytes_p50: median.(:memory_bytes),
      processes: ["driver", "liquid_simulation", "region_west", "region_east"]
    },
    throughput: %{
      construction_edits_per_s: per_second.(length(structure), act["construction"]),
      demolition_edits_per_s: per_second.(length(structure), act["demolition"]),
      flow_cells_per_s: per_second.(length(wet), phase_ms["flow"]),
      drainage_cells_per_s: per_second.(length(wet), phase_ms["drainage"])
    },
    backlog_peak:
      Map.new(first, fn %{name: name} ->
        peaks = for phases <- measured, do: Enum.find(phases, &(&1.name == name)).peak

        {name,
         Map.new([:pending, :active, :mailbox], fn key ->
           {key, peaks |> Enum.map(& &1[key]) |> Enum.max()}
         end)}
      end)
  })

deep =
  Map.merge(summary, %{
    backlog_timeline_columns: ["ms_into_settle", "pending_cells", "active_regions", "mailbox"],
    cycles:
      Enum.map(measured, fn phases ->
        Enum.map(phases, &Map.drop(&1, [:observed, :digest]))
      end)
  })

details = %{"minimal" => minimal, "summary" => summary, "deep" => deep}[level]

limitations =
  [
    "No renderer or client is attached: chunk publishing has no consumer, so mesh and upload cost of these edits is not measured.",
    "Samples include the 10 ms outcome polling; settle times are quantized to it and to the simulation's 100 ms tick and the liquid's flow delay, which dominate a cycle.",
    "One driver process issues edits one at a time; concurrent players and batched edits are not measured.",
    "The site is air high above terrain, so terrain generation, natural liquids and block light interactions are not exercised.",
    "Pending liquid work is read from the simulation's and the regions' internal state with :sys.get_state; it is not a public contract and the reading itself costs time.",
    "Runs at different levels observe differently and are not comparable with each other; compare like with like.",
    "dropped counts requested samples that were not retained; a cycle that fails verification stops the run without a result, so a written result always has 0.",
    "startup_ms is the VM's wall clock when the site is verified clear; it includes application boot, plugin loading and the first region loads, but not the launch of the VM.",
    "drain_ms is the time to write unsaved region edits and confirm no liquid work remains after the last cycle.",
    "Scheduler use, garbage collection time and region file sizes are not measured."
  ] ++
    if(level == "minimal",
      do: [
        "minimal: backlog is read only once the cells match, and cost, throughput and backlog peaks are not reported."
      ],
      else: []
    )

result = %{
  scenario: "world",
  version: 1,
  settings: %{
    level: level,
    warmup: warmup,
    samples: sample_count,
    lanes: lanes,
    timeout_ms: timeout_ms,
    poll_ms: poll_ms,
    unit: "one cycle: construction, flow, drainage, demolition",
    plugin: "wyram",
    plugin_versions: PluginManager.plugin_versions(),
    seed: System.get_env("WYRAM_SEED"),
    site: %{west: west, east: east, source_x: source_x, y: y0, lane_z: lane_zs},
    liquid: %{flow_ms: liquids[water].flow_ms, max_level: max_level},
    renderer: false,
    otp: System.otp_release(),
    elixir: System.version(),
    schedulers: System.schedulers_online()
  },
  parity: parity,
  startup_ms: startup_ms,
  samples_ms: samples,
  drain_ms: drain_ms,
  dropped: sample_count - length(samples),
  limitations: limitations,
  details: Map.put(details, :archive_sha256, System.get_env("WYRAM_WORLD_UPDATES_PLUGIN_SHA256"))
}

partial = output <> ".partial"
File.write!(partial, Jason.encode!(result, pretty: true))
File.rename!(partial, output)

IO.puts(
  "World updates: #{length(samples)} verified cycles, p50 #{Float.round(Metrics.percentile(samples, 50), 1)} ms"
)
