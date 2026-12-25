# Package Play Wyram

The [web workflow](../.github/workflows/web.yml) runs only on manual dispatch.
It checks the browser's sources, builds a candidate, runs desktop world checks
on the built engine, plays the extracted site in Chromium and uploads an
Actions artifact. It has read-only repository access, so it cannot publish a
release. Windows builds, tests and releases have no dependency on this job,
its checks or its tools.

GitHub offers manual dispatch only for a workflow file on the default
branch, so this one cannot run before it reaches `main`. A dispatch takes a
branch or a tag and builds the commit at its head. To build an earlier
commit, tag it first. The artifact name carries the full Git SHA that was
built. Compare it with the commit you mean to release.

## Build from a clean checkout

Use Ubuntu 24.04, Git, mise, rustup, Python 3.12 with venv, make and GCC
(`build-essential`). From the repository root, in a checkout you trust, run

```bash
export MISE_LOCKED=1
mise trust
mise install
mise exec -- mix local.hex --force
mise exec -- mix local.rebar --force
mise exec -- bash web/build.sh
```

The repository pins Rust 1.98.1, OTP 29.1.1 and Elixir 1.20.4. The build adds
`wasm32-unknown-unknown` and uses the `wasm-bindgen` CLI version from each
standalone crate's lockfile. Missing CLIs install under `web/.tools/`. The
engine uses its own locked Mix project with Popcorn 1.0.2. The first build
needs network access for the toolchain and dependencies.

Each build replaces `web/dist/` so deleted workers cannot survive an update.
For GitHub Pages the build drops Popcorn's optional `.br` and `.gz` copies
when the originals exist and the engine scripts and manifest use the original
URLs. The archive contains the contents of `web/dist/`, with `index.html` and
`REVISION` at the root. Keep the entire tree together, including client
snippets, Popcorn workers and OTP archives. Retain both output files.

- `web/release/wyram-web-<full Git SHA>.tar.gz`
- `web/release/wyram-web-<full Git SHA>.tar.gz.sha256`

The page's tests live beside it in `web/site/test/`.
[An export rule](site/.gitattributes) keeps them out of the release. List any
new test-only folder of the site there.

Rust records the path of each source file for its panic messages. In the two
Wasm modules the build names the builder's home folder `/builder`, the
checkout `/wyram` and Cargo's folder `/cargo`. Rust flags already set in the
environment, or for this target in Cargo's configuration, still apply.
Popcorn's prebuilt runtime and the compiled Elixir modules keep the paths
they were built with.

The build writes the checksum only after
[`check-archive.py`](check-archive.py) accepts the archive. It refuses test
files, links, names the blog would refuse, a wrong `REVISION` and a Rust
module that names a home folder or a source outside the neutral names. Run it
on any copy of an archive, such as a downloaded artifact.

```bash
python3 web/check-archive.py "wyram-web-$revision.tar.gz" "$revision"
```

## Check the sources

The workflow runs [`check.sh`](check.sh) before it builds. It needs no Wasm
build. Besides the tools above it uses Node.js 22.7 or later and Playwright
for Python with its Chromium. Create the environment once. `web/.tools/` is
ignored, so the checkout stays clean for the build.

```bash
python3 -m venv web/.tools/browser
source web/.tools/browser/bin/activate
python -m pip install playwright==1.63.0
python -m playwright install --with-deps --only-shell chromium
mise exec -- bash web/check.sh
```

It checks the format of the browser's Rust and Elixir files, which the
Windows check leaves alone. It runs the tests of the
[packet inbox](client/inbox/src/tests.rs), the [engine](engine/README.md) in
Elixir and JavaScript, and the archive check. Last, it drives
[the real page](site/test/play.py) with a scripted client and engine through
startup, failures, updates and leaving. That test also compares the drawn
Sixpeak icon with the palette and padding of the Windows build, pixel by
pixel. `mise run check`, `mise run test` and the CI workflow run none of
this.

## Check the candidate

With the same environment active, run the workflow's browser test from the
checkout that built the archive.

```bash
python web/test-release.py "$(git rev-parse HEAD)"
```

The test verifies the checksum and the archive's contents, extracts into an
empty directory and opens `/wyram/` on a local static server. It checks
isolation on first visit and reload, verifies the revision and assets, clicks
**Play Wyram** and waits for the game canvas to take focus. Then it leaves
that page and plays [one session](engine/test/session.mjs) through the
shipped engine worker alone: the official world arrives, a placed stone
comes back in a revised chunk and the player walks. Chromium uses SwiftShader
through Vulkan so the test can run without a physical GPU.

The workflow also runs three desktop world scripts on the built engine and
voxel module. See [the voxel operations](core/README.md) for the command.

Before promotion, run the [browser and packaged Windows acceptance checks](https://github.com/nahharris/wyram/issues/150)
at the same revision. The [acceptance harness](acceptance/README.md) holds
the long runs that need a physical GPU. Record the browser, GPU, startup and
travel measurements. Hold the web update if play, isolation or the desktop
comparison fails.

## Publish a build

The workflow stops at its artifact, which GitHub deletes after its retention
period. A maintainer publishes each approved build by hand as a public
prerelease of `nahharris/wyram` that holds nothing but the web build.

1. Download the `wyram-web-<full Git SHA>` artifact from the approved run
   and unzip it. It holds the tarball and its checksum.
2. Publish both files under the tag `web-<first 12 characters of the SHA>`,
   which must point at that commit. Keep the file names. The blog downloads
   `wyram-web-<full Git SHA>.tar.gz` from the release with that tag.

```bash
revision=$(tar -xzOf wyram-web-*.tar.gz ./REVISION)
sha256sum --check "wyram-web-$revision.tar.gz.sha256"
python3 web/check-archive.py "wyram-web-$revision.tar.gz" "$revision"
gh release create "web-${revision:0:12}" --repo nahharris/wyram \
  --target "$revision" --prerelease --title "Play Wyram ${revision:0:12}" \
  --notes "Browser build of $revision." \
  "wyram-web-$revision.tar.gz" "wyram-web-$revision.tar.gz.sha256"
```

Never replace the files of a published tag. A rebuild of the same source can
have different bytes, and the blog refuses an archive whose digest differs
from its pin. Publish a fix as a new commit under its own tag. Keep earlier
prereleases, since a rollback downloads them again.

## Pin a build on the blog

`nahharris/nahharris.github.io` reads its pin from `wyram.json`. With
`"release": null` it builds without the game and without the link on the home
page. To enable or update the game, set all three values from one published
prerelease.

```json
{
  "release": {
    "tag": "web-<first 12 characters of the SHA>",
    "revision": "<full 40-character Git SHA>",
    "sha256": "<64-character SHA-256 of the tarball>"
  }
}
```

`bun run build`, which the blog's Pages workflow runs, does the rest. It
downloads the tarball of that tag, verifies the digest before unpacking,
requires `index.html` and `REVISION` with the pinned revision at the root,
builds the blog and writes the game to `dist/wyram/`. Stage nothing by hand.
A failed download or check stops the build before Pages uploads anything, so
the deployed site stays as it was.

To rehearse without a download, install the blog's locked dependencies and
point `WYRAM_ARCHIVE` at a local copy of the pinned tarball outside the blog
checkout. The same pin and checks apply. From the blog root, run

```bash
WYRAM_ARCHIVE=/path/to/wyram-web-$revision.tar.gz bun run build
node --test tests/wyram.test.mjs
bun run preview --host 127.0.0.1 --port 4321
```

Commit only the pin for an update. The blog deploys when that commit reaches
its `main` branch or when its Pages workflow is dispatched by hand. Publishing
a prerelease alone changes nothing on the site.

The game is linked as `/wyram/` with the trailing slash. Pages serves it over
HTTPS with JavaScript MIME types for `.js` and `.mjs` and `application/wasm`
for `.wasm`. The isolation worker stays scoped to `/wyram/`. After
deployment, check the revision, first visit, reload and update in a real
browser. Confirm that ordinary blog pages load no game files and remain
outside the worker's scope.

To roll back, restore the previous `wyram.json` with its three values
together and deploy. To remove the game and its link, set `release` back to
`null`. After either, verify `/wyram/REVISION` and start a new session in
both a returning and a fresh browser profile.
