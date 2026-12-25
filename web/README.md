# Package Play Wyram

The [web workflow](../.github/workflows/web.yml) runs only on manual dispatch.
It builds a candidate for the selected commit, checks the extracted site in
Chromium and uploads an Actions artifact. It has read-only repository access.
Windows builds, tests and releases have no dependency on this job or its tools.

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

## Check the candidate

Run the workflow's browser smoke test locally from the same checkout.

```bash
python3 -m venv web/.tools/browser
source web/.tools/browser/bin/activate
python -m pip install playwright==1.63.0
python -m playwright install --with-deps --only-shell chromium
python web/test-release.py "$(git rev-parse HEAD)"
```

The test verifies the checksum, extracts into an empty directory and opens
`/wyram/` on a local static server. It checks isolation on first visit and
reload, verifies the revision and assets, clicks **Play Wyram** and waits
for the game canvas to take focus. Chromium uses SwiftShader through Vulkan
so the smoke test can run without a physical GPU.

Before promotion, run the [browser and packaged Windows acceptance checks](https://github.com/nahharris/wyram/issues/150)
at the same revision. Record the browser, GPU, startup and travel measurements.
Hold the web update if play, isolation or the desktop comparison fails.

## Pin a build on the blog

1. Download the `wyram-web-<full Git SHA>` Actions artifact from the approved
   run and unzip it. Retain the original tarball and checksum together in
   durable release storage before the Actions artifact expires. The workflow
   stops at upload. A maintainer handles promotion separately.
2. In `nahharris/nahharris.github.io`, pin the full revision, the exact archive
   URL and the SHA-256 of the **tarball** from the approved run. Keep the last
   good pin and its files for rollback. A rebuild of the same source can have
   different bytes, so check the recorded digest on every deployment.
3. After Astro builds into a fresh `dist/`, stage the verified bundle as
   `dist/wyram/`. For example, with the three pinned values in the environment,
   run this from the blog root before uploading the Pages output.

```bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
curl --fail --location "$WYRAM_URL" -o "$tmp/site.tar.gz"
printf '%s  %s\n' "$WYRAM_SHA256" "$tmp/site.tar.gz" | sha256sum --check
mkdir "$tmp/wyram"
tar -xzf "$tmp/site.tar.gz" -C "$tmp/wyram"
test "$(cat "$tmp/wyram/REVISION")" = "$WYRAM_REVISION"
test -s "$tmp/wyram/index.html"
test ! -e dist/wyram
mv "$tmp/wyram" dist/wyram
```

Link to `/wyram/` with the trailing slash. Serve over HTTPS with JavaScript
MIME types for `.js` and `.mjs` and `application/wasm` for `.wasm`. Keep the
isolation worker scoped to `/wyram/`. After deployment, check the revision,
first visit, reload and update in a real browser. Confirm that ordinary blog
pages load no game files and remain outside the worker's scope.

To roll back, restore the previous URL, revision and digest together. Rebuild
the blog from clean output, repeat the same checks and deploy the complete
site. Verify `/wyram/REVISION` and start a new session in both a returning
and a fresh browser profile.
