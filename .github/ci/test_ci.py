"""Tests for the rule that CI skips a check only after the same files passed it."""

import contextlib
import io
import json
from pathlib import Path
import subprocess
import tempfile
import unittest

import ci

SHA = "a" * 40
CONFIG = ci.parse("""
unread = ["docs/", "README.md"]
[shared]
every = [".gitattributes"]
[checks.logic]
group = "proofs"
inputs = ["@every", "lean/", "docs/guide.md"]
helpers = ["times.tsv"]
[checks.kani-core]
group = "proofs"
inputs = ["@every", "core/"]
[checks.kani-client]
group = "proofs"
inputs = ["@every", "core/", "client/"]
[checks.engine]
group = "windows"
inputs = ["@every", "apps/"]
[checks.rust]
group = "windows"
inputs = ["@every", "core/", "client/"]
[checks.game]
group = "windows"
inputs = ["@every", "core/", "client/", "apps/"]
[checks.package]
group = "windows"
inputs = ["@every", "core/", "client/", "apps/"]
""")
TREE = {
    ".gitattributes": "100644 1", "README.md": "100644 2", "docs/a.md": "100644 3",
    "docs/guide.md": "100644 4", "lean/A.lean": "100644 5", "core/lib.rs": "100644 6",
    "client/main.rs": "100644 7", "apps/a.ex": "100644 8", "times.tsv": "100644 9",
}


def prints(tree):
    return {name: ci.fingerprint(CONFIG, name, tree) for name in CONFIG.checks}


def changed(tree):
    before, after = prints(TREE), prints(tree)
    return {name for name in before if before[name] != after[name]}


def artifact(run=7, *, expired=False, fork=False, created="2026-12-29T00:00:00Z", id=1):
    return {"id": id, "expired": expired, "created_at": created,
            "workflow_run": {"id": run, "repository_id": 5, "head_repository_id": 6 if fork else 5}}


class Api:
    """Answers artifact searches from a dictionary of names."""

    def __init__(self, found=None, error=None):
        self.found, self.error, self.deleted = found or {}, error, []

    def __call__(self, path, method="GET"):
        if self.error:
            raise self.error
        if method == "DELETE":
            self.deleted.append(int(path.rpartition("/")[2]))
            return None
        if path.startswith("actions/runs/"):
            return {"run_started_at": "2026-12-29T00:00:00Z"}
        name = path.partition("name=")[2].partition("&")[0]
        items = self.found.get(name, [])
        return {"total_count": len(items), "artifacts": items}


def passes(*names, **options):
    now = prints(TREE)
    return {f"passed-{name}-{now[name]}": [artifact(**options)] for name in names}


def plan(event="pull_request", found=None, tree=TREE, group=None, message="", error=None):
    env = {"GITHUB_EVENT_NAME": event, "GITHUB_SHA": SHA, "GITHUB_REPOSITORY": "o/r",
           "GITHUB_SERVER_URL": "https://github.com"}
    return ci.plan(CONFIG, tree, Api(found, error), env, group, message)


class Fingerprints(unittest.TestCase):
    def test_a_change_reaches_exactly_the_checks_that_read_it(self):
        self.assertEqual(changed(TREE | {"lean/A.lean": "100644 x"}), {"logic"})
        self.assertEqual(changed(TREE | {"apps/a.ex": "100644 x"}), {"engine", "game", "package"})
        self.assertEqual(changed(TREE | {".gitattributes": "100644 x"}), set(CONFIG.checks))

    def test_mode_name_addition_and_removal_count(self):
        self.assertEqual(changed(TREE | {"lean/A.lean": "100755 5"}), {"logic"})
        self.assertEqual(changed(TREE | {"lean/B.lean": "100644 5"}), {"logic"})
        renamed = {("lean/B.lean" if p == "lean/A.lean" else p): v for p, v in TREE.items()}
        self.assertEqual(changed(renamed), {"logic"})
        self.assertEqual(changed({p: v for p, v in TREE.items() if p != "lean/A.lean"}), {"logic"})

    def test_prose_and_helpers_do_not_count(self):
        self.assertEqual(changed(TREE | {"docs/a.md": "100644 x", "docs/new.md": "100644 y"}), set())
        self.assertEqual(changed(TREE | {"times.tsv": "100644 x"}), set())

    def test_a_listed_document_counts(self):
        self.assertEqual(changed(TREE | {"docs/guide.md": "100644 x"}), {"logic"})

    def test_an_unlisted_file_reaches_every_check_and_every_checkout(self):
        tree = TREE | {"new [1].txt": "100644 x"}
        self.assertEqual(ci.unlisted(CONFIG, tree), ["new [1].txt"])
        self.assertEqual(changed(tree), set(CONFIG.checks))
        for name in CONFIG.checks:
            self.assertIn("/new \\[1].txt", ci.patterns(CONFIG, name, tree))

    def test_two_checks_never_share_a_fingerprint(self):
        now = prints(TREE)
        self.assertEqual(len(set(now.values())), len(now))
        self.assertRegex(now["logic"], r"\A[0-9a-f]{64}\Z")

    def test_a_checkout_holds_inputs_and_helpers_only(self):
        self.assertEqual(ci.patterns(CONFIG, "logic", TREE).split("\n"),
                         ["/.gitattributes", "/docs/guide.md", "/lean/", "/times.tsv"])

    def test_a_stale_entry_is_named(self):
        with self.assertRaisesRegex(ValueError, "logic lists lean/"):
            ci.validate(CONFIG, {p: v for p, v in TREE.items() if p != "lean/A.lean"})
        ci.validate(CONFIG, TREE)

    def test_a_folder_needs_its_slash(self):
        with self.assertRaisesRegex(ValueError, "logic lists lean"):
            ci.validate(ci.parse('[checks.logic]\ngroup = "proofs"\ninputs = ["lean"]'), TREE)


class Passes(unittest.TestCase):
    def test_a_pass_of_the_same_files_is_reused_and_linked(self):
        result = plan(found=passes("logic", "engine"))
        self.assertEqual(result["passed"], {"logic": "https://github.com/o/r/actions/runs/7",
                                            "engine": "https://github.com/o/r/actions/runs/7"})
        self.assertEqual(result["run"], ["kani-core", "kani-client", "rust", "game", "package"])

    def test_a_pass_of_other_files_is_not(self):
        result = plan(found=passes("logic"), tree=TREE | {"lean/A.lean": "100644 x"})
        self.assertIn("logic", result["run"])

    def test_expired_and_foreign_results_do_not_count(self):
        self.assertIn("logic", plan(found=passes("logic", expired=True))["run"])
        self.assertIn("logic", plan(found=passes("logic", fork=True))["run"])

    def test_the_newest_valid_pass_is_linked(self):
        name = next(iter(passes("logic")))
        found = {name: [artifact(3, created="2026-12-01T00:00:00Z"), artifact(9, fork=True, created="2026-12-30T00:00:00Z"),
                        artifact(4, created="2026-12-02T00:00:00Z")]}
        self.assertTrue(plan(found=found)["passed"]["logic"].endswith("/4"))

    def test_a_failed_lookup_runs_everything(self):
        for error in (OSError("down"), ValueError("no JSON"), KeyError("artifacts"), TypeError()):
            with self.subTest(error=error):
                with contextlib.redirect_stdout(io.StringIO()):
                    result = plan(error=error)
                self.assertEqual(result["run"], list(CONFIG.checks))
                self.assertEqual(result["passed"], {})

    def test_nothing_left_starts_no_job(self):
        result = plan(found=passes(*CONFIG.checks))
        self.assertEqual((result["run"], result["jobs"]), ([], []))


class CompleteRuns(unittest.TestCase):
    def test_they_ignore_earlier_passes(self):
        for event in ("schedule", "workflow_dispatch"):
            result = plan(event, passes(*CONFIG.checks))
            self.assertEqual(result["run"], list(CONFIG.checks))
            self.assertTrue(result["complete"])
        self.assertFalse(plan()["complete"])

    def test_the_nightly_run_rests_on_a_commit_that_had_one(self):
        done = {f"complete-{SHA}": [artifact()]}
        result = plan("schedule", done)
        self.assertTrue(result["idle"])
        self.assertEqual((result["run"], result["jobs"]), ([], []))
        self.assertFalse(plan("workflow_dispatch", done)["idle"])
        self.assertFalse(plan("schedule", {f"complete-{'b' * 40}": [artifact()]})["idle"])


class ProofJobs(unittest.TestCase):
    def names(self, *run):
        return [job["name"] for job in ci.proof_jobs(CONFIG, TREE, run, prints(TREE))]

    def test_each_check_brings_its_own_jobs(self):
        self.assertEqual(self.names("logic"), ["logic"])
        self.assertEqual(self.names("kani-client"), ["client"])
        self.assertEqual(self.names("kani-core"), ["large-1", "large-2", "kani-1", "kani-2", "kani-3"])
        self.assertEqual(self.names("engine", "package"), [])

    def test_a_complete_run_stays_within_ten_working_jobs(self):
        windows = 3  # The engine, the client with the game, and the package.
        self.assertEqual(len(self.names(*CONFIG.checks)) + windows, 10)

    def test_single_jobs_record_their_check_and_shards_leave_it_to_the_audit(self):
        jobs = ci.proof_jobs(CONFIG, TREE, list(CONFIG.checks), prints(TREE))
        self.assertEqual({job["name"]: job["record"] for job in jobs if job["record"]}, {
            "logic": "passed-logic-" + prints(TREE)["logic"],
            "client": "passed-kani-client-" + prints(TREE)["kani-client"]})

    def test_a_proof_branch_runs_proofs_only(self):
        self.assertEqual(plan("push", group="proofs")["run"], ["logic", "kani-core", "kani-client"])


class NamedProofs(unittest.TestCase):
    def test_a_name_runs_alone_and_records_nothing(self):
        result = plan("push", group="proofs", message="Try it\n\nProofs: caverns, realms::every_realm\nCo-Authored-By: A <a@b.c>\n")
        self.assertEqual([(j["name"], j["parts"], j["record"]) for j in result["jobs"]],
                         [("named", "named caverns realms::every_realm", "")])
        self.assertEqual((result["run"], result["named"]), ([], True))

    def test_named_logic_runs_beside_named_harnesses(self):
        result = plan("push", group="proofs", message="Try\n\nProofs: logic, caverns")
        self.assertEqual([(j["name"], j["parts"], j["record"]) for j in result["jobs"]],
                         [("logic", "logic", ""), ("named", "named caverns", "")])

    def test_strange_names_fail(self):
        for value in ("", "caverns; rm -rf /", "$(id)", "-x", "a,,b", "../x"):
            with self.subTest(value=value), self.assertRaisesRegex(ValueError, "Proofs:"):
                plan("push", group="proofs", message=f"Try\n\nProofs: {value}")

    def test_only_a_proof_branch_can_name_proofs(self):
        result = plan("push", message="Try\n\nProofs: caverns")
        self.assertFalse(result["named"])
        self.assertEqual(result["run"], list(CONFIG.checks))

    def test_the_word_in_running_text_is_not_a_name(self):
        result = plan("push", group="proofs", message="Try\n\nThe line\nProofs: caverns\nis explained here.\n\nMore.")
        self.assertFalse(result["named"])


class Closing(unittest.TestCase):
    def close(self, group="windows", run=(), passed=(), named=False, attempt="1", found=None, **jobs):
        needs = {"plan": {"result": "success", "outputs": {
            "run": json.dumps(list(run)), "passed": json.dumps({n: "https://x" for n in passed}),
            "named": json.dumps(named), "prints": json.dumps(prints(TREE))}}}
        for name, job in jobs.items():
            needs[name] = {"result": job[0], "outputs": job[1]}
        env = {"GITHUB_SHA": SHA, "GITHUB_RUN_ATTEMPT": attempt, "GITHUB_REPOSITORY": "o/r",
               "GITHUB_SERVER_URL": "https://github.com"}
        return ci.close(CONFIG, group, needs, Api(found), env)

    WINDOWS = ("engine", "rust", "game", "package")

    def test_everything_passed_earlier(self):
        skipped = ("skipped", {})
        self.assertEqual(self.close(passed=self.WINDOWS, engine=skipped, client=skipped, package=skipped), [])

    def test_everything_passed_here(self):
        self.assertEqual(self.close(run=self.WINDOWS, engine=("success", {"engine": SHA}),
                                    client=("success", {"rust": SHA, "game": SHA}),
                                    package=("success", {"package": SHA})), list(self.WINDOWS))

    def test_a_check_without_a_result_is_rejected(self):
        rest = ("rust", "game", "package")
        for job in (("failure", {"engine": SHA}), ("success", {}), ("success", {"engine": "b" * 40}),
                    ("cancelled", {}), ("skipped", {"engine": ""})):
            with self.subTest(job=job), self.assertRaisesRegex(ValueError, "engine"):
                self.close(run=["engine"], passed=rest, engine=job)
        with self.assertRaisesRegex(ValueError, "engine"):
            self.close(passed=rest)

    def test_a_failed_plan_is_rejected(self):
        needs = {"plan": {"result": "failure", "outputs": {}}}
        with self.assertRaisesRegex(ValueError, "plan"):
            ci.close(CONFIG, "windows", needs, Api(), {"GITHUB_SHA": SHA})

    def test_a_retry_looks_again_because_a_complete_run_may_have_withdrawn_a_pass(self):
        here = {"run": ["rust", "game"], "client": ("success", {"rust": SHA, "game": SHA})}
        both = ("engine", "package")
        self.assertEqual(self.close(passed=both, attempt="2", found=passes(*both), **here), ["rust", "game"])
        with self.assertRaisesRegex(ValueError, "engine.*all jobs"):
            self.close(passed=both, attempt="2", found=passes("package"), **here)

    def test_proofs_need_every_part(self):
        self.assertEqual(self.close("proofs", ["logic"], ["kani-core", "kani-client"], parts=("success", {})), ["logic"])
        self.assertEqual(self.close("proofs", [], ["logic", "kani-core", "kani-client"], parts=("skipped", {})), [])
        for result in ("failure", "cancelled", "skipped"):
            with self.subTest(result=result), self.assertRaisesRegex(ValueError, "logic"):
                self.close("proofs", ["logic"], ["kani-core", "kani-client"], parts=(result, {}))

    def test_a_named_run_needs_its_job(self):
        self.assertEqual(self.close("proofs", named=True, parts=("success", {})), [])
        with self.assertRaisesRegex(ValueError, "named"):
            self.close("proofs", named=True, parts=("failure", {}))

    def test_a_run_never_closes_the_other_group(self):
        self.assertEqual(self.close("windows", ["logic"], self.WINDOWS), [])


class Packages(unittest.TestCase):
    ENV = {"GITHUB_RUN_ID": "7", "GITHUB_REPOSITORY": "o/r"}
    GOOD = {"id": 3, "name": "wyram-windows", "expired": False, "digest": "sha256:" + "c" * 64, "workflow_run": {"id": 7}}

    def check(self, found, id="3", digest="sha256:" + "c" * 64):
        ci.check_package({"artifact_id": id, "digest": digest}, lambda path: found, self.ENV)

    def test_the_tested_package_still_exists(self):
        self.check(self.GOOD)

    def test_another_or_missing_package_is_rejected(self):
        for change in ({"id": 4}, {"name": "x"}, {"expired": True}, {"digest": "sha256:" + "d" * 64}, {"workflow_run": {"id": 8}}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                self.check(self.GOOD | change)
        for id, digest in (("", self.GOOD["digest"]), ("3", ""), ("0", self.GOOD["digest"])):
            with self.subTest(id=id, digest=digest), self.assertRaises(ValueError):
                self.check(self.GOOD, id, digest)


class Withdrawing(unittest.TestCase):
    def test_a_pass_from_before_a_retry_of_everything_goes_too(self):
        now, before = prints(TREE), "2026-12-28T23:00:00Z"
        api = Api({f"passed-engine-{now['engine']}": [artifact(8, id=1, created=before)]})
        self.assertEqual(ci.withdraw(api, now, "8"), ["engine"])
        self.assertEqual(api.deleted, [1])

    def test_only_checks_without_a_pass_in_this_run_lose_their_results(self):
        now = prints(TREE)
        api = Api({f"passed-logic-{now['logic']}": [artifact(7, id=1), artifact(8, id=2)],
                   f"passed-engine-{now['engine']}": [artifact(7, id=3), artifact(6, id=4), artifact(5, id=5, expired=True)]})
        self.assertEqual(ci.withdraw(api, now, "8"), ["engine"])
        self.assertEqual(api.deleted, [3, 4])


class Repository(unittest.TestCase):
    """The committed lists against the files of this commit."""

    def test_the_lists_match_the_repository(self):
        config, tree = ci.load(), ci.tree()
        ci.validate(config, tree)

    def test_git_checks_out_exactly_the_listed_files(self):
        config, tree = ci.load(), ci.tree()
        for name in config.checks:
            with self.subTest(check=name), tempfile.TemporaryDirectory() as folder:
                def git(*args, text=""):
                    return subprocess.run(["git", "-C", folder, *args], check=True, stdout=subprocess.PIPE,
                                          input=text.encode()).stdout.decode()

                git("init", "-q")
                git("update-index", "--index-info",
                    text="".join(f"100644 {'1' * 40}\t{path}\n" for path in tree))
                Path(folder, "patterns").write_bytes(ci.patterns(config, name, tree).encode() + b"\n")
                # Sparse checkouts without cones read their patterns as ignore files do.
                shown = git("ls-files", "-z", "--cached", "--ignored", "--exclude-from=patterns")
                self.assertEqual(set(filter(None, shown.split("\0"))),
                                 set(ci.inputs(config, name, tree)) | set(ci.helpers(config, name, tree)))


if __name__ == "__main__":
    unittest.main()
