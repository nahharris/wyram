# Phase 1 verification

The acceptance boundary for [Phase 1](https://github.com/nahharris/wyram/issues/151)
is a launched engine, the client protocol and the Windows package. All commands
below are run from the worktree. Only GitHub-hosted runners execute the formal
suite, its mutations and clean reruns.

| Promise | Counterexample and design | Evidence and limits |
| --- | --- | --- |
| #153 and #161. A release cannot open the development endpoint or run observers. | The old package smoke check required a live Control child. Moving the socket and trace outside production sources also requires erasing their call sites, including argument evaluation. | `mise run package` inspects BEAM atoms, exports, dependency directories, plugin entries and native markers. The installed engine starts with overrides requested, checks world reads and edits and has no Control child, loadable Control or Trace, or endpoint file. Windows CI plants a development module in a disposable copy and requires the audit to fail for that module. Marker searches are limited to known capabilities. |
| #154. Release frames and packets incur no work for development telemetry. | The original release retained all 20 diagnostic markers. Cargo calls the optimized development profile a release too. The client build script enables diagnostics only for debug and perf output profiles. | The executable test checks both sides, including jump fields. Run `cargo test --manifest-path native/Cargo.toml -p wyram_client --release --locked --test diagnostics -- --include-ignored` with a graphics adapter and `WYRAM_TEST_CLIENT` set to the absolute staged executable. Unset that variable for the corresponding `--profile perf` run. The evidence for absence is structural. No claim of an identical frame rate follows. |
| #155. Development contributions cannot survive production packaging. | Reusing the build directory retained old modules. A path dependency defaulted to production in development, breaking its fingerprint. | The profile fixture uses fresh production directories, a dirty destination archive, an interrupted build, different blocks, exports and dependency fingerprints. A launched loader accepts the production pair with its shipped blocks. |
| #156 and #157. Experiments leave source data unchanged and adapters agree. | The old launcher reused player data. Selecting the first directory would direct an edit at the wrong session. | Launcher tests cover normal, failed, reset and killed sessions. The real session test edits a world, reopens a copy, changes it and compares source bytes. Both profiles check token rejection and the same session through socket, CLI and MCP. It substitutes a port peer for the graphical client, so the reported client profile is unknown. Copies assume a quiescent save and trusted local filesystem. |
| #158 and #159. Every intervention and consumed jump is attributable. | A takeoff cue outlives its initiating step. An airborne press can launch after landing. The observer reads the Jump ability's launch flag and buffer, records supersession or expiry, and marks the outcome snapshot only on launch. | The real session exercises accepted and refused interventions and a synthetic frame receipt. Engine tests cover replacement, stale packets, buffering, duplicates and coalesced snapshots. The Rust replica test checks the first presented sequence. The graphical launch test sends one marked snapshot to all three builds, checks the new epoch in their input and requires a matching positive frame number only in development. Only ClientPort writes receipt acknowledgements. A newer marker can displace a pending receipt. Display scanout and visibility are outside this check. |
| #160. A slow reader cannot back up simulation or restore overwritten history. | An unconditional write lets a delayed writer replace a newer event. The ETS writer updates only an older slot. | The socket test stalls a caller, submits 1,000 inputs to the owner and retrieves the last four with 996 losses. [The hosted mutation](https://github.com/nahharris/wyram/actions/runs/51780682879) reserved 1 through 4, published 3 then 1 and violated NewestWins. [The clean run](https://github.com/nahharris/wyram/actions/runs/51781416672) explored 2,893 distinct states with no errors at `d6736482` before the Living World merge. The trace writer and model are unchanged by the merge. See the finite bounds in the proof guide. |

The [Living World merge](https://github.com/nahharris/wyram/pull/143) added a
2,048-block world, compact chunks and new view-distance rules. The package
test checks real reads, edits and saves at both vertical limits and samples all
realms. It uses the same swept body dimensions and contact checks as a
teleport, in a single collision batch per location. This avoids installing a
privileged command for the test. The compiler on main already canonicalizes
reference order by kind and ID. A smoke assertion checks that order in the
published catalog.

## Shader audit

The package audit matches each of the 14 WGSL files against the bytes in the
staged client. It checks the game shaders for diagnostic names, writable
storage and atomic counters. This is a check for known patterns. wgpu ships
its own timestamp conversion and validation shaders even when Wyram requests
no timestamp queries. Those library sources are outside this check.

## Proof review

**Updated** — TraceHistory covers the new publication and loss rules.
The production ring has 512 slots. The model uses two so that six writers can
wrap it twice. The model checks one read from zero. The engine test checks
overflow with four slots. The hosted review used the textual TLC output.
No statechart was available.

**In sync** — The existing gameplay models retain their bounds. Input acceptance, counter
consumption, packet replacement, mesh generation checks, minimum view reach,
prediction and control handling keep their existing rules. The production
engine omits the privileged teleport entry point as required by #153. The development engine still
exercises the epoch reset path. Kani includes the client replica without the
development fields. Gameplay timers and render budgets remain active. The formal checks
exclude the operating system, packaging, MCP, filesystem and GPU behavior.

## Phase 2 verification

See [the commands and interpretation guide](engine-profiling.md). The following
Windows runs on 25 December 2026 exercised the development implementation.
The measurements describe this machine and these runs. They are not release
benchmarks. Raw traces, saves, local paths and generated graphs stay outside Git.

| Tickets | Observation | Boundary |
| --- | --- | --- |
| #162–#163 | A supervised owner took 40,448 µs to answer. Two GC events fell inside the 255,692 µs capture. A negative-X sweep stopped on stone at cell `[-1,1005,0]`, region `[-1,0]`, revision 1 in batch 2. | Launched session plus separate unavailable-region and stale-input tests. The owner waited deliberately. The test does not diagnose a specific OS lock. |
| #164 and #173 | All five 256-creature variants retained identical per-variant state digests and batch counts across three levels. With seven public example abilities, Jump and Walk, 50 warmup and 150 measured steps, minimal p50 was 5.427 ms. Summary was 5.529 ms and deep was 12.595 ms. | Missed the 5 ms step goal. No extrapolation to rendering or whole-game FPS. |
| #165 | With a delayed receiver, asynchronous admission p95 was 0.0009 ms and the synchronous control took 2.661 ms. Drain took about 162 ms. The gated receiver test also recorded replacement, loss and closure. | A controlled writer stall measures admission and drain separately. Socket delivery and simulation acceptance remain separate observations. |
| #166–#169 | A player edit outside reach was denied. Revision 1 of chunk `[0,62,0]` was saved, replicated, meshed, uploaded and drawn on frame 693. Its seven-pass GPU report arrived one frame later. Removing the last block produced an in-view empty mesh receipt on frame 832. The combined flame graph included the known workloads with 136 engine and 64 native samples in the capture. | An invalidation after upload must prevent acknowledgement. The Rust test `old_geometry_cannot_acknowledge_a_replacement` covers that race. Sampling cannot measure every CPU path or prove physical residency. |
| #170–#172 | Same-build control with four pairs per level, 50 warmups and 100 samples per run. Baseline medians across rounds were 7.6285, 8.2425 and 14.2335 ms for minimal, summary and deep. | Inconclusive. Another client was active and median CPU use before minimal launches reached 41%. The judge also has deterministic regression, mismatch, noise, dropped-sample and deep-only gain cases. |
| #174 | Four channels crossed x = 64. Each cycle built 308 stone cells and filled 44 liquid cells, including 16 in the second region. Three measured cycles after one warmup gave a median of 6,089.6 ms. | The driver required correct water levels, drainage, demolition and settled queues. Tick delays and polling are included. |
| #175 | The same column `[56,48]` settled at 123 loaded chunks in both conditions. Clear midday and foggy night warm frame p95 were 7.47 and 7.18 ms. GPU coverage was 124/124 and 120/122 respectively. | One lap illustrates the evidence. Two missing samples remain missing. It cannot establish a lighting speedup. |
| #168 and #176 | Two warmups and 12 measured load/unload laps lost no frames. All three windows had a median of 179,730,448 logical GPU bytes. BEAM memory changed by −689,312 bytes. | Stable reuse within the declared budgets for this route and duration. OS residency was unavailable. Longer-period growth is still possible. |

### Release isolation

The package audit examined the engine, public API and plugin BEAM files, the
client and all 14 embedded game shaders. The staged executable ignored the
development switches. The optimized development control produced measurements.
The 270 disassembled functions in Characters, ClientPort, Collision, Region,
Runner and Step matched the Phase 1 production build after excluding line
records, source locations in log messages and compiler-generated closure IDs.
The Rust production build uses the original wgpu types and excludes diagnostic
modules and call sites through conditional compilation. These checks establish
structural isolation. They do not measure a zero-millisecond timing difference.

### Proof review

**Updated** — The [hosted mutation](https://github.com/nahharris/wyram/actions/runs/51789030618/job/160105805354)
used the current frame at collection. TLC rejected state 5 with submitted
frame 1 and reported origin 2. The [clean hosted run](https://github.com/nahharris/wyram/actions/runs/51789030829/job/160105806110)
at `2b073543` explored 143 states, 71 distinct, to depth 9. The model projects
one independent slot through five frames. The implementation has four.
See the [finite bounds](../verification/README.md) and the Rust tests for
out-of-order collection, busy slots, failed timestamps and pass overflow.

**In sync** — TraceHistory publication and loss accounting, packet replacement,
character authority and Mesh generation checks retain their rules. The new
presentation receipt checks the current generation again at draw time.
The existing Mesh model only covers acceptance of work. Display, OS clocks,
driver memory, callback cost and statistical inference remain empirical.
