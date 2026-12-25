"""What the release check lets through, on small archives made here.

Run from the repository root:

    python3 web/check-archive.test.py
"""

import io
import subprocess
import sys
import tarfile
import tempfile
import unittest
from pathlib import Path

CHECK = Path(__file__).with_name("check-archive.py")
REVISION = "a" * 40
REGISTRY = b"registry/src/index.crates.io-1949cf8c6b5b557f/egui-0.38.0/src/lib.rs"
# Rust packs its strings without separators, so a path can follow any text.
CLIENT = b"\0asm" + b"/cargo/" + REGISTRY + b"../../native/crates/wyram_client/src/main.rs"
CORE = b"\0asm" + b"lib.rs/wyram/native/crates/wyram_core/src/lib.rs/rustc/48a229c/library/core/src/str/mod.rs"
GAME = {
    "index.html": b"<!doctype html>",
    "REVISION": REVISION.encode() + b"\n",
    "play.js": b"",
    "client/client_bg.wasm": CLIENT,
    "client/snippets/client-cda1b8d006d10648/jobs.js": b"",
    "core/core_bg.wasm": CORE,
    # Popcorn's own runtime keeps the paths of the machine that built it.
    "engine/beam.wasm": b"/home/runner/work/popcorn/popcorn",
}


def refusal(files, links=()):
    """Why the check refuses these files, or nothing when it accepts them."""
    with tempfile.TemporaryDirectory() as root:
        archive = Path(root) / "site.tar.gz"
        with tarfile.open(archive, "w:gz") as bundle:
            for name, body in files.items():
                member = tarfile.TarInfo("./" + name)
                member.size = len(body)
                bundle.addfile(member, io.BytesIO(body))
            for name, target in links:
                member = tarfile.TarInfo("./" + name)
                member.type = tarfile.SYMTYPE
                member.linkname = target
                bundle.addfile(member)
        done = subprocess.run([sys.executable, CHECK, archive, REVISION], capture_output=True, text=True)
    if done.returncode == 0:
        return None
    assert done.returncode == 1, done.stderr
    return done.stderr


class ReleaseArchive(unittest.TestCase):
    def refused(self, files, reason, **more):
        self.assertIn(reason, refusal(files, **more) or "accepted")

    def test_a_game_built_with_neutral_paths_passes(self):
        self.assertIsNone(refusal(GAME))

    def test_files_that_only_serve_tests_stay_out(self):
        for name in ["test/stubs/client.js", "test/play.py", "engine/tests/outbox.test.mjs", ".gitattributes"]:
            with self.subTest(name):
                self.refused(GAME | {name: b""}, "not part of the game: " + name)

    def test_the_folders_of_the_builder_stay_out_of_both_rust_modules(self):
        home = b"/home/someone/.cargo/" + REGISTRY
        cases = {
            "client/client_bg.wasm": [home, b"/Users/someone/.cargo/" + REGISTRY, b"/opt/rust/" + REGISTRY],
            "core/core_bg.wasm": [home, b"/tmp/build/src/native/crates/wyram_core/src/lib.rs", b"/root/wyram/web/core/src/lib.rs"],
        }
        for name, paths in cases.items():
            for path in paths:
                with self.subTest(name=name, path=path):
                    self.refused(GAME | {name: GAME[name] + path}, name + " names a folder of the builder")

    def test_the_revision_is_the_pinned_one_and_ends_its_line(self):
        for body in [b"b" * 40 + b"\n", REVISION.encode(), REVISION.encode() + b"\r\n"]:
            with self.subTest(body):
                self.refused(GAME | {"REVISION": body}, "REVISION")
        self.refused({name: body for name, body in GAME.items() if name != "REVISION"}, "REVISION")

    def test_the_page_is_at_the_root(self):
        self.refused(GAME | {"index.html": b""}, "index.html")

    def test_only_files_with_names_the_blog_accepts_are_packed(self):
        self.refused(GAME, "not a regular file: valley.svg", links=[("valley.svg", "/etc/passwd")])
        for name in ["a\\b.js", "c:d.js", "engine//x.js"]:
            with self.subTest(name):
                self.refused(GAME | {name: b""}, "name")


if __name__ == "__main__":
    unittest.main()
