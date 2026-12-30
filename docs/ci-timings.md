# Compare CI and Proofs runs

Open **measurement** in the summary of a complete CI run for a first look at the
completed jobs. Complete runs happen at night if main has changed and when someone starts CI by hand.
Other runs skip checks that already passed, so their times are not comparable.
The job starts after the required results. A superseded
run may have no summary. CI uses `--windows-logs` to include cache evidence
from completed Windows jobs in the latest attempt. It reads at most five
job logs, allowing 10 seconds and 4 MiB each. Unavailable logs leave gaps.

From a Wyram checkout, use Python 3.10+ and a current GitHub CLI signed in
with read access to Actions. Copy numeric run IDs from the URLs. This reads
hosted data only. To repeat the five-run sample in [#218](https://github.com/nahharris/wyram/issues/218),
run

```sh
python scripts/ci-report.py --logs baseline=51737559512,51749270618,51755156470,51759446966,51777914912
```

Append groups such as `cold=ID` and `warm=ID,ID` with your own IDs in the
same command. A case labels only attempt 1 unless you specify an attempt
with `ID.2`, `ID.3`, etc. The report still includes every attempt once.
Bare IDs and attempts without a label appear as `unclassified`. Set
`GH_REPO=nahharris/wyram` if your checkout points to a fork. Omit `--logs`
for a faster report.

- **Check comparability first.** Confirm the same inputs, check coverage
  and runner types. Label each case from its actual cache state. A tool
  restore alone says nothing about a warm build. With `--logs`, inspect
  cache restores, misses and saves, ExUnit and Rust pass counts, and the
  Kani table. Rust ignored counts include repeated suite runs across
  profiles. The Kani digest covers sorted timed names including duplicates.
  Counts can flag changes but cannot establish equivalent coverage. The
  baseline grew from 164 to 178 timed harnesses in run 254.
- **Read the clocks in minutes and seconds.** Each attempt links to its
  jobs and revision. The first attempt starts at workflow creation. Retries
  start at their own run start and include only rerun jobs. The first
  failing step's end approximates actionable feedback, falling back to job
  end. The last check sets the elapsed time. The baseline medians were
  29:58 from creation and 29:17 from first job start. The issue used first
  log output, a slightly later boundary.
- **Separate waiting from work.** The last chain follows the last finishing
  input into `verification` (proof parts) or `windows` (Windows runners).
  Those wait for `plan`, and the optional reporter waits for the required
  results. These are the only dependencies inferred. Queue estimates run from job
  creation or dependency completion, whichever came later, to job start.
  Other pre-start gaps are unexplained. For example, [run 252](https://github.com/nahharris/wyram/actions/runs/51759446966)
  waited 13:09 for a six-second audit job.
- **Compare costs alongside latency.** Runner-minutes sum completed job
  durations, including overlapping work. The baseline median was 134.8.
  Rerun the command after completion to see the reporter's own row and
  include its cost. It never determines the last required result.
  Compare the medians for successful initial runs separately from failures,
  cancellations, retries and partial samples. Add the individual attempt
  costs for the full cost of a retried revision.

`?` means unknown or inapplicable. Missing or expired logs, changed log
formats and archives over 64 MiB can leave gaps. `--logs` reads only
completed attempts' archives. Kani times come from its
per-worker verification output. Use the required results and inventory
audit to judge correctness.

## Check a partial retry

```sh
python scripts/ci-report.py --logs cold=51800073479 warm=51800073479.2 base=51783622514
```

[264.1](https://github.com/nahharris/wyram/actions/runs/51800073479/attempts/1)
and [257.1](https://github.com/nahharris/wyram/actions/runs/51783622514/attempts/1)
used 154.1 and 144.9 runner-minutes respectively. Each timed 178 Kani
harnesses. Windows missed the PLT, Hex and Cargo caches in 264.1 and
restored all three in [264.2](https://github.com/nahharris/wyram/actions/runs/51800073479/attempts/2).
That warm retry failed at package download after 19:01. It used 19.1
runner-minutes including `measurement`. The 120.9 minutes of proof work
and audit belong to 264.1 alone.

GitHub can copy earlier jobs into a retry with new IDs, attempt numbers
and creation times. The reporter checks job start and finish times against
the retry start before counting work, failures or log evidence. It needs
at least one execution timestamp and the retry start to attribute a job,
and both job timestamps to measure its cost. Archive logs are matched by
job name. A retry is partial if a gate or any required job seen in the
job lists lacks a measured run, even when both gates reran. The latest-only
`--windows-logs` report reads the initial job list to check for omissions.
Partial medians group attempts by the exact names of the checks measured
again. The optional reporter contributes to cost only.

To exercise the case where **both gates rerun**, replay the job metadata
in Bash. GitHub copied the first Kani shard from job `160140995641` to
`160154408810` with attempt 2 and the original execution times. Leave all
those copies intact and move just the nine-second audit into the retry.
This changes only the report input in memory. Exclude this example from
hosted measurements.

```sh
(cd scripts && python - <<'PY'
import json, runpy
from collections import defaultdict

ci = runpy.run_path("ci-report.py")
def read(suffix):
    return json.loads(ci["api"]("51800073479" + suffix))

retry = read("/attempts/2")
jobs = {j["name"]: j for j in read("/attempts/2/jobs")["jobs"]}
jobs["verification"].update(started_at="2026-12-25T15:06:00Z", completed_at="2026-12-25T15:06:09Z")
fresh = list(ci["attempt_jobs"](retry, jobs.values()))
groups = defaultdict(list)
ci["report"](retry, fresh, ci["timestamp"](read("")["created_at"]), "replay", groups, jobs.keys() - {"measurement"})
ci["compare"](groups)
PY
)
```

Expect a partial row listing only `verification` and `windows`, 19.3
runner-minutes including the reporter, and `?` for slowest Kani shard.

## Read the cache evidence

The action outcome and milliseconds cover the whole action, including
setup or cleanup. A successful action can miss. The cache column reports
explicit restore, miss and save messages. A partial hit restored a fallback
key. A skipped post-job cache action did not run. An action that ran but
emitted no recognized result shows `unknown`, even if it started an upload.
Key prefixes can coincide. Check the full keys in Actions before inferring
that two jobs used the same entry.

To check the report against two historical attempts, run

```sh
python scripts/ci-report.py --logs failed=51792397202 base=51783622514
```

In [260.1](https://github.com/nahharris/wyram/actions/runs/51792397202/attempts/1),
Windows restored mise, missed the Dialyzer, Hex and Cargo caches and skipped
all three post-job saves. Cargo took 5,204 ms. The reporter ran for nine
seconds after a 13-second queue. In
[257.1](https://github.com/nahharris/wyram/actions/runs/51783622514/attempts/1),
Windows missed and saved mise during setup. Substitute `--windows-logs`
to check the same Windows evidence through the hosted report's job-log path.
