"""Compare Wyram's GitHub Actions attempts. Requires Python 3.10+ and gh."""

import argparse
import hashlib
import io
import json
import re
import subprocess
import zipfile
from collections import defaultdict
from dataclasses import dataclass
from datetime import datetime
from statistics import median
from threading import Timer

from kani_timings import kani_timings


def api(path, *flags):
    return subprocess.check_output(
        ["gh", "api", "repos/{owner}/{repo}/actions/runs/" + path, *flags]
    )


def timestamp(value):
    if value:
        return int(datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp())


def elapsed(start, end):
    return end - start if start is not None else None


def duration(seconds):
    if seconds is None or seconds < 0:
        return "?"
    minutes, seconds = divmod(round(seconds), 60)
    return f"{minutes}:{seconds:02}"


def label(name):
    # Job and step names may come from a pull request. Keep Markdown inert.
    return "`" + re.sub(r"[^ -~]|`|\|", " ", name) + "`"


def windows(job):
    return any(tag.startswith("windows-") for tag in job["labels"])


def inputs(job, jobs):
    # REST does not expose needs. Infer the plan, the two gates and their reporter.
    if job["name"] == "measurement":
        return [j for j in jobs if j["name"] in ("windows", "verification")]
    if job["name"] == "verification":
        return [j for j in jobs if j["name"].startswith("parts /")]
    if job["name"] == "windows":
        return [j for j in jobs if j is not job and windows(j)]
    return [j for j in jobs if j is not job and j["name"] == "plan"]


def chain(job, jobs, metric):
    parent = max(inputs(job, jobs), key=lambda j: j[metric], default=None)
    return [*chain(parent, jobs, metric), job] if parent else [job]


def active_time(path):
    return sum(job["seconds"] for job in path)


def describe(path):
    return " -> ".join(label(job["name"]) for job in path) + f" ({duration(active_time(path))} active)"


def phases(job):
    for step in job["steps"]:
        name = step["name"]
        if step["conclusion"] == "skipped" or name in ("Set up job", "Complete job"):
            continue
        if not windows(job) and job["name"] != "verification" and "cache" not in name.lower():
            continue
        start, end = timestamp(step.get("started_at")), timestamp(step.get("completed_at"))
        if start and end:
            yield f"{label(name.split('@')[0])} {duration(end - start)}"


def first_failure(jobs):
    for job in jobs:
        if job["conclusion"] in ("failure", "timed_out", "startup_failure"):
            failed = [(timestamp(s["completed_at"]), s["name"]) for s in job["steps"]
                      if s["conclusion"] == "failure" and s.get("completed_at")]
            if failed or job["end"]:
                time, step = min(failed, default=(job["end"], "job end"))
                yield time, job["name"], step


def cache_events(text):
    """Only terminal cache messages count. A successful action can miss or do nothing."""
    for verb, key in re.findall(
        r'^(?:mise )?[Cc]ache (restored from key|saved(?: from [^\n]+)? with key|'
        r'not found for(?: input keys)?):? "?([^\s",]+)', text, re.M
    ):
        event = {"restored": "hit", "saved": "saved", "not": "miss"}[verb.split()[0]]
        yield f"{event} {label(key[:64])}"
    # rust-cache can restore a prefix match even when its cache-hit output is false.
    for key, full in re.findall(r'^Restored from cache key "([^"\n]+)" full match: (true|false)\.', text, re.M):
        yield f"{'hit' if full == 'true' else 'partial hit'} {label(key[:64])}"
    if re.search(r"^No cache found\.\r?$", text, re.M):
        yield "miss"
    if re.search(r"^(Cache up-to-date\.|Cache hit occurred on the primary key .+, not saving cache\.)\r?$",
                 text, re.M):
        yield "save skipped"


def action_rows(name, text):
    # The jobs API only times the outer composite. Match each end to its own
    # start, including post-job actions which reuse the same display names.
    actions = {}
    post = ""
    for marker in re.finditer(
        r"^##\[start-action display=([^;\n]+);id=([^\]\n]+)\]|"
        r"^##\[end-action id=([^;\n]+);outcome=(\w+);.*duration_ms=(\d+)\]|"
        r"^Post job cleanup\.\r?$", text, re.M
    ):
        title, start, end, outcome, ms = marker.groups()
        if start:
            actions[start] = (title.split("@")[0][:128], marker.end())
        elif not end:
            post = "Post "
        elif end in actions:
            title, offset = actions.pop(end)
            cache = ""
            if title.startswith(("Cache ", "Run jdx/mise-action", "Run actions/cache", "Run Swatinem/rust-cache")):
                if outcome == "skipped":
                    cache = "skipped"
                else:
                    cache = ", ".join(cache_events(text[offset:marker.start()])) or "unknown"
            yield f"| {name} | {label(post + title)} | {outcome} | {ms} | {cache} |"
    # Older Windows jobs ran mise directly, without nested action markers.
    if "##[start-action " not in text:
        for block in re.split(r"^##\[group\]Run |^Post job cleanup\.", text, flags=re.M):
            if block.startswith("jdx/mise-action@"):
                yield f"| {name} | mise | ? | ? | {', '.join(cache_events(block)) or 'unknown'} |"
    if "Creating dialyxir_" in text:
        yield f"| {name} | Built Dialyzer PLTs | | | |"


def show_actions(rows):
    print("<details><summary>Cache evidence and composite action timings</summary>\n")
    print("| Job | Action | Outcome | Milliseconds | Cache evidence (key prefixes) |\n|---|---|---|---:|---|")
    print("\n".join(rows) or "| | | | | Unknown |")
    print("\n</details>\n")


def log_text(raw):
    return re.sub(r"^\S+Z ", "", raw.decode("utf-8-sig", "replace"), flags=re.M)


def job_log(job_id):
    # The workflow is still running. Bound both the read and time spent on gh.
    limit = 4 * 1024 * 1024
    cmd = ["gh", "api", f"repos/{{owner}}/{{repo}}/actions/jobs/{job_id}/logs", "--allow-escape-sequences"]
    with subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) as proc:
        timeout = Timer(10, proc.kill)
        timeout.start()
        try:
            raw = proc.stdout.read(limit + 1)
            if len(raw) > limit:
                proc.kill()
            elif proc.wait() == 0:
                return log_text(raw)
        finally:
            timeout.cancel()


def windows_evidence(jobs):
    rows = []
    completed = [j for j in jobs if windows(j) and j["status"] == "completed" and j["runner_id"]]
    for i, job in enumerate(completed):
        name = label(job["name"])
        text = job_log(job["id"]) if i < 5 else None
        details = list(action_rows(name, text)) if text else []
        # Keep log-derived output bounded in the hosted Markdown summary.
        if details and sum(map(len, details)) <= 64 * 1024:
            rows.extend(details)
        else:
            rows.append(f"| {name} | | | | Unknown |")
    show_actions(rows)


def log_evidence(path, jobs):
    """Read the attempt's job logs in memory. Never unpack or execute log content."""
    raw = api(path + "/logs", "--allow-escape-sequences")
    job_names = {j["name"].replace("/", "_") for j in jobs}
    harnesses, exunit, rust, rows = [], [], [], []
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        if sum(f.file_size for f in archive.infolist()) > 64 * 1024 * 1024:
            print("Skipping logs over 64 MiB.\n")
            return
        for file in archive.infolist():
            job = re.fullmatch(r"\d+_([^/]+)\.txt", file.filename)
            if not job or job[1] not in job_names:  # Skip per-step and carried-over logs.
                continue
            text = log_text(archive.read(file))
            name = label(job[1].replace(" _ ", " / "))
            rows.extend(action_rows(name, text))
            exunit.extend(re.findall(r"^Result: (\d+) passed", text, re.M))
            rust.extend(re.findall(r"^test result: (?:ok|FAILED)\. (\d+) passed; \d+ failed; (\d+) ignored;",
                                   text, re.M))
            harnesses.extend((harness, name, seconds) for harness, seconds in kani_timings(text))

    passed = sorted((count for count, _ in rust), key=int)
    ignored = sum(int(count) for _, count in rust) if rust else "?"
    print(f"Observed passes by suite. ExUnit {', '.join(sorted(exunit, key=int)) or '?'}. "
          f"Rust {', '.join(passed) or '?'}. Rust reported {ignored} ignored across suite runs.\n")
    show_actions(rows)
    if not harnesses:
        print("Per-harness timings unavailable.\n")
        return
    names = "\n".join(sorted(h for h, _, _ in harnesses))
    digest = hashlib.sha256(names.encode()).hexdigest()[:12]
    print(f"<details><summary>{len(harnesses)} timed Kani harnesses, name digest {digest}</summary>\n")
    print("| Harness | Job | Verification seconds |\n|---|---|---:|")
    for harness, job, seconds in sorted(harnesses):
        print(f"| {label(harness)} | {job} | {seconds} |")
    print("\n</details>\n")


def attempt_jobs(run, jobs):
    retry = run["run_attempt"] > 1
    start = timestamp(run.get("run_started_at")) if retry else None
    for job in jobs:
        if job["run_attempt"] != run["run_attempt"]:
            continue
        job["start"] = timestamp(job.get("started_at"))
        job["end"] = timestamp(job.get("completed_at"))
        if retry:
            # GitHub copies earlier results with fresh IDs, attempt numbers and
            # creation times. Only execution timestamps identify rerun work.
            times = [t for t in (job["start"], job["end"]) if t is not None]
            if start is None or not times or min(times) < start:
                continue
        yield job


@dataclass(kw_only=True)
class Metrics:
    from_attempt_seconds: int | None = None
    from_first_job_seconds: int | None = None
    first_failure_seconds: int | None = None
    slowest_shard_seconds: int | None = None
    runner_minutes: float | None = None


def report(run, jobs, created, case, groups, expected):
    attempt = run["run_attempt"]
    start = created if attempt == 1 else timestamp(run.get("run_started_at"))
    status = run["conclusion"] or run["status"]
    print(f"## [{run['name']} #{run['run_number']}.{attempt}]({run['html_url']}/attempts/{attempt}) "
          f"{run['head_sha'][:12]} ({case}, {status})\n")
    if attempt > 1 and start is None:
        print("Retry start unavailable. Cannot attribute work to this attempt.\n")
    active = [j for j in jobs if j["runner_id"] and j["start"] and j["end"]]
    for job in active:
        job["seconds"] = job["end"] - job["start"]
    minutes = active_time(active) / 60
    # Count the reporter's cost after it finishes, but never let it set feedback time.
    work = [j for j in active if j["name"] != "measurement"]
    checks = [j for j in jobs if j["name"] != "measurement"]
    tags = {tag for j in checks if j["runner_id"] for tag in j["labels"]}
    runners = ", ".join(sorted(tags)) or "unknown runners"
    print(f"{run['event']} on {label(runners)}.\n")
    missing = [f"{label(j['name'])} ({j['conclusion'] or j['status']})" for j in jobs if j not in active]
    if missing:
        print("Outside measured runner time " + ", ".join(missing) + ".\n")
    failure = min(first_failure(checks), default=None)
    feedback = elapsed(start, failure[0]) if failure else None
    if failure:
        time, name, step = failure
        print(f"First failure **{duration(elapsed(created, time))}** from creation, "
              f"{duration(feedback)} into attempt, "
              f"{label(name)} / {label(step)}.\n")
    elif status == "failure":
        print("First failure time unavailable.\n")
    gates = {"windows", "verification"} if run["name"] == "CI" else {"verification"}
    kind = "initial" if attempt == 1 else "retry"
    measured = tuple(sorted(j["name"] for j in work))
    partial = not (expected | gates).issubset(measured)
    if partial:
        print("Partial attempt. Timings cover only the observed work.\n")
    group = groups[case, run["name"], run["event"], runners, kind, status, measured if partial else None]
    if not work:
        cost = f" ({minutes:.1f} measured runner-min)" if active else ""
        print(f"No completed checks with runner timings{cost}.\n")
        group.append(Metrics(first_failure_seconds=feedback, runner_minutes=minutes if active else None))
        return
    results = work if partial else [j for j in work if j["name"] in gates]
    last = max(results, key=lambda j: j["end"])
    first = min(j["start"] for j in work)
    longest = max((chain(j, work, "seconds") for j in results), key=active_time)
    slowest = max((j["seconds"] for j in work if re.search(r"\((kani-\d+|client)\)", j["name"])),
                  default=None)
    span = elapsed(start, last["end"])
    group.append(Metrics(from_attempt_seconds=span, from_first_job_seconds=last["end"] - first,
                         first_failure_seconds=feedback, slowest_shard_seconds=slowest, runner_minutes=minutes))
    print(f"From creation **{duration(elapsed(created, last['end']))}**, "
          f"from attempt **{duration(span)}**, "
          f"from first job **{duration(last['end'] - first)}**, "
          f"**{minutes:.1f} runner-min**.\n")
    print(f"Finished last {describe(chain(last, work, 'end'))}. "
          f"Longest active chain {describe(longest)}. "
          f"Slowest ordinary Kani shard **{duration(slowest)}**.\n")
    print("| Job | Result | Dependency wait | Unexplained | Queue estimate | Active | Phases |")
    print("|---|---|---:|---:|---:|---:|---|")
    for job in active:
        ready = max((j["end"] for j in inputs(job, work)), default=start)
        queued = timestamp(job.get("created_at"))
        gap = queue = None
        if ready is not None:
            gap = max(0, queued - ready) if queued else job["start"] - ready
            queue = job["start"] - max(ready, queued) if queued else None
        print(f"| [{label(job['name'])}]({job['html_url']}) | {job['conclusion']} "
              f"| {duration(elapsed(start, ready))} | {duration(gap)} | {duration(queue)} "
              f"| {duration(job['seconds'])} | {', '.join(phases(job))} |")
    print()


def compare(groups):
    def middle(values):
        return median(values) if None not in values else None

    print("## Medians by case (m:ss unless noted)\n")
    print("| Case | Workflow | Runners | Attempt | Result | n | From attempt | From first job | "
          "First failure | Slowest ordinary Kani shard | Runner-min |")
    print("|---|---|---|---|---|---:|---:|---:|---:|---:|---:|")
    for (case, workflow, event, runners, kind, result, partial), samples in groups.items():
        if partial is not None:
            kind += " (partial) " + (", ".join(map(label, partial)) or "no measured checks")
        cost = middle([s.runner_minutes for s in samples])
        print(f"| {case} | {workflow} ({event}) | {label(runners)} | {kind} | {result} | {len(samples)} | "
              f"{duration(middle([s.from_attempt_seconds for s in samples]))} | "
              f"{duration(middle([s.from_first_job_seconds for s in samples]))} | "
              f"{duration(middle([s.first_failure_seconds for s in samples]))} | "
              f"{duration(middle([s.slowest_shard_seconds for s in samples]))} | "
              + (f"{cost:.1f}" if cost is not None else "?") + " |")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    logs = parser.add_mutually_exclusive_group()
    logs.add_argument("--logs", action="store_true",
                      help="also inspect cache, test and Kani evidence in completed attempt logs")
    logs.add_argument("--windows-logs", action="store_true",
                      help="report the latest attempt only, including cache evidence from completed Windows jobs")
    syntax = "[CASE=]RUN_ID[.ATTEMPT][,...]"
    parser.add_argument("runs", nargs="+", metavar=syntax,
                        help="label one attempt (default 1) per ID, leaving other attempts unclassified")
    args = parser.parse_args()
    cases = defaultdict(dict)
    item = r"[0-9]+(?:\.[1-9][0-9]*)?"
    for spec in args.runs:
        if not re.fullmatch(rf"(?:[\w-]+=)?{item}(?:,{item})*", spec):
            parser.error(f"expected {syntax}, got {spec!r}")
        case, _, ids = spec.rpartition("=")
        for target in ids.split(","):
            run_id, _, attempt = target.partition(".")
            number = int(attempt or 1)
            if number in cases[run_id]:
                parser.error(f"repeated attempt {run_id}.{number}")
            cases[run_id][number] = case or "unclassified"

    groups = defaultdict(list)
    for run_id, labels in cases.items():
        run = json.loads(api(run_id))
        if run["name"] not in ("CI", "Proofs"):
            parser.error(f"run {run_id} is outside Wyram CI and Proofs")
        # Even a latest-only report needs the original check names to spot
        # a partial retry when both gates ran but some parts were omitted.
        last = run["run_attempt"]
        if max(labels) > last:
            parser.error(f"run {run_id} has only {last} attempt(s)")
        numbers = [1, last] if args.windows_logs and last > 1 else range(1, last + 1)
        expected = set()
        for number in numbers:
            path = f"{run_id}/attempts/{number}"
            pages = json.loads(api(path + "/jobs?per_page=100", "--paginate", "--slurp"))
            listed = [j for page in pages for j in page["jobs"]]
            expected.update(j["name"] for j in listed if j["name"] != "measurement")
            if args.windows_logs and number != last:
                continue
            attempt = run if number == last else json.loads(api(path))
            jobs = list(attempt_jobs(attempt, listed))
            case = labels.get(number, "unclassified")
            report(attempt, jobs, timestamp(run.get("created_at")), case, groups, expected)
            if args.windows_logs:
                windows_evidence(jobs)
            elif args.logs and attempt["status"] != "completed":
                print("Attempt still in progress. Skipping attempt logs.\n")
            elif args.logs and jobs:
                try:
                    log_evidence(path, jobs)
                except (subprocess.CalledProcessError, zipfile.BadZipFile):
                    print("Attempt logs unavailable. Cache, test and harness evidence unknown.\n")
    if sum(map(len, groups.values())) > 1:
        compare(groups)


if __name__ == "__main__":
    main()
