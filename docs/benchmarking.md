# Benchmarks

## Movement comparison on Windows, 24 December 2026

Three pairs alternated the last main revision before movement (`7ceecca`) with `e9ce76f`'s simulation. Each cell gives median / p95 milliseconds per step. CPU is machine-wide busy time over the command, including startup. Other sessions were active.

| Pair | CPU before / after | Before | All 14 abilities | With hooks attached | Jump and walk | Nine abilities |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 91% / 81% | 1.95 / 4.10 | 13.31 / 21.09 | 15.15 / 19.46 | 3.99 / 4.71 | 12.49 / 37.27 |
| 2 | 89% / 80% | 1.64 / 2.87 | 13.31 / 19.05 | 14.44 / 18.84 | 4.50 / 6.76 | 9.93 / 15.46 |
| 3 | 88% / 67% | 1.43 / 1.84 | 9.22 / 13.31 | 13.11 / 22.32 | 2.76 / 4.40 | 6.76 / 10.65 |

Use `mise run bench:abilities` with the default 200 samples. The old revision predates that task. For it, use the same `Wyram.Bench.Abilities` module from `bench/abilities.exs` with its metrics helper and call `measure(&State.new(%Profile{fly_enabled: true}, &1), 200)` in a fresh task. Both run 256 creatures in circles on the same packed ground at the default running speed of 9 blocks/s. Timing covers `Step.advance/2` after 100 warmup steps. It excludes world loading, region messages, liquid queries and rendering.

The old fixed dispatch and the new full list both take one native batch per step here. A hook adds a second batch to check the anchor. The new runner keeps per-ability state, dispatches callbacks in several phases and validates their proposals. Even seven passive abilities above jump and walk cost time without adding a single terrain question. Eight support questions per creature take the nine-ability case to nine batches and medians of 17.61, 15.97 and 15.26 ms. The spread rules out a reliable multiplier or attribution to individual callbacks. The increase is clear, and all three nine-ability medians missed the 5 ms goal on this busy machine.

## Other measurements

The default render view is a horizontal circle of radius 11 chunks. `WYRAM_NEAR_VIEW_RADIUS` selects an integer radius from 1 to 11; missing or invalid values use 11. The game's 512-block height spans 32 vertical layers, so the default 377 columns contain 12,064 chunks. Chunk requests remain nearest-first and transport batches remain capped at 16. Incoming packets are admitted in FIFO order with a 32-packet and 1 ms frame budget; negotiated unload batches contain at most 16 keys.

Historical flight reports used a radius-4 square containing 2,592 chunks. The immutable world-generation comparison retains that fixed workload independently of renderer residency. New desktop snapshots record the circular radius and column count, and desktop comparisons require matching residency; historical square desktop snapshots cannot serve as matched circle baselines.

The [2026-10-03 flight investigation](flight-performance.md) measures real game flight, full-height residency, debug/perf client differences, and bounded concurrency across existing region actors. Reproduce the desktop route with `bench/flight_route.exs` and the byte-parity-checked generation experiment with `bench/worldgen_parallel.exs`. The report ranks follow-up candidates and distinguishes measured bottlenecks from hypotheses.

`mise run bench:outbound` compares synchronous sends with background writer admission using the same 64 ordered edit packets and a receiver that delays each flush by 2 ms. Six rounds alternate order, assert packet count/order, and record raw admission latencies and complete drain time under `bench/results/`. Use `-- -Profile dev` for debug or `-- -Output path.jsonl` for a chosen new output. This measures producer responsiveness under controlled backpressure, not faster engine delivery or ordinary FPS. See [outbound design](outbound-ipc.md) for capacity and failure policy. Frame captures now include outbound queue depth, sent/coalesced counters and lifetime queue/write maxima; `perf:report` prints these separately from frame percentiles.

`mise run bench:abilities` times one simulation step of 256 running creatures with real native collision: with all built-in abilities, with a grappling hook attached, with walking and jumping, and with nine and sixteen abilities, with and without terrain questions. It takes about 15 seconds and starts no engine, so it opens no game data. The goal is at most 5 ms in the median with nine abilities. Use `-- -Samples 400` for steadier numbers and `-- -Output path.json` to keep the raw samples. Run it while nothing else is building.

`mise run bench:mesh` compares the retained simple mesher and greedy mesher on identical empty, solid, terrain and checkerboard chunks. Both implementations run in the same optimized profile, with warmup and 30 alternating-order rounds of 10 iterations. Results contain raw milliseconds per mesh, vertex counts, compiled profile/optimization level, commit and dirty-worktree state. Run `mise run bench:mesh -- -Profile dev` for a separate debug-profile comparison. The benchmark asserts oriented unit-face coverage and color parity before timing. It is an isolated CPU/geometry benchmark, not GPU execution time or full-game throughput. Generated outputs stay under `bench/results/`.

Use `mise run dev:perf` or `mise run dev:agent:perf` for optimized native development with symbols. They share plugin staging/cleanup with debug development and select `native/target/perf/wyram_client.exe`. Ordinary `dev` selects the debug client. An explicit `WYRAM_CLIENT` override remains authoritative for both commands; unset it to use the selected built client. Frame samples record `build_profile` and `opt_level` compiled into the executable; release packaging still uses Cargo's release profile.

`bench/speed_route.exs` tells whether world loading keeps up with a character at the speed limits. It opens the game window, flies straight ahead for 15 seconds at 30 blocks/second and then falls from the top of the world. That takes about a minute. It reports the speed that was reached, the steps per second (50 is full speed; less means that the simulation waited for terrain), and how close the player came to a chunk that was not sent yet. Start it like `flight_route.exs`, with a fresh `WYRAM_DATA_DIR` and a new `WYRAM_CLIENT_METRICS`, and a new file in `WYRAM_ROUTE_OUTPUT`. `WYRAM_ROUTE_SPEED` and `WYRAM_ROUTE_SECONDS` change the flight. The [latest results](flight-performance.md#world-loading-at-the-speed-caps) are with the flight report.

For a repeatable desktop stress route, `bench/renderer_route.exs` performs eight teleports at fixed 800 ms intervals after waiting for the client and warming up for two seconds. It shuts down the isolated engine afterward. Run it with `mise exec -- mix run bench/renderer_route.exs`, setting `WYRAM_DATA_DIR` to a fresh directory containing `plugins/wyram.wyrplug`, `WYRAM_CLIENT` to the chosen executable, and `WYRAM_CLIENT_METRICS` to a new capture path. Use the same plugin, seed, window size, route, profile and machine for baseline/candidate captures. Repeat with alternating order while no builds/tests are running. This stress route is not a walking route or a substitute for GPU timing; issue #8 remains open.

For renderer frame captures, set `WYRAM_CLIENT_METRICS` to a new JSONL path before `mise dev` or `mise run dev:agent`. For example, in Nushell:

```nu
$env.WYRAM_CLIENT_METRICS = ($env.PWD | path join 'bench' 'results' 'walk-01.jsonl')
mise run dev:agent
```

In PowerShell, use `$env:WYRAM_CLIENT_METRICS = "$PWD\bench\results\walk-01.jsonl"`. Close the game window to flush the capture. Run `mise run perf:report -- bench/results/walk-01.jsonl` to print p50/p95/p99/max values. Files must be new; an existing file is preserved and capture is disabled with a warning. Unset the variable to disable capture.

Frame records contain frame intervals, CPU redraw duration, accumulated chunk decoding time, worker meshing time for results consumed that frame, CPU buffer creation/upload submission time, uploaded bytes/meshes, discarded stale results, resident/dirty chunks, jobs in flight, and cumulative dropped samples. Capture uses a bounded background writer; a full queue drops samples instead of blocking rendering. GPU execution time is not measured. Worker times are summed across completed results, not frame-thread cost. Redraw duration can include waiting for the swapchain. Frame intervals include event processing and presentation waits. Capture includes startup, so keep startup and steady movement samples separate when comparing runs.

The renderer uses two to four mesh workers, a quarter of the logical processors, with a bounded window of 128 outstanding jobs, including completed results awaiting admission. A chunk filled with one block takes no job when that block is air or when six uniform neighbors hide it completely; these are most chunks of a full view. Snapshots share immutable chunk storage and include six face neighbors. Changes invalidate the chunk and its loaded neighbors; results must match a monotonic mesh generation, including neighbor and palette changes. Old meshes remain visible until replacement; unloaded chunks lose their GPU mesh immediately. Nearest dirty chunks are scheduled first. Upload admission is capped at 64 meshes, 2 MiB, and a 1 ms elapsed budget per frame; `WYRAM_MESH_UPLOAD_LIMIT` can reduce the count. One indivisible mesh is allowed even if oversized to prevent starvation; these are admission limits, not a hard bound on driver-call latency. CPU meshing never runs on the render thread.

Deferred work is tracked in GitHub:

- [GPU buffer reuse and large uploads](https://github.com/nahharris/wyram/issues/2)
- [Batched binary transport and background decoding](https://github.com/nahharris/wyram/issues/3)
- [Asynchronous Elixir streaming](https://github.com/nahharris/wyram/issues/4)
- [GPU meshing experiment](https://github.com/nahharris/wyram/issues/7)
- [Matched routes and GPU timing](https://github.com/nahharris/wyram/issues/8)

Run `mise run bench` after setup. The task starts a fresh headless world with the test terrain plugin, measures the workloads, and writes a JSON result under the ignored `bench/results/` directory. For a shorter run or a chosen output path, call `scripts/bench.ps1 -Rounds 2 -Output C:\path\result.json` through `mise exec -- powershell -NoProfile -ExecutionPolicy Bypass -File ...`.

Compare two results with `mise exec -- mix run --no-start bench/compare.exs baseline.json candidate.json`. Results from before schema 2 timed a full save with every edit and cannot be compared. The comparator prints p50 latency changes and warns if the workload definitions differ. Results record the commit, whether the worktree was dirty, UTC time, OTP/Elixir versions, OS, scheduler count, plugin versions, workload size, raw samples, p50/p95/mean latencies, and chunk throughput. Save representative result files elsewhere if you want a long-term baseline; generated results are intentionally ignored by Git.

Each round generates 64 new chunks sequentially in four regions and another 64 in parallel across those regions. Order alternates by round to reduce ordering bias. The suite also times warm block reads in batches of 1,000 to overcome Windows timer granularity, and block edits in batches of 100 (the time until the edit is applied; saving happens in the background). It isolates game data for each run. These are engine measurements, not renderer frame times or a claim that the full game is faster by the parallel-chunk ratio. Compare runs on the same machine and toolchain under similar load; CI checks the result format but does not impose performance thresholds.
