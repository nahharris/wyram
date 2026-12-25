# Engine inspection and matched runs

Use this guide for [Phase 2 of #151](https://github.com/nahharris/wyram/issues/151).
All probes run in development. The packaged game has no profiling commands,
BEAM observers, native diagnostic fields or instrumented shaders. The
human-facing play interface is a separate contract.

## Reproduce an edit and a stall

After `mise run setup`, run this from PowerShell on Windows with a graphics
adapter. It starts the game, uses the [session interface](automation.md), saves
the JSON responses and a CPU flame graph under the printed experiment path,
and closes its own window.

```powershell
mise exec -- pwsh -NoProfile -File scripts/test-profiling.ps1
```

For interactive work, leave `mise run dev:agent:perf -- -Capture deep -Persist`
running. Use another terminal for requests. If multiple sessions exist, pass
the printed directory to `control.ps1 -DataDir`. The development MCP adapter
takes the same operations. Check `session` before requesting evidence.

```powershell
.\scripts\control.ps1 -Json '{"op":"profile","owner":"workload","duration_ms":250}'
.\scripts\control.ps1 -Json '{"op":"capture","focus":"abilities"}'
.\scripts\control.ps1 -Json '{"op":"trace","kind":"abilities"}'
.\scripts\control.ps1 -Json '{"op":"capture","focus":"off"}'
.\scripts\control.ps1 -Json '{"op":"set_block","x":-1,"y":1005,"z":0,"block":"wyram:stone"}'
.\scripts\control.ps1 -Json '{"op":"sweep","from":[0.5,1005,0.5],"by":[-1,0,0],"radius":0.25,"height":0.75}'
.\scripts\control.ps1 -Json '{"op":"packets","kind":"input"}'
.\scripts\control.ps1 -Json '{"op":"frame"}'
.\scripts\control.ps1 -Json '{"op":"stacks","workload":"known","duration_ms":800}'
```

The default `minimal` interactive launch leaves file captures off. `summary` records frames
and events. `deep` also enables native stack requests. Every launch uses fresh
paths. Keep the experiment to retain files. JSONL files grow with play time.
Socket queries inspect at most the last 2 MiB per stream, omit partial lines
and flag truncation. A tail cannot establish what happened before it.
Check the trace cursor, lost counts, omissions and unavailable values before
drawing conclusions. A `present_empty` receipt records the first in-view frame
without the replaced mesh. A `present` receipt requires an in-view chunk with
current geometry, even when its transparent mesh was submitted off screen.
Native event time, engine monotonic time and frame wall
time have different origins. Join by identity.

| Question | Evidence and limits |
| --- | --- |
| Where did the tick go? | `profile` samples `characters`, `client` or an isolated supervised `workload` for 50–1000 ms. It reports owner PID, supervision changes, queue length, reductions, memory, GC and VM run queue depth. Running, runnable, waiting and unavailable intervals partition elapsed time. Mailbox delay and collections overlap these estimates. A runnable process may be waiting for a scheduler. A waiting one may be in selective receive. Sampling cannot establish lock ownership or OS preemption. |
| Which cell blocked me? | `sweep` uses feet coordinates and a displacement. It identifies the packed batch, immutable chunk revisions, region and matching contact cell. Missing regions, solid hits and unidentified contacts are distinct outcomes. Region reads can generate chunks and are not globally atomic. The `collision` focus records up to four obstructed moves per batch and folds repeated contacts for one second. |
| Which ability cost time? | The `abilities` focus returns step and input identity, callback counts and nanoseconds by ability and phase, answer work excluding nested terrain batches, and batch counts, size and elapsed time. The step includes other work. Batch cost includes the native boundary. Summary captures omit callback timing. |
| Which input survived? | Match `packets` by epoch and sequence. Native packet IDs identify individual admissions, replacements, writes and losses. The `packets` focus adds engine receipt and step records. Read gaps, coalescing and rejections separately. A successful write alone cannot establish application. Packet queries return the latest 128 matching events. |
| Did the player edit take effect? | Use `player_edit` for player rules. `set_block` is a privileged setup operation. Pass the returned event number to `{"op":"edit","event":17}`, replacing 17. A denial names its rule. Acceptance links region, publication, save, replica, build, upload and presentation by chunk and exact revision. Save and rendering proceed independently. Missing stages remain unavailable. A presented frame drew the current mesh generation. Pixel occlusion and monitor scanout are unknown. |
| Was the GPU slow? | Pass the presentation number to `{"op":"frame","frame_id":657}`. Inspect draws, pipelines, shader diagnostics, uploads and allocation deltas. Retry a pending frame. Four readback slots resolve asynchronously. Match `timing_results[].frame_id` to the issuing frame, even across phases. Busy slots, unsupported queries, failed maps and missing passes can leave gaps. The render span excludes the interface. |
| Which allocations stayed live? | Resource counters measure logical handles, estimated bytes, creation, release and upload traffic. Allocator readings are periodic and adapter-dependent. OS residency and actual device memory bandwidth can be unavailable. A freed handle does not prove physical memory was reclaimed. |
| Which code ran? | `stacks` defaults to live sampling. The known workload adds a busy Elixir function and native mesh job. Repeat with the returned `id`, a `search` substring and optional `limit` to search without recording again. The JSON and SVG retain available symbols and source locations. Engine samples cover running owners. Native samples are cooperative at mesh layer boundaries. Counts are biased and cannot be converted to CPU time. |

## Run a matched experiment

Use PowerShell 7. Prepare both checkouts with `mise run setup` and the same
version of the workload driver. Run on mains power with other clients closed.
For a repeatability control, point both arguments at one checkout.

```powershell
$env:ERL_FLAGS = '+S 4:4 +sbwt none'
.\scripts\matched-run.ps1 -Baseline $PWD -Candidate $PWD -Scenario abilities `
  -Pairs 4 -Warmup 50 -Samples 100 -Levels minimal,summary,deep `
  -Hypothesis 'Measure observer cost on the same nine-ability build'
```

Use the printed directory with `scripts/matched-judge.ps1 -Directory` to judge
the saved runs again. Each new directory contains `evidence.json`, individual
raw results and launch logs in `runs`, and `verdict.json`. Keep the raw scene
paths too. Prepare runs are separate. Baseline and candidate alternate first
place. Levels rotate by round. The manifest records commits, dirty source,
artifact hashes, power, hardware, background load, settings and external time.
Plugin artifact comparisons ignore ZIP entry timestamps.

Each driver records startup, measured samples, drain, parity, drops and limits.
The comparison uses paired log ratios with two-sided 95% Student intervals.
A round is one independent observation. The default tolerances are 5% for the
median and mean, 10% for p95, and 25% for startup and drain with a 50 ms
floor added to each phase time. The judge reports spread, throughput, budgets
and tails. Override absolute budgets with `-BudgetMs` and `-TailBudgetMs`.
The default nine-ability budget is 5 ms.

Only minimal capture can support a gain. Deep-only gains are rejected.
Same-build differences, another client, median prelaunch CPU above 15%,
missing load, losses, incomplete pairs, fewer than four pairs or fewer than
20 samples prevent a positive verdict. A busy run can still report a
descriptive delta. Exit codes are 0 for improved or unchanged, 3 for
regressed, 4 for inconclusive, 5 for mismatched and 1 for errors. A relative
win or tie returns 6 and `accepted: false` if the candidate failed to meet
every declared timing budget or to show stable reuse on every minimal soak.
`scripts/test-matched-judge.ps1` exercises controlled slowdowns, noisy pairs,
changed work, missing data and a gain confined to deep capture.

## Workload library

The following commands write fresh evidence. Run from the repository root.
Use a new output path for each invocation.

```powershell
mise exec -- pwsh -File scripts/bench-outbound.ps1 -Profile dev
.\scripts\measure-abilities.ps1 -Variant nine -Level deep -Warmup 50 -Samples 150 -Output "$PWD/.tools/abilities.json"
.\scripts\measure-world.ps1 -Level deep -Lanes 4 -Warmup 1 -Samples 3 -Output "$PWD/.tools/world.json"
.\scripts\measure-scene.ps1 -Warmup 0 -Samples 1 -Output "$PWD/.tools/scene.json"
.\scripts\measure-soak.ps1 -Warmup 2 -Samples 12 -Output "$PWD/.tools/soak.json"
```

- **Backpressure** compares renderer admission against a synchronous control with a delayed reader. A separate gated receiver exercises replacement, loss and disconnect. Inspect both JSONL files. Drain and admission measure different waits.
- **Abilities** runs 256 grounded creatures on the existing circle path with packed terrain. Use `nine`, `questions`, `arrival`, `builtins` or `pair`. Set `WYRAM_ABILITY_VARIANT` for the matched runner. The third-party examples use the public ability contract. Compare warm and final state digests and native batch counts. The budget covers one step only.
- **World** builds channels across a region boundary, fills them, drains and demolishes them. Every cycle verifies edits, flow levels, clearance and backlog before saving. Polling and liquid ticks affect elapsed time. A failed cycle cannot produce a valid result.
- **Scene** reuses the [world route](benchmarking.md#world-run) with midday clear and night fog at the same site. Cold means the near view was unloaded. Driver and filesystem caches can remain warm. Each lap measures streaming until settled. Compare the separate held-view frame tails, GPU coverage, resident chunks, uploads and wire traffic. All levels capture frame data to verify arrival and residency. Deep enables stack requests but the route does not sample stacks.
- **Soak** repeats the clear route. Read `details.soak` separately from timing verdicts. After two warmups and at least 12 measured cycles, compare three windows of settled readings. Increasing medians exceeding 8 MiB of logical GPU resources or 32 MiB of BEAM memory indicate growth. An isolated excess is unstable. Missing readings, loss or too few cycles make the result incomplete. These are workload budgets, not universal leak thresholds.
