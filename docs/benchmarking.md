# Benchmarks

For paired comparisons, observer cost, the 256-creature target, liquid updates,
lighting changes and resource soaks, see [Engine inspection and matched runs](engine-profiling.md).

To judge a change to world loading, use the [world run](#world-run). The other tools below look at single parts of the game.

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

## World run

`mise run bench:world` starts the real game in a fixed place of a fixed world and measures how it loads and flies. It takes about a minute and opens a window. Run it before and after every change to world loading, on the same computer, and compare the two results:

```powershell
mise run bench:world -- -Output bench/results/before.json
mise run bench:world -- -Output bench/results/after.json
mise run bench:compare -- bench/results/before.json bench/results/after.json
```

Without `-Output`, the result goes to a new file in `bench/results`. The comparison lists every number, names what got worse, and warns if the two results don't belong together. It also compares two results of `mise run bench`.

### What happens

1. The game starts with seed 2026, 11 loaded chunks, 22 chunks of full detail, three coarser rings and clear weather, 4,096 blocks away from the measured place. The run waits until everything there is drawn.
2. The player is moved to x 896.5, z 768.5, 120 blocks above the sea, over hills near the coast. Both programs already run, so the time until everything is drawn doesn't depend on how long the window took to open.
3. The player rests for 5 seconds, then flies 96 blocks up, 96 down and 152 sideways at full speed, through real movement and collision.
4. The run waits until everything is drawn again and stops the game.

For dense Woodland, use `mise run bench:world -- -Scene woodland`. This separate run keeps the original flight and its memory peaks comparable. It uses the same seed, weather and view. After loading, the camera hovers just above the canopy at (1096.5, 76, 1640.5), rests for five seconds (`woodland_rest`), then turns a full circle in five seconds (`woodland_turn`). The development client turns in place at the route's 50 ms input interval. Compare each scene with the same scene.

The window doesn't wait for the screen, and runs at full speed behind other windows too. The numbers therefore show how long frames take, not how often the screen refreshes. At 120 FPS a frame takes 8.3 ms. Don't type in the window or resize it.

The route is the same in every world whose top is at least 224. A lower world gets a shorter climb near its top. Try another world with `-Plugin path\to\package.wyrplug`. If new terrain blocks the route, the run stops and says so. Then choose another place in `bench/world_run.exs` and record main again.

### Desktop view comparison

Run `mise run pictures -- -Time -Ways loaded-detail,game` from Git Bash. The old and new views alternate with a second copy of the old view to estimate noise. With three rings, raising full detail from 176 to 352 blocks also doubles the total view from 1,408 to 2,816 blocks. Wide Woodland is a stress case with 16 loaded chunks and 256 blocks of detail in the old view. The other scenes load 11 chunks.

Median GPU milliseconds per frame on 27 December 2026, RTX 4050 Laptop, 2240 by 1260. Each pair gives the first and second runs on `0c325d3b` using `game,full-detail` before the switch. Each median covers twelve turns of eight frames. All 10,368 measurements were present. The camera moves through fixed, fully loaded terrain. These times exclude the interface and loading.

| Scene | Still, old | Still, new | Moving, old | Moving, new |
| --- | ---: | ---: | ---: | ---: |
| Woodland | 4.492 / 4.293 | 5.115 / 5.014 | 5.746 / 5.261 | 8.284 / 7.819 |
| Wide woodland | 4.345 / 4.451 | 4.815 / 4.921 | 6.052 / 6.006 | 7.617 / 7.801 |
| Cave | 3.608 / 3.665 | 4.016 / 4.029 | 4.062 / 4.216 | 4.786 / 5.225 |
| Sealed cave | 2.53 / 2.555 | 2.685 / 2.75 | 2.758 / 2.861 | 3.305 / 3.398 |
| Lake | 4.551 / 4.547 | 4.887 / 4.933 | 4.989 / 4.897 | 6.293 / 6.109 |
| Underwater | 3.365 / 3.48 | 3.732 / 3.902 | 3.663 / 3.763 | 4.625 / 4.676 |
| Island | 1.83 / 1.869 | 2.137 / 2.201 | 2.183 / 2.221 | 2.863 / 2.909 |
| Dusk | 5.287 / 4.96 | 6.308 / 5.894 | 5.905 / 5.537 | 7.866 / 7.375 |
| Storm | 4.99 / 4.73 | 5.936 / 5.607 | 5.594 / 5.36 | 7.605 / 7.346 |

### What it records

| Number | Meaning |
| --- | --- |
| `startup.engine_started_ms` | Start of the engine, with plugins and world. |
| `startup.first_frame_ms` | From the start until the window shows its first frame. |
| `startup.drawn_ms` | From the start until everything is drawn, as a player waits for it. Varies much, because the window does. |
| `loading.near_drawn_ms` | From the arrival at the measured place until all near chunks are drawn. |
| `loading.drawn_ms` | From the arrival until everything is drawn at its final detail. Use this to compare loading. |
| `engine.*`, `client.*` | Private memory once everything is drawn, and the most used at any time. Memory of the graphics card is not included. |
| `*.frame_p50_ms`, `p95`, `p99` | Frame times while resting and on each leg. |
| `*.gpu_p50_ms` | Median GPU span from the first scene pass to the last, including gaps and excluding the interface. |
| `*.pass.<name>.gpu_p50_ms` | Median GPU milliseconds for that name in frames that drew it. For example, `up.pass.Shadow.gpu_p50_ms` includes all shadow maps drawn in each ascent frame. |
| `*.gpu_missing_percent` | Share of frames in that phase without a complete set of pass times. A share stays comparable when a faster version draws more frames. |
| `*.undrawn_columns` | Most chunk columns in view at once with a place that nothing draws: holes. |
| `*.undrawn_ms` | How long there were any. |
| `*.waiting_columns` | Most columns at once that lacked their final detail. Coarser terrain may stand in for them. |
| `catch_up.drawn_ms` | From the end of the flight until everything is drawn again. |

GPU receipts can arrive several frames late. The report matches them by issuing frame ID before splitting rest and motion. It adds repeated names within each frame, then takes the nearest-rank median for each name. A pass that did not run supplies no sample. The interface gets its own row. Adding the medians will not reproduce the scene span.

A missing, empty or partial receipt contributes no pass samples. A measured zero counts. A valid scene span still counts when only the interface time is missing. If no frame has complete times, check `gpu_missing_percent` and the adapter's timestamp support. Older schema 1 files still compare their shared numbers and produce warnings for absent rows.

A result also holds the commit, the computer, the route, the height of the world, and how much of the processor other programs used while loading and flying. Above 15 percent, or if another game runs, it is marked `busy`. Don't rely on such a result: stop builds and tests and run again.

The client counts the columns in `Coverage::unfinished`. A column near the player is finished once each of its chunks inside the ball is drawn, and the finest distant tile draws the places above and below. A column has a hole if any of its places has neither a chunk nor a tile. Water at the upper edge of the ball may wait for a chunk that is not loaded. Distant terrain draws it, so it counts as finished.

### Judging a run on a computer in use

The reference laptop is normally in use, so a single result says little. Run both versions in turns, at least three times each, and compare the middle results. Compare only differences that are larger than those between runs of the same version. Trust the time of the graphics card more than frame times and loading, which other programs disturb more.

### Main before the living world

**Provisional.** Other builds ran on this computer all the time and used 23 to 83 percent of the processor. Record these numbers again on a quiet computer before judging loading times or slow frames by them. They come from a flight 144 blocks sideways, which ended at a chunk border and made `catch_up` a matter of chance.

Medians of five runs of main at `aee5845` with this tool added, on 2026-12-24. The computer is a laptop with an Intel Core Ultra 7 155H, 32 GB of memory and an NVIDIA GeForce RTX 4050 Laptop GPU (driver 610.91), on mains power, with a window of 2240 by 1260 pixels and Windows 11.

| Number | Median | Lowest to highest |
| --- | --- | --- |
| `loading.near_drawn_ms` | 2,414 | 2,024 to 2,582 |
| `loading.drawn_ms` | 3,244 | 2,520 to 3,632 |
| `startup.engine_started_ms` | 305 | 181 to 354 |
| `startup.first_frame_ms` | 3,159 | 1,702 to 4,582 |
| `startup.drawn_ms` | 5,079 | 3,800 to 7,528 |
| `engine.loaded_memory_mb` | 350 | 348 to 356 |
| `engine.peak_memory_mb` | 418 | 413 to 425 |
| `client.loaded_memory_mb` | 692 | 671 to 706 |
| `client.peak_memory_mb` | 723 | 717 to 730 |
| `catch_up.drawn_ms` | 268 | 2 to 597 |

| Leg | Frame p50 | p95 | p99 | Graphics card p50 | Undrawn columns | Waiting columns |
| --- | --- | --- | --- | --- | --- | --- |
| rest | 6.36 ms | 7.33 ms | 9.08 ms | 6.35 ms | 0 | 0 |
| up | 6.28 ms | 8.37 ms | 11.14 ms | 6.24 ms | 0 | 0 |
| down | 6.34 ms | 8.45 ms | 10.85 ms | 6.35 ms | 0 | 0 |
| sideways | 7.20 ms | 9.53 ms | 11.15 ms | 6.71 ms | 0 | 23 |

### Usual spread

The comparison ignores differences that also occur between runs of one version. The limits are in `@spread` in `bench/world_run.exs`:

| Number | Ignored difference |
| --- | --- |
| memory | 6 percent, at least 20 MB |
| `frame_p50_ms`, `gpu_p50_ms` including named passes | 12 percent, at least 0.2 ms |
| `gpu_missing_percent` | 5 points, an estimate |
| `frame_p95_ms` | 20 percent, at least 0.5 ms |
| `frame_p99_ms` | 30 percent, at least 1 ms |
| `loading.*`, `catch_up.*` | 25 percent, at least 300 ms |
| `startup.*` | 50 percent, at least 2 seconds; 25 percent and 100 ms for the engine |
| undrawn columns | none |
| waiting columns | 15 percent, at least 50 |

Named passes provisionally use the existing GPU spread. Even on the busy computer, memory stayed within 5 percent, frame p50 while resting, up and down within 10 percent, and the holes were the same in every run. Loading differed by up to 44 percent, and p95 and p99 by several times in the busiest run. The limits for these are estimates until five runs on a quiet computer confirm them. If a result lies close to a limit, run both versions three times in turn and compare the middle results.

## Other benchmarks

The default render view requests a ball of radius 11 with up to 5,575 chunks. `WYRAM_NEAR_VIEW_RADIUS` selects an integer radius from 1 to 16. Missing or invalid values use 11. Games without a native generator load 377 full columns instead. Chunk requests remain nearest-first and transport batches remain capped at 16. Incoming packets are admitted in FIFO order with a 32-packet and 1 ms frame budget. Negotiated unload batches contain at most 16 keys.

`loaded_chunks` includes previously sent chunks up to two chunks beyond the view. The count depends on the path. At radius 11 the limit is 9,171 chunks or 529 full columns. Use the waiting columns and outstanding mesh work in the world benchmark to tell when loading finishes.

Historical flight reports used a radius-4 square containing 2,592 chunks. The immutable world-generation comparison retains that fixed workload independently of renderer residency. The older desktop candidate scripts assume a fixed circle of 32-layer columns. Their exact chunk counts do not apply to the moving ball.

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

Frame records contain frame intervals, CPU redraw duration, accumulated chunk decoding time, worker meshing time for results consumed that frame, CPU buffer creation/upload submission time, uploaded bytes/meshes, discarded stale results, resident/dirty chunks, jobs in flight, chunk columns that are undrawn or still wait for their final detail, the time at which the frame was recorded, and cumulative dropped samples. While capturing, the client keeps its full speed behind other windows. Capture uses a bounded background writer; a full queue drops samples instead of blocking rendering. Where supported, GPU pass times arrive in a later record. Join each `timing_results` entry to its issuing `frame_id` before splitting phases. Four slots can be in flight. A missing measurement contributes no time sample. Worker times are summed across completed results, not frame-thread cost. Redraw duration can include waiting for the swapchain. Frame intervals include event processing and presentation waits. Capture includes startup, so keep startup and steady movement samples separate when comparing runs.

The renderer uses two to four mesh workers, a quarter of the logical processors, with a bounded window of 128 outstanding jobs, including completed results awaiting admission. A chunk filled with one block takes no job when that block is air or when six uniform neighbors hide it completely; these are most chunks of a full view. Snapshots share immutable chunk storage and include six face neighbors. Changes invalidate the chunk and its loaded neighbors; results must match a monotonic mesh generation, including neighbor and palette changes. Old meshes remain visible until replacement; unloaded chunks keep theirs until distant terrain covers the place. Nearest dirty chunks are scheduled first. Upload admission is capped at 64 meshes, 2 MiB, and a 1 ms elapsed budget per frame; `WYRAM_MESH_UPLOAD_LIMIT` can reduce the count. One indivisible mesh is allowed even if oversized to prevent starvation; these are admission limits, not a hard bound on driver-call latency. CPU meshing never runs on the render thread.

With each mesh a worker also finds which sides of the chunk are connected through blocks that hide nothing. This takes about 10 µs for a chunk of the scenes in [Whole pictures](testing.md#whole-pictures), where its mesh takes about 300 µs. Both take effect in the same frame. From them the client finds the chunks that a line from the camera may reach and draws only those. It searches again when the camera comes into another chunk or land changes, not when it turns. `sight_cpu_ms` in a capture is the time this takes on the frame thread. Hidden chunks still cast shadows. In development builds `WYRAM_SKIP_HIDDEN=0` draws hidden chunks too, for comparisons.

Solid faces that point away from the eye are not sent to the graphics card, see [architecture](architecture.md). They are about a third of all faces of loaded chunks and distant tiles in view. Sorting the faces of a mesh takes about 1 µs for most chunks and 60 µs for the largest ones and tiles. `opaque_vertices` and `distant_quads` count what is left, and `opaque_draws` and `distant_draws` the draws for it. In development builds `WYRAM_SKIP_BACK_FACES=0` draws all faces, for comparisons.

Deferred work is tracked in GitHub:

- [GPU buffer reuse and large uploads](https://github.com/nahharris/wyram/issues/2)
- [Batched binary transport and background decoding](https://github.com/nahharris/wyram/issues/3)
- [Asynchronous Elixir streaming](https://github.com/nahharris/wyram/issues/4)
- [GPU meshing experiment](https://github.com/nahharris/wyram/issues/7)
- [Matched routes and GPU timing](https://github.com/nahharris/wyram/issues/8)

Run `mise run bench` after setup. The task starts a fresh headless world with the test terrain plugin, measures the workloads, and writes a JSON result under the ignored `bench/results/` directory. For a shorter run or a chosen output path, call `scripts/bench.ps1 -Rounds 2 -Output C:\path\result.json` through `mise exec -- powershell -NoProfile -ExecutionPolicy Bypass -File ...`.

Compare two results with `mise run bench:compare -- baseline.json candidate.json`. Results from before schema 2 timed a full save with every edit and cannot be compared. The comparator prints p50 latency changes and warns if the workload definitions differ. Results record the commit, whether the worktree was dirty, UTC time, OTP/Elixir versions, OS, scheduler count, plugin versions, workload size, raw samples, p50/p95/mean latencies, and chunk throughput. Save representative result files elsewhere if you want a long-term baseline; generated results are intentionally ignored by Git.

Each round generates 64 new chunks sequentially in four regions and another 64 in parallel across those regions. Order alternates by round to reduce ordering bias. The suite also times warm block reads in batches of 1,000 to overcome Windows timer granularity, and block edits in batches of 100 (the time until the edit is applied; saving happens in the background). It isolates game data for each run. These are engine measurements, not renderer frame times or a claim that the full game is faster by the parallel-chunk ratio. Compare runs on the same machine and toolchain under similar load; CI checks the result format but does not impose performance thresholds.
