#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export MIX_ENV=prod
export MIX_BUILD_PATH="$PWD/_build/prod"
stage="$PWD/_build/plugin"

# Popcorn reads the compiled apps directly. Start both those apps and the
# manifest stage clean so a previous profile cannot contribute files.
rm -rf -- "$MIX_BUILD_PATH" "$stage" ../dist/engine

test -d ../session/lib || { echo "Missing web/session/lib" >&2; exit 1; }
mix deps.get --check-locked
elixir prepare.exs
mix compile --warnings-as-errors

# Use the same module ownership and hash checks as the desktop packager.
mkdir -p "$stage/ebin"
(
  cd ../../plugins/wyram
  mix run --no-start --no-compile ../../scripts/generate-plugin-manifest.exs \
    "$stage/manifest.json" "$stage/ebin" prod
)
mix run --no-start --no-compile catalog.exs
mix popcorn.cook --out-dir ../dist/engine
elixir test/production.exs
cp engine.js outbox.js window.js worker.js ../dist/engine/
