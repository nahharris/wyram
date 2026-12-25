#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export MIX_ENV=prod
export MIX_BUILD_PATH="$PWD/_build/prod"

test -d ../session/lib || { echo "Missing web/session/lib" >&2; exit 1; }
mix deps.get --check-locked
elixir prepare.exs
mix compile --warnings-as-errors

# Use the same module ownership and hash checks as the desktop packager.
stage="$PWD/_build/plugin"
mkdir -p "$stage/ebin"
(
  cd ../../plugins/wyram
  mix run --no-start --no-compile ../../scripts/generate-plugin-manifest.exs \
    "$stage/manifest.json" "$stage/ebin"
)
mix run --no-start --no-compile catalog.exs
mix popcorn.cook --out-dir ../dist/engine
cp engine.js outbox.js window.js worker.js ../dist/engine/
