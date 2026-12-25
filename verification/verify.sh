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
if [[ $(git rev-parse HEAD) != "$GITHUB_SHA" ]]; then
  echo "Proof checkout does not match $GITHUB_SHA" >&2
  exit 1
fi

# A retry can combine successful parts from different attempts of this run.
identity() {
  printf '%s %s %s\n' "$GITHUB_RUN_ID" "$GITHUB_SHA" "$1"
}

# These loops can exhaust the runner's memory if they share a machine.
declare -A large=(
  [expansion]=proofs::a_single_block_expands_to_every_place
  [columns]=worldgen::proofs::every_column_of_a_plain_chunk_counts
  [carvers]=worldgen::proofs::height::carvers_are_cut_to_the_world
  [batch]=proofs::a_batch_changes_exactly_its_blocks_or_nothing
)
parallel=(kani-{1..5})

schedule() {
  local inventory=$1 group weight name i least
  local -a load=()
  test -s "$inventory"
  sort -cu "$inventory"
  for group in "${!large[@]}"; do
    printf '%s\n' "${large[$group]}" > "$scratch/$group"
  done
  printf '%s\n' "${large[@]}" | sort > "$scratch/large"
  comm -23 "$inventory" "$scratch/large" > "$scratch/parallel"
  # Reject stale and duplicate entries in the list of large harnesses.
  sort "$scratch/large" "$scratch/parallel" | diff -u "$inventory" -

  # Every job, including a partial retry, reads the same committed snapshot.
  # A malformed row invalidates the whole snapshot. Never schedule from its names.
  if ! git show HEAD:verification/kani-times.tsv 2>/dev/null | awk -F '\t' '
    /^#/ { next }
    NF != 2 || $1 !~ /^[a-zA-Z0-9_:]+$/ || seen[$1]++ ||
      $2 !~ /^[1-9][0-9]*$/ || length($2) > 7 { exit 1 }
    { print }
  ' > "$scratch/weights"; then
    echo "No usable Kani timings. Using equal weights."
    : > "$scratch/weights"
  fi
  # 13 seconds is the rounded median in CI run 254. With no matches the
  # equal weights reduce to round robin over the sorted compiler inventory.
  awk '
    FILENAME == ARGV[1] { ms[$1] = $2; next }
    { weight = ($0 in ms ? ms[$0] : 13000); print weight, $0 }
  ' "$scratch/weights" "$scratch/parallel" | sort -k1,1nr -k2 > "$scratch/ordered"

  # Longest processing time first. Keep the lower shard index on ties.
  for i in "${!parallel[@]}"; do load[i]=0; done
  while read -r weight name; do
    least=0
    for i in "${!parallel[@]}"; do
      if (( load[i] < load[least] )); then least=$i; fi
    done
    printf '%s\n' "$name" >> "$scratch/${parallel[least]}"
    (( load[least] += weight ))
  done < "$scratch/ordered"
  for i in "${!parallel[@]}"; do
    group=${parallel[i]}
    sort -o "$scratch/$group" "$scratch/$group"
    echo "$group assigned $(wc -l < "$scratch/$group") harnesses, estimated ${load[i]} ms"
  done
}

audit() {
  local group inventory="$reports/proof-columns/all"
  for group in logic "${!large[@]}" "${parallel[@]}"; do
    identity "$group" | diff -u "$reports/proof-$group/identity" -
  done
  echo passed | diff -u "$reports/proof-logic/result" -
  for group in "${!large[@]}" "${parallel[@]}"; do
    diff -u "$inventory" "$reports/proof-$group/all"
    diff -u "$scratch/$group" "$reports/proof-$group/ran"
  done
  # Keep duplicates. A repeated harness must fail just like a missing one.
  sort "$reports"/proof-*/ran > "$scratch/combined"
  diff -u "$inventory" "$scratch/combined"
  echo "Verified all $(wc -l < "$inventory") Kani harnesses exactly once."
  summarize >> "$GITHUB_STEP_SUMMARY" || echo "::warning::Unable to write proof timings"
}

summarize() {
  local group
  printf '## Verification for %s\n\n' "$GITHUB_SHA"
  cat "$reports/proof-logic/durations" || echo "Logic timings unavailable."
  echo
  echo "| Kani part | Harnesses | Setup and inventory (s) | Proof command (s) |"
  echo "| --- | ---: | ---: | ---: |"
  cat "$reports"/proof-*/shard || echo "Shard timings unavailable."
  echo
  echo '<details><summary>Kani verification times in milliseconds by harness</summary>'
  echo
  echo '```tsv'
  echo "# $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
  sort "$reports"/proof-kani-*/timings.tsv || echo "# Ordinary timings incomplete"
  printf '```\n\nIsolated harnesses\n\n```tsv\n'
  for group in "${!large[@]}"; do
    cat "$reports/proof-$group/timings.tsv" || echo "# Missing $group timing"
  done
  printf '```\n\n</details>\n'
}

if [[ $part == audit ]]; then
  schedule "$reports/proof-columns/all"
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
  lean_seconds=$SECONDS
  model_checks
  mkdir -p "$reports/proof-logic"
  printf 'Lean and Lynx took %s s. TLC took %s s. Both include tool setup.\n' \
    "$lean_seconds" "$(( SECONDS - lean_seconds ))" > "$reports/proof-logic/durations"
  identity logic > "$reports/proof-logic/identity"
  echo passed > "$reports/proof-logic/result"
  if [[ $part == logic ]]; then exit 0; fi
fi

kani_start=$SECONDS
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
schedule "$scratch/all"
setup_seconds=$(( SECONDS - kani_start ))

run_group() {
  local jobs=$1 group=$2 name log="$scratch/$2.log"
  local -a filters=()
  while read -r name; do
    filters+=(--harness "$name")
  done < "$scratch/$group"
  local count=$((${#filters[@]} / 2))
  if (( count == 0 )); then echo "Empty Kani part: $group" >&2; exit 1; fi
  echo "Checking $count Kani harnesses ($group)"
  local start=$SECONDS report="$reports/proof-$group"
  cargo kani -Z stubbing -j "$jobs" --output-format terse --exact "${filters[@]}" | tee "$log"
  local elapsed=$(( SECONDS - start ))
  grep -Fxq "Complete - $count successfully verified harnesses, 0 failures, $count total." "$log" ||
    { echo "Missing successful Kani harnesses in $group" >&2; exit 1; }
  sed -nE 's/^(Thread [0-9]+: )?Checking harness (.+)\.\.\.$/\2/p' "$log" | sort > "$scratch/ran"
  diff -u "$scratch/$group" "$scratch/ran"
  # A proof that never reaches its case says nothing.
  awk 'match($0, /[0-9]+ of [0-9]+ cover properties satisfied/) {
    split(substr($0, RSTART), n, " ")
    if (n[1] != n[3]) { print "Unreached case in Kani: " $0; bad = 1 }
  } END { exit bad }' "$log" >&2
  mkdir -p "$report"
  identity "$group" > "$report/identity"
  cp "$scratch/all" "$scratch/ran" "$report/"
  printf '| %s | %s | %s | %s |\n' "$group" "$count" "$setup_seconds" "$elapsed" > "$report/shard"
  # Kani interleaves workers. The isolated jobs omit the thread prefix.
  awk '
    { worker = ($1 == "Thread" ? $2 : "single"); sub(/^Thread [0-9]+: /, "") }
    /^Checking harness .+\.\.\.$/ { sub(/\.\.\.$/, ""); name[worker] = $3 }
    /^Verification Time: [0-9]+(\.[0-9]+)?s$/ && (worker in name) {
      ms = int($3 * 1000 + 0.5)
      printf "%s\t%d\n", name[worker], (ms > 0 ? ms : 1)
      delete name[worker]
    }
  ' "$log" | sort > "$report/timings.tsv"
  if ! cut -f1 "$report/timings.tsv" | diff -q "$report/ran" -; then
    echo "::warning::Incomplete Kani timings for $group. Review before refreshing estimates."
  fi
}

for group in "${!large[@]}"; do
  if [[ $part == all || $part == "$group" ]]; then
    run_group 1 "$group"
  fi
done
for group in "${parallel[@]}"; do
  if [[ $part == all || $part == "$group" ]]; then
    run_group 2 "$group"
  fi
done
if [[ $part == all ]]; then
  audit
elif [[ ! -s "$reports/proof-$part/ran" ]]; then
  echo "Unknown proof part: $part" >&2
  exit 1
fi
