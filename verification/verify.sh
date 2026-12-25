#!/usr/bin/env bash
set -euo pipefail
if [[ ${GITHUB_ACTIONS:-} != true || ${RUNNER_ENVIRONMENT:-} != github-hosted ]]; then
  echo 'Proofs require a GitHub-hosted runner. Open a PR or push a branch under proofs/.' >&2
  exit 1
fi

cd "$(dirname "$0")"
if [[ $(uname -sm) != 'Linux x86_64' ]]; then
  echo 'Use a GitHub-hosted x86-64 Linux runner.' >&2
  exit 1
fi
for tool in java curl zstd rustup cargo unzip flock make; do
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

(
  # Reuse the tool build. Each proof gets fresh BEAM and Lean files.
  flock 9
  lean=lean-4.36.0-linux
  otp=OTP-29.1.1
  elixir=v1.20.4-otp-29
  if [[ ! -x "$cache/$lean/bin/lean" ]]; then
    fetch "https://github.com/leanprover/lean4/releases/download/v4.36.0/$lean.tar.zst" \
      "$lean.tar.zst" 2b7ab1ed8b92d2e6abfaf41344823b510064dbc9c0260cac73eb496ab2dea6eb
    tar --zstd -xf "$cache/$lean.tar.zst" -C "$cache"
  fi
  if [[ ! -x "$cache/$otp/bin/erl" ]]; then
    fetch "https://builds.hex.pm/builds/otp/amd64/ubuntu-24.04/$otp.tar.gz" \
      "$otp.tar.gz" 35186bdae840028df621d14f3a75c68eb52eea90fabd500f7946a5d74bdaf11b
    tar -xzf "$cache/$otp.tar.gz" -C "$cache"
    (cd "$cache/$otp" && ./Install -minimal "$PWD")
  fi
  if [[ ! -x "$cache/$elixir/bin/elixir" ]]; then
    fetch "https://builds.hex.pm/builds/elixir/$elixir.zip" \
      "$elixir.zip" 7863c546cda13fecc949e562e326042451dacf8fd8698a36783cb71eeb223b46
    unzip -qo "$cache/$elixir.zip" -d "$cache/$elixir"
  fi
  export PATH="$cache/$otp/bin:$cache/$elixir/bin:$cache/$lean/bin:$PATH"
  export MIX_HOME="$cache/mix"
  export MIX_DEPS_PATH="$cache/lynx/deps" MIX_BUILD_PATH="$cache/lynx/build"
  export LEAN_NUM_THREADS="${LEAN_NUM_THREADS:-4}"
  (
    cd lynx
    mix local.hex --if-missing --force
    mix deps.get --check-locked
    mix format --check-formatted mix.exs translate.exs
    mix run translate.exs "$scratch"
  )
  export LEAN_PATH="$scratch:$MIX_DEPS_PATH/lynx/Lean/.lake/build/lib/lean"
  # Each Lean file waits for the ones it imports: the translated modules and the proofs about them.
  cp lean/*.lean "$scratch/"
  (
    cd "$scratch"
    find Elixir Erlang ./*.lean -name '*.lean' 2>/dev/null | sed 's|^\./||' | sort -u | while read -r file; do
      strict=''
      [[ $file == */* ]] || strict='-DwarningAsError=true'
      printf 'all: %s\n%s: %s' "${file%.lean}.olean" "${file%.lean}.olean" "$file"
      sed -nE 's/^(public )?(meta )?import (all )?([^ ]+).*/\4/p' "$file" | sed 's|\.|/|g; s/[«»]//g' |
        while read -r import; do
          [[ ! -f "$import.lean" ]] || printf ' %s' "$import.olean"
        done
      printf '\n\tlean %s -o $@ $<\n' "$strict"
    done > proofs.mk
    make --silent --jobs="${LEAN_JOBS:-4}" --output-sync -f proofs.mk all | tee lean.log
  )
  grep -q 'checked with axioms' "$scratch/lean.log" ||
    { echo 'No Lean theorems audited' >&2; exit 1; }
) 9>"$cache/lynx.lock"

# The newest stable release. The files of 1.8.0 are still being replaced upstream.
jar=tla2tools-1.7.4.jar
fetch https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar \
  "$jar" 936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88
cp tla/*.tla tla/*.cfg "$scratch/"
(
  cd "$scratch"
  # Of several configurations of one module each has a name of its own after a dash.
  for config in *.cfg; do
    grep -Eq '^[[:space:]]*INVARIANTS?[[:space:]]+[^[:space:]]' "$config" ||
      { echo "Missing invariant in $config" >&2; exit 1; }
    module=${config%.cfg}
    java -XX:+UseParallelGC -cp "$cache/$jar" tlc2.TLC -workers auto -config "$config" "${module%%-*}"
  done
)

export PATH="$cache/kani-0.69.0/bin:$PATH"
if [[ ! -x "$cache/kani-0.69.0/bin/cargo-kani" ]]; then
  cargo install --locked --root "$cache/kani-0.69.0" kani-verifier --version '=0.69.0'
fi
cd kani
cargo metadata --locked --format-version 1 >/dev/null
# Some proofs replace the clock or say only what any exponential does.
cargo kani -Z stubbing -j 4 --output-format terse | tee "$scratch/kani.log"
# A harness that is no longer built must not go unnoticed. Change the number with the harnesses.
harnesses=20
grep -Fq "Complete - $harnesses successfully verified harnesses, 0 failures" "$scratch/kani.log" ||
  { echo "Not all of the $harnesses Kani harnesses succeeded" >&2; exit 1; }
