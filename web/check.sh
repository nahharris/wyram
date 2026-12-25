#!/usr/bin/env bash
# Check the browser's sources without building the game. Only the web
# workflow runs this. web/README.md lists what it needs.
set -euo pipefail
cd "$(dirname "$0")/.."

export RUSTUP_TOOLCHAIN=1.98.1
rustup component add --toolchain "$RUSTUP_TOOLCHAIN" rustfmt

# The Windows format check skips these two modules and the one below them.
rustfmt --edition 2024 --check web/client/browser.rs web/client/tiles.rs
cargo fmt --check --manifest-path web/client/inbox/Cargo.toml
cargo fmt --check --manifest-path web/core/Cargo.toml
WYRAM_WINDOW=$(node --input-type=module -e \
  'import { PACKETS, BYTES } from "./web/engine/window.js"; console.log(PACKETS, BYTES)')
export WYRAM_WINDOW
cargo test --locked --manifest-path web/client/inbox/Cargo.toml

(
  cd web/engine
  mix format --check-formatted "*.exs" "{config,lib,test}/**/*.{ex,exs}" \
    "../session/lib/**/*.ex" "../core/tests/*.exs"
  elixir test/lifetime_test.exs
  elixir test/specs_test.exs
  elixir test/sky_samples_test.exs
  elixir test/client_port_test.exs
  elixir test/world_test.exs
)
node --test "web/engine/test/*.test.mjs" "web/client/test/*.test.mjs"

python3 web/check-archive.test.py
python3 web/site/test/play.py
