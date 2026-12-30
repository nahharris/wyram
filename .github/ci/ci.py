"""Skip a CI check only if the same files passed it before.

plan ci|proofs             choose what this run has to check
close windows|verification accept a check that passed here or in an earlier run
withdraw                   after a complete run, forget earlier passes of what failed

checks.toml says what each check reads. The tests are in test_ci.py.
"""

from dataclasses import dataclass
import hashlib
from http.client import HTTPException
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tomllib
from urllib.request import Request, urlopen

PROOFS = "proofs"
WINDOWS = "windows"
# Large harnesses can exhaust a runner together, so each job runs them one after another.
CORE_JOBS = {
    "large-1": "batch realms",
    "large-2": "columns carvers expansion memory",
    "kani-1": "kani-1",
    "kani-2": "kani-2",
    "kani-3": "kani-3",
}
# The Windows job that runs each check. The client is built once for two of them.
JOB = {"engine": "engine", "rust": "client", "game": "client", "package": "package"}


@dataclass(frozen=True)
class Check:
    group: str
    inputs: tuple
    helpers: tuple


@dataclass(frozen=True)
class Config:
    checks: dict
    unread: tuple


def parse(text):
    data = tomllib.loads(text)
    shared = data.get("shared", {})

    def expand(entries):
        found = []
        for entry in entries:
            found += expand(shared[entry[1:]]) if entry.startswith("@") else [entry]
        return tuple(sorted(set(found)))

    checks = {name: Check(check["group"], expand(check["inputs"]), expand(check.get("helpers", [])))
              for name, check in data["checks"].items()}
    return Config(checks, tuple(data.get("unread", [])))


def load():
    return parse(Path(__file__).with_name("checks.toml").read_text(encoding="utf-8"))


def git(*args, **options):
    return subprocess.run(["git", *args], check=True, stdout=subprocess.PIPE, encoding="utf-8", **options).stdout


def tree():
    """Every file of the commit with its mode and content."""
    files = {}
    for line in filter(None, git("ls-tree", "-r", "-z", "--full-tree", "HEAD").split("\0")):
        details, path = line.split("\t", 1)
        mode, _, content = details.split(" ")
        files[path] = f"{mode} {content}"
    return files


def covers(entry, path):
    return path.startswith(entry) if entry.endswith("/") else path == entry


def listed(entries, files):
    return [path for path in files if any(covers(entry, path) for entry in entries)]


def unlisted(config, files):
    """Files that nobody thought about. Every check counts them."""
    known = set(config.unread)
    for check in config.checks.values():
        known.update(check.inputs, check.helpers)
    return sorted(set(files) - set(listed(known, files)))


def inputs(config, name, files):
    return sorted({*listed(config.checks[name].inputs, files), *unlisted(config, files)})


def helpers(config, name, files):
    return listed(config.checks[name].helpers, files)


def fingerprint(config, name, files):
    lines = [name, *(f"{files[path]}\t{path}" for path in inputs(config, name, files))]
    return hashlib.sha256("\0".join(lines).encode()).hexdigest()


def patterns(config, name, files):
    """The same files as a sparse checkout without cones."""
    check = config.checks[name]
    entries = sorted({*check.inputs, *check.helpers, *unlisted(config, files)})
    return "\n".join("/" + re.sub(r"([\\*?\[]| $)", r"\\\1", entry) for entry in entries)


def validate(config, files):
    """A list that names nothing has gone stale and could hide a renamed input."""
    for owner, entries in [("unread", config.unread), *(
            (name, (*check.inputs, *check.helpers)) for name, check in config.checks.items())]:
        for entry in entries:
            if not listed([entry], files):
                raise ValueError(f"{owner} lists {entry}, which matches no file")


def github(env):
    base = f"{env['GITHUB_API_URL']}/repos/{env['GITHUB_REPOSITORY']}/"

    def api(path, method="GET"):
        request = Request(base + path, method=method, headers={
            "Authorization": "Bearer " + env["GH_TOKEN"], "Accept": "application/vnd.github+json"})
        with urlopen(request, timeout=15) as response:
            body = response.read()
        return json.loads(body) if body else None

    return api


def results(api, name):
    """Unexpired results of this name from this repository's own branches, newest first."""
    found = [item for item in api(f"actions/artifacts?name={name}&per_page=100")["artifacts"]
             if not item["expired"]
             and item["workflow_run"]["head_repository_id"] == item["workflow_run"]["repository_id"]]
    return sorted(found, key=lambda item: item["created_at"], reverse=True)


def earlier(api, env, name):
    try:
        found = results(api, name)
        if found:
            return f"{env['GITHUB_SERVER_URL']}/{env['GITHUB_REPOSITORY']}/actions/runs/{int(found[0]['workflow_run']['id'])}"
    except (OSError, HTTPException, ValueError, KeyError, TypeError) as error:
        print(f"::warning::Looking up {name} failed ({type(error).__name__}), so it counts as not passed.")
    return None


def named_proofs(message):
    """The proofs that a commit asks for in a trailer such as `Proofs: caverns, logic`."""
    trailers = git("interpret-trailers", "--parse", input=message).splitlines()
    values = [line.partition(":")[2] for line in trailers if line.lower().startswith("proofs:")]
    names = [name.strip() for value in values for name in value.split(",")]
    for name in names:
        if not re.fullmatch(r"[A-Za-z][A-Za-z0-9_:]*", name):
            raise ValueError(f"Proofs: takes logic or parts of harness names, not {name!r}")
    return names


def proof_jobs(config, files, run, prints):
    jobs = []

    def add(name, parts, check, record=False):
        jobs.append({"name": name, "parts": parts, "files": patterns(config, check, files),
                     "record": f"passed-{check}-{prints[check]}" if record else ""})

    if "logic" in run:
        add("logic", "logic", "logic", record=True)
    if "kani-core" in run:
        # The closing job records this check after its audit of all these parts.
        for name, parts in CORE_JOBS.items():
            add(name, parts, "kani-core")
    if "kani-client" in run:
        add("client", "client", "kani-client", record=True)
    return jobs


def named_jobs(config, files, names):
    jobs = []
    if "logic" in names:
        jobs.append({"name": "logic", "parts": "logic", "files": patterns(config, "logic", files), "record": ""})
    harnesses = [name for name in names if name != "logic"]
    if harnesses:
        both = {line for name in ("kani-core", "kani-client") for line in patterns(config, name, files).split("\n")}
        jobs.append({"name": "named", "parts": " ".join(["named", *harnesses]),
                     "files": "\n".join(sorted(both)), "record": ""})
    return jobs


def plan(config, files, api, env, group=None, message=""):
    names = [name for name, check in config.checks.items() if group in (None, check.group)]
    prints = {name: fingerprint(config, name, files) for name in names}
    result = {
        "run": [], "passed": {}, "prints": prints, "jobs": [], "idle": False, "named": False,
        "files": {name: patterns(config, name, files) for name in names if config.checks[name].group == WINDOWS},
        "complete": env["GITHUB_EVENT_NAME"] in ("schedule", "workflow_dispatch"),
    }
    if env["GITHUB_EVENT_NAME"] == "schedule" and earlier(api, env, f"complete-{env['GITHUB_SHA']}"):
        return result | {"idle": True}
    wanted = named_proofs(message) if group == PROOFS else []
    if wanted:
        return result | {"named": True, "jobs": named_jobs(config, files, wanted)}
    for name in names:
        link = None if result["complete"] else earlier(api, env, f"passed-{name}-{prints[name]}")
        if link:
            result["passed"][name] = link
        else:
            result["run"].append(name)
    result["jobs"] = proof_jobs(config, files, result["run"], prints)
    return result


def close(config, group, needs, api, env):
    """Return the checks that passed here. Fail unless every other one passed earlier."""
    if needs["plan"]["result"] != "success":
        raise ValueError(f"The plan has no result ({needs['plan']['result']})")
    sha = env["GITHUB_SHA"]
    planned = {key: json.loads(value) for key, value in needs["plan"]["outputs"].items()
               if key in ("run", "passed", "named", "prints")}
    parts = needs.get("parts", {}).get("result")
    if planned["named"]:
        if parts != "success":
            raise ValueError(f"The named proofs did not pass ({parts})")
        return []
    here = []
    for name, check in config.checks.items():
        if check.group != group:
            continue
        if name in planned["run"]:
            job = needs.get("parts" if group == PROOFS else JOB[name], {})
            # A skipped step can leave a job green, so Windows jobs also name the commit.
            if job.get("result") != "success" or (group == WINDOWS and job["outputs"].get(name) != sha):
                raise ValueError(f"{name} did not pass for {sha} ({job.get('result')})")
            here.append(name)
        elif not planned["passed"].get(name):
            raise ValueError(f"{name} neither ran nor passed earlier")
        # A retry of single jobs keeps its old plan. A complete run may have withdrawn the pass since.
        elif env["GITHUB_RUN_ATTEMPT"] != "1" and not earlier(api, env, f"passed-{name}-{planned['prints'][name]}"):
            raise ValueError(f"The earlier pass of {name} is gone. Run all jobs again")
    return here


def check_package(outputs, api, env):
    # A retry can carry over the success of the package after its tested upload disappeared.
    id, digest = outputs.get("artifact_id", ""), outputs.get("digest", "")
    if not re.fullmatch(r"[1-9][0-9]*", id) or not re.fullmatch(r"sha256:[0-9a-f]{64}", digest):
        raise ValueError("The tested Windows package has no artifact ID or digest")
    found = api(f"actions/artifacts/{id}")
    if (found["id"] != int(id) or found["name"] != "wyram-windows" or found["expired"] is not False
            or found["digest"] != digest or found["workflow_run"]["id"] != int(env["GITHUB_RUN_ID"])):
        raise ValueError(f"The tested Windows package {id} is missing or was replaced")


def withdraw(api, prints, run_id):
    """Forget earlier passes of every check that this complete run could not repeat.

    A retry counts only its own passes, since a check that passed at first may have failed now.
    """
    started = api(f"actions/runs/{run_id}")["run_started_at"]
    withdrawn = []
    for name, value in prints.items():
        found = results(api, f"passed-{name}-{value}")
        if found and not any(str(item["workflow_run"]["id"]) == run_id and item["created_at"] >= started
                             for item in found):
            for item in found:
                api(f"actions/artifacts/{item['id']}", "DELETE")
            withdrawn.append(name)
    return withdrawn


def report(result):
    if result["idle"]:
        return "This commit already had a complete run.\n"
    if result["named"]:
        return "Only the named proofs run, and their result is not recorded. " + \
            ", ".join(f"`{job['parts']}`" for job in result["jobs"]) + "\n"
    lines = ["| Check | This run | Files |", "| --- | --- | --- |"]
    for name, value in result["prints"].items():
        link = result["passed"].get(name)
        lines.append(f"| {name} | {f'skipped, [passed earlier]({link})' if link else '**runs**'} | `{value[:12]}` |")
    return "\n".join(lines) + "\n"


def append(variable, text):
    with Path(os.environ[variable]).open("a", encoding="utf-8", newline="\n") as file:
        file.write(text)


def main(args):
    config, env = load(), os.environ
    if args in (["plan", "ci"], ["plan", "proofs"]):
        files = tree()
        validate(config, files)
        for path in unlisted(config, files):
            print(f"::warning::{path!r} is on no list in checks.toml, so every check counts it.")
        group = PROOFS if args[1] == "proofs" else None
        result = plan(config, files, github(env), env, group, git("log", "-1", "--format=%B", "HEAD"))
        summary = report(result)
        print(summary)
        append("GITHUB_STEP_SUMMARY", summary)
        append("GITHUB_OUTPUT", "".join(f"{key}={json.dumps(value)}\n" for key, value in result.items()))
    elif args in (["close", "windows"], ["close", "verification"]):
        needs = json.loads(env["NEEDS"])
        here = close(config, WINDOWS if args[1] == "windows" else PROOFS, needs, github(env), env)
        if "package" in here:
            check_package(needs["package"]["outputs"], github(env), env)
        print("Passed here: " + (", ".join(here) or "nothing had to run"))
        append("GITHUB_OUTPUT", f"checks={' '.join(here)}\n")
    elif args == ["withdraw"]:
        names = withdraw(github(env), json.loads(env["PRINTS"]), env["GITHUB_RUN_ID"])
        message = "Withdrew earlier passes of " + ", ".join(names) if names else "Every earlier pass still holds"
        print(message)
        append("GITHUB_STEP_SUMMARY", f"\n{message}.\n")
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except ValueError as error:
        sys.exit(f"::error::{error}")
