# Compare CI and Proofs runs

Open **measurement** in an Actions run summary for a first look at the
completed jobs. This optional job runs after the required results. It can
still be waiting for a runner when those results are ready. A superseded
run may have no summary.

From a Wyram checkout, use Python 3.10+ and a current GitHub CLI signed in
with read access to Actions. Copy numeric run IDs from the URLs. This reads
hosted data only. To repeat the five-run sample in [#218](https://github.com/nahharris/wyram/issues/218),
run

```sh
python scripts/ci-report.py --logs baseline=51737559512,51749270618,51755156470,51759446966,51777914912
```

Append groups such as `cold=ID` and `warm=ID,ID` with your own IDs in the
same command. A bare ID works too. Set `GH_REPO=nahharris/wyram` if your
checkout points to a fork. Omit `--logs` for a faster report.

- **Check comparability first.** Confirm the same inputs, check coverage
  and runner types. Label each case from its actual cache state. A tool
  restore alone says nothing about a warm build. With `--logs`, inspect
  cache restores, misses and saves, ExUnit and Rust pass counts, and the
  Kani table. Its digest covers sorted timed names including duplicates.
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
  These are the only dependencies inferred. Queue estimates run from job
  creation or dependency completion, whichever came later, to job start.
  Other pre-start gaps are unexplained. For example, [run 252](https://github.com/nahharris/wyram/actions/runs/51759446966)
  waited 13:09 for a six-second audit job.
- **Compare costs alongside latency.** Runner-minutes sum completed job
  durations, including overlapping work. The baseline median was 134.8.
  Rerun the command after completion to include the reporter's own cost.
  Compare the medians for successful initial runs separately from failures,
  cancellations, retries and partial samples. Add the individual attempt
  costs for the full cost of a retried revision.

`?` means unknown or inapplicable. Missing or expired logs, changed log
formats and archives over 64 MiB can leave gaps. Kani times come from its
per-worker verification output. Use the required results and inventory
audit to judge correctness.
