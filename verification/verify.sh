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
for tool in java curl zstd rustup cargo unzip flock jq; do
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
  (
    cd "$scratch"
    # Each file after the ones that it imports.
    for module in Integer String/Chars/_cutoffs ArgumentError/_cutoffs \
      Wyram/Engine/{World,ChunkData,ChunkStream,DistantTerrain,Region}; do
      lean -o "Elixir/$module.olean" "Elixir/$module.lean"
    done
  )
  cd lean
  for module in Packed Address ChunkData Noise Columns Runs Near Region; do
    lean -DwarningAsError=true -o "$scratch/$module.olean" "$module.lean"
  done
  lean -DwarningAsError=true Audit.lean | tee "$scratch/lean.log"
  grep -q 'checked with axioms' "$scratch/lean.log" ||
    { echo 'No Lean theorems audited' >&2; exit 1; }

  # The noise theorem is about definitions in Lean. Compare them with the Rust code.
  rustc --edition 2024 -O -A dead_code -o "$scratch/noise" ../noise/main.rs
  "$scratch/noise" > "$scratch/noise.txt"
  LEAN_PATH="$scratch:$LEAN_PATH" lean --run NoiseCheck.lean "$scratch/noise.txt"
) 9>"$cache/lynx.lock"

# The newest stable release. The files of 1.8.0 are still being replaced upstream.
jar=tla2tools-1.7.4.jar
fetch https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar \
  "$jar" 936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88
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

# These unroll all 256 columns or all 4,096 blocks. Running them together
# can exhaust the memory of a GitHub runner.
large=(
  proofs::a_single_block_expands_to_every_place
  worldgen::proofs::every_column_of_a_plain_chunk_counts
)

# Ask the compiler, so new harnesses join the parallel group automatically.
export LC_ALL=C
cargo kani list -Z stubbing --format json --output "$scratch"
jq -er '
  [.["standard-harnesses"][][], .["contract-harnesses"][][]] as $names |
  if ($names | unique | length) == (.totals["standard-harnesses"] + .totals["contract-harnesses"])
  then $names[] else error("Inconsistent Kani harness inventory") end
' "$scratch/kani-list.json" | sort > "$scratch/all"
printf '%s\n' "${large[@]}" | sort > "$scratch/serial"
comm -23 "$scratch/all" "$scratch/serial" > "$scratch/parallel"
# A stale or repeated name in the serial list must fail before any proof runs.
diff -u "$scratch/all" <(sort "$scratch/serial" "$scratch/parallel")

run_group() {
  local jobs=$1 group=$2 name log="$scratch/$2.log"
  local -a filters=()
  while read -r name; do
    filters+=(--harness "$name")
  done < "$scratch/$group"
  local count=$((${#filters[@]} / 2))
  echo "Checking $count Kani harnesses ($group)"
  cargo kani -Z stubbing -j "$jobs" --output-format terse --exact "${filters[@]}" | tee "$log"
  grep -Fq "Complete - $count successfully verified harnesses, 0 failures" "$log" ||
    { echo "Missing successful Kani harnesses in $group" >&2; exit 1; }
  sed -nE 's/^(Thread [0-9]+: )?Checking harness (.+)\.\.\.$/\2/p' "$log" | sort > "$scratch/ran"
  diff -u "$scratch/$group" "$scratch/ran"
  # A proof that never reaches its case says nothing.
  awk 'match($0, /[0-9]+ of [0-9]+ cover properties satisfied/) {
    split(substr($0, RSTART), n, " ")
    if (n[1] != n[3]) { print "Unreached case in Kani: " $0; bad = 1 }
  } END { exit bad }' "$log" >&2
}

run_group 1 serial
run_group 2 parallel
