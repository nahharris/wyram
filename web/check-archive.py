"""Refuse a release archive that carries more than the game.

    python3 web/check-archive.py web/release/wyram-web-<revision>.tar.gz <revision>

The build runs this before it writes the checksum, and the browser test runs
it on the archive it opens. It needs only Python.
"""

import sys
import tarfile

TEST_ONLY = {"test", "tests", "stubs"}
# web/build.sh gives the folders of the builder these names in the two modules
# that Rust compiles. Popcorn's prebuilt runtime is not ours to rename.
RUST = ["client/client_bg.wasm", "core/core_bg.wasm"]
NEUTRAL = {
    b"registry/src/": [b"/cargo/"],
    # The client names its shared sources from its own folder.
    b"native/crates/": [b"/wyram/", b"../../"],
}
HOMES = [b"/home/", b"/root/", b"/Users/", b"\\Users\\"]


def builder_folder(code):
    """A path in a Rust module that still tells where it was built."""
    for home in HOMES:
        if home in code:
            return home
    for source, names in NEUTRAL.items():
        at = code.find(source)
        while at >= 0:
            if not any(code.endswith(name, 0, at) for name in names):
                return code[max(0, at - 40) : at + len(source)]
            at = code.find(source, at + 1)
    return None


def problems(archive, revision):
    found = {}
    with tarfile.open(archive) as bundle:
        for member in bundle:
            name = member.name.removeprefix("./")
            if name in ("", "."):
                continue
            parts = name.split("/")
            if name in found or "\\" in name or ":" in name or any(part in ("", ".", "..") for part in parts):
                yield "a name the blog refuses: " + member.name
            elif not (member.isfile() or member.isdir()):
                yield "not a regular file: " + name
            elif TEST_ONLY.intersection(parts) or any(part.startswith(".") for part in parts):
                yield "not part of the game: " + name
            found[name] = bundle.extractfile(member).read() if member.isfile() else None

    if found.get("REVISION") != revision.encode() + b"\n":
        yield "REVISION is not the line " + revision
    if not found.get("index.html"):
        yield "index.html is missing from the root"
    for name in RUST:
        path = builder_folder(found.get(name) or b"")
        if path:
            yield "%s names a folder of the builder: %s" % (name, path.decode(errors="replace"))


if __name__ == "__main__":
    failed = list(problems(*sys.argv[1:]))
    for problem in failed:
        print("Release archive:", problem, file=sys.stderr)
    sys.exit(1 if failed else 0)
