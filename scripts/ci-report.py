"""Compare Wyram's GitHub Actions attempts. Requires Python 3.10+ and gh."""

import argparse
import hashlib
import io
import json
import re
import subprocess
import zipfile
from collections import defaultdict
from datetime import datetime
from statistics import median


def api(path, *flags):
    return subprocess.check_output(
        ["gh", "api", "repos/{owner}/{repo}/actions/runs/" + path, *flags]
    )


def timestamp(value):
    if value:
        return int(datetime.fromisoformat(value.replace("Z", "+00:00")).timestamp())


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
    # REST does not expose needs. Only infer Wyram's two fan-ins.
    if job["name"] == "verification":
        return [j for j in jobs if j["name"].startswith("parts /")]
    if job["name"] == "windows":
        return [j for j in jobs if j is not job and windows(j)]
    return []


def chain(job, jobs, metric):
    parent = max(inputs(job, jobs), key=lambda j: j[metric], default=None)
    return [parent, job] if parent else [job]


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
        start, end = timestamp(step["started_at"]), timestamp(step["completed_at"])
        if start and end:
            yield f"{label(name.split('@')[0])} {duration(end - start)}"


def first_failure(jobs):
    for job in jobs:
        if job["conclusion"] in ("failure", "timed_out", "startup_failure"):
            failed = [(timestamp(s["completed_at"]), s["name"]) for s in job["steps"]
                      if s["conclusion"] == "failure" and s["completed_at"]]
            if failed or job["end"]:
                time, step = min(failed, default=(job["end"], "job end"))
                yield time, job["name"], step


def log_evidence(path):
    """Read the attempt's job logs in memory. Never unpack or execute log content."""
    raw = api(path + "/logs", "--allow-escape-sequences")
    harnesses, caches, exunit, rust, nested = [], [], [], [], []
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        if sum(f.file_size for f in archive.infolist()) > 64 * 1024 * 1024:
            print("Skipping logs over 64 MiB.\n")
            return
        for file in archive.infolist():
            job = re.fullmatch(r"\d+_([^/]+)\.txt", file.filename)
            if not job:  # Skip duplicate per-step logs.
                continue
            text = archive.read(file).decode("utf-8-sig", "replace")
            text = re.sub(r"^\S+Z ", "", text, flags=re.M)
            name = label(job[1].replace(" _ ", " / "))
            # Composite actions expose only the outer step in the jobs API.
            actions = {key: title for title, key in re.findall(
                r"^##\[start-action display=([^;\n]+);id=([^\]\n]+)\]", text, re.M)}
            for key, outcome, ms in re.findall(
                r"^##\[end-action id=([^;\n]+);outcome=(\w+);.*duration_ms=(\d+)\]", text, re.M
            ):
                if key in actions and outcome != "skipped":
                    nested.append(f"| {name} | {label(actions[key].split('@')[0])} | {outcome} | {ms} |")
            for action, key in re.findall(
                r'^(?:mise )?[Cc]ache (restored from key|saved with key|not found for(?: input keys)?):? "?([^\s",]+)',
                text, re.M):
                caches.append(f"{name} {action} {label(key[:64])}")
            if "Creating dialyxir_" in text:
                caches.append(f"{name} built Dialyzer PLTs")
            exunit.extend(re.findall(r"^Result: (\d+) passed", text, re.M))
            rust.extend(re.findall(r"^test result: ok\. (\d+) passed", text, re.M))
            # Kani interleaves workers. Match each duration to its own thread.
            pending = {}
            for thread, harness, seconds in re.findall(
                r"^(?:Thread (\d+): )?(?:Checking harness ([\w:]+)\.\.\.|Verification Time: ([\d.]+)s)",
                text, re.M
            ):
                if harness:
                    pending[thread] = harness
                elif thread in pending:
                    harnesses.append((pending.pop(thread), name, seconds))

    print(f"Observed passes by suite. ExUnit {', '.join(sorted(exunit, key=int)) or '?'}. "
          f"Rust {', '.join(sorted(rust, key=int)) or '?'}.\n")
    print("<details><summary>Cache evidence and composite action timings</summary>\n")
    print("Cache key prefixes and PLT builds\n")
    print("\n".join("- " + line for line in sorted(caches)) or "Unknown")
    if nested:
        print("\n| Job | Action | Outcome | Milliseconds |\n|---|---|---|---:|")
        print("\n".join(nested))
    print("\n</details>\n")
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


def report(run, jobs, created, case, groups):
    attempt = run["run_attempt"]
    start = created if attempt == 1 else timestamp(run["run_started_at"])
    status = run["conclusion"] or run["status"]
    print(f"## [{run['name']} #{run['run_number']}.{attempt}]({run['html_url']}/attempts/{attempt}) "
          f"{run['head_sha'][:12]} ({case}, {status})\n")
    for job in jobs:
        job["start"] = timestamp(job["started_at"])
        job["end"] = timestamp(job["completed_at"])
    active = [j for j in jobs if j["runner_id"] and j["start"] and j["end"]]
    for job in active:
        job["seconds"] = job["end"] - job["start"]
    minutes = active_time(active) / 60
    # Count the reporter's cost after it finishes, but never let it set feedback time.
    work = [j for j in active if j["name"] != "measurement"]
    runners = ", ".join(sorted({tag for j in work for tag in j["labels"]}))
    print(f"{run['event']} on {label(runners or 'unknown runners')}.\n")
    missing = [f"{label(j['name'])} ({j['conclusion'] or j['status']})" for j in jobs if j not in active]
    if missing:
        print("Outside measured runner time " + ", ".join(missing) + ".\n")
    failure = min(first_failure(j for j in jobs if j["name"] != "measurement"), default=None)
    if failure:
        time, name, step = failure
        print(f"First failure **{duration(time - created)}** from creation, "
              f"{duration(time - start)} into attempt, "
              f"{label(name)} / {label(step)}.\n")
    elif status == "failure":
        print("First failure time unavailable.\n")
    gates = {"windows", "verification"} if run["name"] == "CI" else {"verification"}
    absent = gates.difference(j["name"] for j in work)
    kind = "initial" if attempt == 1 else "retry"
    if absent or any(j["name"] != "measurement" and j not in active for j in jobs):
        kind += " (partial)"
    group = groups[case, run["name"], run["event"], runners, kind, status]
    if not work:
        print(f"No completed checks with runner timings ({minutes:.1f} measured runner-min).\n")
        group.append((None, None, None, None, minutes if active else None))
        return
    if absent:
        print("Observed span only. No timing for " + ", ".join(sorted(absent)) + " in this attempt.\n")
    results = work if absent else [j for j in work if j["name"] in gates]
    last = max(results, key=lambda j: j["end"])
    first = min(j["start"] for j in work)
    longest = max((chain(j, work, "seconds") for j in results), key=active_time)
    slowest = max((j["seconds"] for j in work if re.search(r"\(kani-\d+\)", j["name"])),
                  default=None)
    group.append((last["end"] - start, last["end"] - first,
                  failure[0] - start if failure else None, slowest, minutes))
    print(f"From creation **{duration(last['end'] - created)}**, "
          f"from attempt **{duration(last['end'] - start)}**, "
          f"from first job **{duration(last['end'] - first)}**, "
          f"**{minutes:.1f} runner-min**.\n")
    print(f"Finished last {describe(chain(last, work, 'end'))}. "
          f"Longest active chain {describe(longest)}. "
          f"Slowest ordinary Kani shard **{duration(slowest)}**.\n")
    print("| Job | Result | Dependency wait | Unexplained | Queue estimate | Active | Phases |")
    print("|---|---|---:|---:|---:|---:|---|")
    for job in work:
        ready = max((j["end"] for j in inputs(job, work)), default=start)
        queued = timestamp(job["created_at"])
        gap = max(0, queued - ready) if queued else job["start"] - ready
        queue = job["start"] - max(ready, queued) if queued else None
        print(f"| [{label(job['name'])}]({job['html_url']}) | {job['conclusion']} "
              f"| {duration(ready - start)} | {duration(gap)} | {duration(queue)} "
              f"| {duration(job['seconds'])} | {', '.join(phases(job))} |")
    print()


def compare(groups):
    print("## Medians by case (m:ss unless noted)\n")
    print("| Case | Workflow | Runners | Attempt | Result | n | From attempt | From first job | "
          "First failure | Slowest ordinary Kani shard | Runner-min |")
    print("|---|---|---|---|---|---:|---:|---:|---:|---:|---:|")
    for (case, workflow, event, runners, kind, result), samples in groups.items():
        *times, cost = [median(col) if None not in col else None for col in zip(*samples)]
        print(f"| {case} | {workflow} ({event}) | {label(runners)} | {kind} | {result} | {len(samples)} | "
              + " | ".join(map(duration, times)) + " | "
              + (f"{cost:.1f}" if cost is not None else "?") + " |")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--logs", action="store_true",
                        help="also inspect cache, test and Kani evidence in completed attempt logs")
    parser.add_argument("runs", nargs="+", metavar="[CASE=]RUN_ID[,RUN_ID...]")
    args = parser.parse_args()
    cases = {}
    for spec in args.runs:
        if not re.fullmatch(r"(?:[\w-]+=)?[0-9]+(?:,[0-9]+)*", spec):
            parser.error(f"expected [CASE=]RUN_ID[,RUN_ID...], got {spec!r}")
        case, _, ids = spec.rpartition("=")
        for run_id in ids.split(","):
            if run_id in cases:
                parser.error(f"repeated run {run_id}")
            cases[run_id] = case or "unclassified"

    groups = defaultdict(list)
    for run_id, case in cases.items():
        run = json.loads(api(run_id))
        if run["name"] not in ("CI", "Proofs"):
            parser.error(f"run {run_id} is outside Wyram CI and Proofs")
        for number in range(1, run["run_attempt"] + 1):
            path = f"{run_id}/attempts/{number}"
            attempt = run if number == run["run_attempt"] else json.loads(api(path))
            pages = json.loads(api(path + "/jobs?per_page=100", "--paginate", "--slurp"))
            jobs = [j for page in pages for j in page["jobs"] if j["run_attempt"] == number]
            report(attempt, jobs, timestamp(run["created_at"]), case, groups)
            if args.logs:
                try:
                    log_evidence(path)
                except (subprocess.CalledProcessError, zipfile.BadZipFile):
                    print("Attempt logs unavailable. Cache, test and harness evidence unknown.\n")
    if sum(map(len, groups.values())) > 1:
        compare(groups)


if __name__ == "__main__":
    main()
