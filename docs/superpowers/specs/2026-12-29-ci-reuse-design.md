# CI that skips what already passed

## Why

GitHub runs at most 20 of our jobs at once. Every push starts 15, or 12 on a `proofs/` branch, whatever changed. In the 387 CI and Proofs runs from 2026-12-25 to 2026-12-29, one job in ten waited more than 20 minutes for a runner. About 84% of the runner time went to proofs. Merging into main repeated everything that the pull request had just passed.

## Goals

- A check runs only if its exact inputs have not passed before.
- Two complete runs fit within the 20 jobs.
- Skipping never hides a failure. When in doubt, the check runs.

Not goals: faster Windows tests, reuse for single Kani harnesses, vibra's handling of stacked pull requests, checks for `web/`.

## Approaches

| | Jobs in the replay | Runner hours | Trade |
| --- | ---: | ---: | --- |
| Today | 5,283 | 1,058 | |
| Compare with the base branch, as vibra does | 2,381 | 670 | Proven there. A long pull request such as #386 repeats every check that it ever touched on each push. |
| **Reuse results of the same inputs** | 1,802 | 505 | Needs a correct list of inputs for each check. |
| Only pack the work into fewer jobs | 3,348 | 1,058 | Smallest change. Still checks everything. |

Hannah picked reuse on 2026-12-29. The replay ran the history of those 387 runs through each rule with the job layout below. It uses average job times and counts cancelled runs as finished, so read it as a comparison and not a forecast.

## Checks

| Check | Reads | Jobs |
| --- | --- | ---: |
| `logic`: Lean, Lynx, TLC | `verification/{lean,lynx,tla,noise}`, the plugin API, the translated engine modules, the audited structures of the plugin | 1 |
| `kani-core`: 161 harnesses | `wyram_core`, `verification/kani`, the client files that its proofs include | 5 |
| `kani-client`: 72 harnesses | The included client files, `wyram_core`, `verification/kani` | 1 |
| `engine`: format, Credo, Dialyzer, plugins, ExUnit | `apps`, `plugins`, `test`, `scripts`, `bench`, `config`, `wyram_core`, `wyram_nif`, a few client files, `docs/plugins.md` | 1 |
| `rust`: format, Clippy, workspace and optimized tests | `native`, the files outside it that Rust includes | 1, shared with `game` |
| `game`: launchers, agent sessions, playground, survival smoke test, model import | Everything that `engine` and `rust` read | with `rust` |
| `package`: the Windows release and its audit | What ships, and the packaging scripts | 1 |

The playground test, the survival smoke test and the model import move from the engine job to `game`. They are its only steps that need the client.

A complete run is 10 working jobs. The longest should take about 27 minutes. Today the Kani shards take between 21 and 29, because 41 of the 233 harnesses are newer than the committed timings. Those are refreshed too.

## How a check is skipped

1. A `plan` job lists the files of the checked revision. For pull requests this is the merge with the base.
2. Each check has one list of inputs. Its **fingerprint** is a hash of their paths and contents, the pinned tool versions, and the CI files that define the check.
3. If a passing result with that fingerprint exists, the check is skipped and the summary links the run that passed. Otherwise it runs.
4. A result is recorded only after every part of a check passed, including the Kani audit. It is a small artifact named after the check and fingerprint. GitHub keeps it for 90 days, after which the check runs again.

Three rules keep this safe.

- **A file that no list mentions counts as an input of every check.** Prose and most of `web/` are named explicitly as read by no check.
- **Each job checks out only the files on its list.** Reading anything else fails with a missing file, so a gap in a list shows up as a failure. A search over a folder can find fewer files without failing, so such folders are listed whole.
- **Only results from this repository's own branches count.** Results from forks never do. If the lookup fails, the check runs.

## When things run

- **Pull requests and pushes to main** run the checks without a passing result.
- **Every night at 03:00 (UTC−3)** everything runs from scratch if main has changed since the last complete run. If a check fails there, earlier results with its fingerprint stop counting. A complete run can also be started by hand. This also covers what a fingerprint cannot see, such as a new runner image.
- **A `proofs/` branch** runs the proofs without a passing result. A line such as `Proofs: caverns, every_realm_leaves_the_others` in its last commit message runs only the matching harnesses in one job, or only `logic`. Such a run records nothing. A name that matches nothing fails.

## Closing jobs

`windows` stays the only check that GitHub requires before a merge, as Hannah decided. It covers `engine`, `rust`, `game` and `package`. `verification` covers the proofs and stays visible without blocking. They have to remain two jobs, because one shared job would make failed proofs block the merge. Each accepts a check only if it passed in this run or the plan names the earlier passing run.

The `measurement` job moves to the nightly run and stays available by hand.

## Left to the builder

The format of the lists, the names of scripts, and how work is packed into jobs. The planner is Python from the runner's own image, with tests that run in the `plan` job. `verify.sh` keeps its audit that every harness ran exactly once.

## Done when

- Planner tests cover a changed input, an unlisted file, a renamed or deleted file, a result from a fork, a failed lookup and a later nightly failure.
- Hosted runs show each of these: a prose change starts no working job, a Lean change starts one, a repeated push reuses its results, a read outside the list fails, a broken proof still fails, a named proof runs alone, and a complete run uses 10 working jobs.
- `AGENTS.md`, the verify-wyram skill, the proof guide and `docs/ci-timings.md` describe the new rules.
- The survival branch (#386) has main merged into it.
