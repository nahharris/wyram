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
export LC_ALL=C
part=${1:-all}
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
reports=${PROOF_REPORTS:-$scratch/reports}

# These loops can exhaust the runner's memory if they share a machine.
declare -A large=(
  [expansion]=proofs::a_single_block_expands_to_every_place
  [columns]=worldgen::proofs::every_column_of_a_plain_chunk_counts
  [carvers]=worldgen::proofs::height::carvers_are_cut_to_the_world
  [batch]=proofs::a_batch_changes_exactly_its_blocks_or_nothing
)
parallel=(kani-{1..5})

audit() {
  local group inventory="$reports/proof-columns/all"
  grep -qx passed "$reports/proof-logic/result"
  test -s "$inventory"
  for group in "${!large[@]}" "${parallel[@]}"; do
    diff -u "$inventory" "$reports/proof-$group/all"
    test -s "$reports/proof-$group/ran"
  done
  # Keep duplicates. A repeated harness must fail just like a missing one.
  sort "$reports"/proof-*/ran > "$scratch/combined"
  diff -u "$inventory" "$scratch/combined"
  echo "Verified all $(wc -l < "$inventory") Kani harnesses exactly once."
}

if [[ $part == audit ]]; then
  audit
  exit 0
fi

for tool in java curl zstd rustup cargo unzip flock jq make; do
  command -v "$tool" >/dev/null || { echo "Missing prerequisite: $tool" >&2; exit 1; }
done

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

lean_checks() (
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
    # Compile the same macro branches that ship, including private ability callbacks.
    export MIX_ENV=prod
    mix local.hex --if-missing --force
    mix deps.get --check-locked
    mix format --check-formatted mix.exs translate.exs
    mix run translate.exs "$scratch"
  )
  export LEAN_PATH="$scratch:$MIX_DEPS_PATH/lynx/Lean/.lake/build/lib/lean"
  # Each Lean file waits for the ones it imports: the translated modules and the proofs about them.
  # The audit reads files of the game beside its own folder, so it runs there at the end.
  cp lean/*.lean "$scratch/"
  (
    cd "$scratch"
    find Elixir Erlang ./*.lean -name '*.lean' ! -name Audit.lean ! -name NoiseCheck.lean 2>/dev/null | sed 's|^\./||' | sort -u | while read -r file; do
      strict=''
      [[ $file == */* ]] || strict='-DwarningAsError=true'
      printf 'all: %s\n%s: %s' "${file%.lean}.olean" "${file%.lean}.olean" "$file"
      sed -nE 's/^(public )?(meta )?import (all )?([^ ]+).*/\4/p' "$file" | sed 's|\.|/|g; s/[«»]//g' |
        while read -r import; do
          [[ ! -f "$import.lean" ]] || printf ' %s' "$import.olean"
        done
      printf '\n\tlean %s -o $@ $<\n' "$strict"
    done > proofs.mk
    make --silent --jobs="${LEAN_JOBS:-4}" --output-sync -f proofs.mk all
  )
  cd lean
  lean -DwarningAsError=true Audit.lean | tee "$scratch/lean.log"
  grep -q 'checked with axioms' "$scratch/lean.log" ||
    { echo 'No Lean theorems audited' >&2; exit 1; }

  # The noise theorem is about definitions in Lean. Compare them with the Rust code.
  rustc --edition 2024 -O -A dead_code -o "$scratch/noise" ../noise/main.rs
  "$scratch/noise" > "$scratch/noise.txt"
  LEAN_PATH="$scratch:$LEAN_PATH" lean --run NoiseCheck.lean "$scratch/noise.txt"
) 9>"$cache/lynx.lock"

model_checks() (
  # The newest stable release. The files of 1.8.0 are still being replaced upstream.
  jar=tla2tools-1.7.4.jar
  fetch https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar \
    "$jar" 936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88
  cp tla/*.tla tla/*.cfg "$scratch/"
  cd "$scratch"
  # Of several configurations of one module each has a name of its own after a dash.
  for config in *.cfg; do
    grep -Eq '^[[:space:]]*INVARIANTS?[[:space:]]+[^[:space:]]' "$config" ||
      { echo "Missing invariant in $config" >&2; exit 1; }
    module=${config%.cfg}
    java -XX:+UseParallelGC -cp "$cache/$jar" tlc2.TLC -workers auto -config "$config" "${module%%-*}"
  done
)

if [[ $part == all || $part == logic ]]; then
  lean_checks
  model_checks
  mkdir -p "$reports/proof-logic"
  echo passed > "$reports/proof-logic/result"
  if [[ $part == logic ]]; then exit 0; fi
fi

export PATH="$cache/kani-0.69.0/bin:$PATH"
if [[ ! -x "$cache/kani-0.69.0/bin/cargo-kani" ]]; then
  cargo install --locked --root "$cache/kani-0.69.0" kani-verifier --version '=0.69.0'
fi
cd kani
cargo metadata --locked --format-version 1 >/dev/null

# Ask the compiler so new harnesses join the matrix automatically.
cargo kani list -Z stubbing --format json --output "$scratch"
jq -er '
  [.["standard-harnesses"][][], .["contract-harnesses"][][]] as $names |
  if ($names | unique | length) == (.totals["standard-harnesses"] + .totals["contract-harnesses"])
  then $names[] else error("Inconsistent Kani harness inventory") end
' "$scratch/kani-list.json" | sort > "$scratch/all"
# A new file also needs a Rust module declaration to reach the compiler.
declared=$(git grep -Eh '^[[:space:]]*#\[kani::proof(_for_contract)?\b' -- '*.rs' | wc -l)
compiled=$(wc -l < "$scratch/all")
if (( declared != compiled )); then
  echo "Found $declared Kani proofs in source but compiled $compiled. Check module declarations." >&2
  exit 1
fi
printf '%s\n' "${large[@]}" | sort > "$scratch/large"
comm -23 "$scratch/all" "$scratch/large" > "$scratch/parallel"
# Reject stale and duplicate entries in the list of large harnesses.
diff -u "$scratch/all" <(sort "$scratch/large" "$scratch/parallel")

run_group() {
  local jobs=$1 group=$2 name log="$scratch/$2.log"
  local -a filters=()
  while read -r name; do
    filters+=(--harness "$name")
  done < "$scratch/$group"
  local count=$((${#filters[@]} / 2))
  if (( count == 0 )); then echo "Empty Kani part: $group" >&2; exit 1; fi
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
  mkdir -p "$reports/proof-$group"
  cp "$scratch/all" "$scratch/ran" "$reports/proof-$group/"
}

for group in "${!large[@]}"; do
  if [[ $part == all || $part == "$group" ]]; then
    printf '%s\n' "${large[$group]}" > "$scratch/$group"
    run_group 1 "$group"
  fi
done
for i in "${!parallel[@]}"; do
  group=${parallel[$i]}
  if [[ $part == all || $part == "$group" ]]; then
    awk -v n="${#parallel[@]}" -v i="$i" '(NR - 1) % n == i' "$scratch/parallel" > "$scratch/$group"
    run_group 2 "$group"
  fi
done
if [[ $part == all ]]; then
  audit
elif [[ ! -s "$reports/proof-$part/ran" ]]; then
  echo "Unknown proof part: $part" >&2
  exit 1
fi
