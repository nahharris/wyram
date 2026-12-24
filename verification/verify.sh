#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ $(uname -sm) != 'Linux x86_64' ]]; then
  echo 'Use x86-64 Linux or WSL with Java 21, curl, zstd and rustup.' >&2
  exit 1
fi
for tool in java curl zstd rustup cargo; do
  command -v "$tool" >/dev/null || { echo "Missing prerequisite: $tool" >&2; exit 1; }
done

scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
cache="${XDG_CACHE_HOME:-$HOME/.cache}/wyram/verify"
mkdir -p "$cache"

fetch() {
  local url=$1 file=$2 sha=$3
  if [[ ! -f "$cache/$file" ]]; then
    curl --fail --location --retry 3 --silent --show-error "$url" -o "$scratch/$file"
    echo "$sha  $scratch/$file" | sha256sum -c -
    mv "$scratch/$file" "$cache/$file"
  else
    echo "$sha  $cache/$file" | sha256sum -c -
  fi
}

lean=lean-4.34.1-linux
if [[ ! -x "$cache/$lean/bin/lean" ]]; then
  fetch "https://github.com/leanprover/lean4/releases/download/v4.34.1/$lean.tar.zst" \
    "$lean.tar.zst" 47bf4bbd78f70c2e9670598ab7124d92b6efb7330ff33e5fbb4030f6fd72e4e4
  tar --zstd -xf "$cache/$lean.tar.zst" -C "$cache"
fi
(
  cd lean
  export LEAN_PATH="$scratch"
  "$cache/$lean/bin/lean" -DwarningAsError=true -o "$scratch/Packed.olean" Packed.lean
  "$cache/$lean/bin/lean" -DwarningAsError=true Audit.lean | tee "$scratch/lean.log"
  grep -q 'checked with axioms' "$scratch/lean.log" ||
    { echo 'No Lean theorems audited' >&2; exit 1; }
)

jar=tla2tools-1.8.0.jar
fetch https://github.com/tlaplus/tlaplus/releases/download/v1.8.0/tla2tools.jar \
  "$jar" 146093074e502bcb04763af8c32bb70d29f7ce7bc1a0f1107b139725385dcf89
cp tla/*.tla tla/*.cfg "$scratch/"
(
  cd "$scratch"
  for config in *.cfg; do
    grep -Eq '^[[:space:]]*INVARIANTS?[[:space:]]+[^[:space:]]' "$config" ||
      { echo "Missing invariant in $config" >&2; exit 1; }
    java -XX:+UseParallelGC -cp "$cache/$jar" tlc2.TLC -workers 1 -config "$config" "${config%.cfg}"
  done
)

export PATH="$cache/kani-0.69.0/bin:$PATH"
if [[ ! -x "$cache/kani-0.69.0/bin/cargo-kani" ]]; then
  cargo install --locked --root "$cache/kani-0.69.0" kani-verifier --version '=0.69.0'
fi
cd kani
cargo metadata --locked --format-version 1 >/dev/null
cargo kani --output-format terse | tee "$scratch/kani.log"
grep -Eq 'Complete - [1-9][0-9]* successfully verified harnesses, 0 failures' "$scratch/kani.log" ||
  { echo 'Missing successful Kani harnesses' >&2; exit 1; }
