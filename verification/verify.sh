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
parts=("${@:-all}")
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
  [memory]=worldgen::structures::proofs::a_new_memory_has_256_slots_and_knows_nothing
  [realms]=worldgen::realm_proofs::blocks_change_only_in_their_realm_above_an_underworld
)
parallel=(kani-{1..3})

# Deal the harnesses of the core over its runners.
schedule_core() {
  local inventory=$1 group
  test -s "$inventory"
  sort -cu "$inventory"
  for group in "${!large[@]}"; do
    printf '%s\n' "${large[$group]}" > "$scratch/$group"
  done
  printf '%s\n' "${large[@]}" | sort > "$scratch/large"
  comm -23 "$inventory" "$scratch/large" > "$scratch/parallel"
  # Reject stale and duplicate entries in the list of large harnesses.
  sort "$scratch/large" "$scratch/parallel" | diff -u "$inventory" -

  order "$scratch/parallel" "$scratch/ordered"
  distribute "$scratch/ordered" "${parallel[@]}"
}

# The client keeps all of its harnesses on one runner.
schedule_client() {
  test -s "$1"
  sort -cu "$1"
  cp "$1" "$scratch/client"
  order "$scratch/client" "$scratch/client.ordered"
}

# Put the longest harnesses first.
order() {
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
  cut -f1 "$scratch/weights" > "$scratch/timed"
  # 13 seconds is the rounded median in CI run 254. With no matches the
  # equal weights reduce to round robin over the sorted compiler inventory.
  awk '
    FILENAME == ARGV[1] { ms[$1] = $2; next }
    { weight = ($0 in ms ? ms[$0] : 13000); print weight, $0 }
  ' "$scratch/weights" "$1" | sort -k1,1nr -k2 > "$2"
}

# Longest processing time first, breaking ties by shard or worker index.
# Keep each subsequence in weight order for a second pass within the shard.
distribute() {
  local ordered=$1 weight name i least group
  shift
  local -a groups=("$@") load=()
  for i in "${!groups[@]}"; do
    load[i]=0
    : > "$scratch/${groups[i]}.ordered"
  done
  while read -r weight name; do
    least=0
    for i in "${!groups[@]}"; do
      if (( load[i] < load[least] )); then least=$i; fi
    done
    printf '%s %s\n' "$weight" "$name" >> "$scratch/${groups[least]}.ordered"
    (( load[least] += weight ))
  done < "$ordered"
  for i in "${!groups[@]}"; do
    group=${groups[i]}
    cut -d ' ' -f2- "$scratch/$group.ordered" | sort > "$scratch/$group"
    echo "$group assigned $(wc -l < "$scratch/$group") harnesses, estimated ${load[i]} ms"
  done
}

audit() {
  local check
  for check in "$@"; do
    case $check in
      logic)
        identity logic | diff -u "$reports/proof-logic/identity" -
        echo passed | diff -u "$reports/proof-logic/result" -
        ;;
      kani-core)
        schedule_core "$reports/proof-columns/all"
        audit_harnesses "$reports/proof-columns/all" "${!large[@]}" "${parallel[@]}"
        ;;
      kani-client)
        schedule_client "$reports/proof-client/all"
        audit_harnesses "$reports/proof-client/all" client
        ;;
      *)
        echo "Unknown proof check: $check" >&2
        exit 1
        ;;
    esac
  done
  summarize >> "$GITHUB_STEP_SUMMARY" || echo "::warning::Unable to write proof timings"
}

audit_harnesses() {
  local inventory=$1 group
  shift
  : > "$scratch/combined"
  for group in "$@"; do
    identity "$group" | diff -u "$reports/proof-$group/identity" -
    diff -u "$inventory" "$reports/proof-$group/all"
    diff -u "$scratch/$group" "$reports/proof-$group/ran"
    cat "$reports/proof-$group/ran" >> "$scratch/combined"
  done
  # Keep duplicates. A repeated harness must fail just like a missing one.
  sort "$scratch/combined" | diff -u "$inventory" -
  echo "Verified all $(wc -l < "$inventory") Kani harnesses of $check exactly once."
}

summarize() {
  local group
  printf '## Verification for %s\n\n' "$GITHUB_SHA"
  cat "$reports/proof-logic/durations" 2>/dev/null || echo "Lean, Lynx and TLC did not run here."
  echo
  echo "| Kani part | Harnesses | Setup and inventory (s) | Proof command (s) |"
  echo "| --- | ---: | ---: | ---: |"
  cat "$reports"/proof-*/shard 2>/dev/null || echo "| None | | | |"
  echo
  echo '<details><summary>Kani verification times in milliseconds by harness</summary>'
  echo
  echo '```tsv'
  echo "# $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
  find "$reports" \( -path '*/proof-kani-*' -o -path '*/proof-client/*' \) -name timings.tsv -exec cat {} + | sort
  printf '```\n\nIsolated harnesses\n\n```tsv\n'
  for group in "${!large[@]}"; do
    cat "$reports/proof-$group/timings.tsv" 2>/dev/null || echo "# No $group timing"
  done
  printf '```\n\n</details>\n'
}

if [[ ${parts[0]} == audit ]]; then
  audit "${parts[@]:1}"
  exit 0
fi

# Whether this run includes a part. Without arguments it includes all of them.
wants() {
  [[ " ${parts[*]} " == *" $1 "* || ${parts[0]} == all ]]
}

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

if wants logic; then
  lean_checks
  lean_seconds=$SECONDS
  model_checks
  mkdir -p "$reports/proof-logic"
  printf 'Lean and Lynx took %s s. TLC took %s s. Both include tool setup.\n' \
    "$lean_seconds" "$(( SECONDS - lean_seconds ))" > "$reports/proof-logic/durations"
  identity logic > "$reports/proof-logic/identity"
  echo passed > "$reports/proof-logic/result"
  if [[ ${parts[*]} == logic ]]; then exit 0; fi
fi

kani_start=$SECONDS
export PATH="$cache/kani-0.69.0/bin:$PATH"
if [[ ! -x "$cache/kani-0.69.0/bin/cargo-kani" ]]; then
  cargo install --locked --root "$cache/kani-0.69.0" kani-verifier --version '=0.69.0'
fi
cd kani
cargo metadata --locked --format-version 1 >/dev/null

# Ask the compiler so new harnesses join automatically. Kani takes the target before `list`.
inventory() {
  local names=$1
  shift
  cargo kani "$@" list -Z stubbing --format json --output "$scratch"
  jq -er '
    [.["standard-harnesses"][][], .["contract-harnesses"][][]] as $names |
    if ($names | unique | length) == (.totals["standard-harnesses"] + .totals["contract-harnesses"])
    then $names[] else error("Inconsistent Kani harness inventory") end
  ' "$scratch/kani-list.json" | sort > "$names"
}

if [[ -e src/main.rs ]]; then
  inventory "$scratch/client.all" --bin client
else
  # A runner for the core has no files of the client. Cargo only wants to see one.
  echo 'fn main() {}' > src/main.rs
  : > "$scratch/client.all"
fi
inventory "$scratch/core.all" --lib

# A new file also needs a Rust module declaration to reach the compiler. Git searches only
# the files that are checked out.
declared=$(git grep -Eh '^[[:space:]]*#\[kani::proof(_for_contract)?\b' -- '*.rs' | wc -l)
compiled=$(cat "$scratch/core.all" "$scratch/client.all" | wc -l)
if (( declared != compiled )); then
  echo "Found $declared Kani proofs in source but compiled $compiled. Check module declarations." >&2
  exit 1
fi
schedule_core "$scratch/core.all"
if [[ -s $scratch/client.all ]]; then schedule_client "$scratch/client.all"; fi
setup_seconds=$(( SECONDS - kani_start ))

run_batch() {
  local jobs=$1 group=$2 lane=${3:-} name log="$scratch/$2.log"
  local -a filters=() target=(--lib)
  if [[ $group == *client* ]]; then target=(--bin client); fi
  while read -r name; do
    filters+=(--harness "$name")
  done < "$scratch/$group"
  local count=$((${#filters[@]} / 2))
  if (( count == 0 )); then echo "Empty Kani part: $group" >&2; exit 1; fi
  echo "Checking $count Kani harnesses ($group)"
  local -a kani=(cargo kani "${target[@]}" -Z stubbing -j "$jobs" --output-format terse --exact "${filters[@]}")
  if [[ -n $lane ]]; then
    # Kani instruments goto files in place. Only worker 0 inherits the finished
    # inventory build. Keep intermediates under each worker's own target.
    unset CARGO_BUILD_BUILD_DIR
    export TMPDIR="$scratch/$group.tmp" CARGO_BUILD_JOBS=1
    mkdir "$TMPDIR"
    if [[ $lane == 1 ]]; then
      kani+=(--target-dir "$scratch/target-1")
    fi
    # Keep raw output private for checks. Prefix live lines for ci-report.py.
    "${kani[@]}" | tee "$log" | stdbuf -oL sed "s/^/Thread $lane: /"
  else
    "${kani[@]}" | tee "$log"
  fi
  grep -Fxq "Complete - $count successfully verified harnesses, 0 failures, $count total." "$log" ||
    { echo "Missing successful Kani harnesses in $group" >&2; exit 1; }
  sed -nE 's/^(Thread [0-9]+: )?Checking harness (.+)\.\.\.$/\2/p' "$log" | sort > "$scratch/$group.ran"
  diff -u "$scratch/$group" "$scratch/$group.ran"
  # A proof that never reaches its case says nothing.
  awk 'match($0, /[0-9]+ of [0-9]+ cover properties satisfied/) {
    split(substr($0, RSTART), n, " ")
    if (n[1] != n[3]) { print "Unreached case in Kani: " $0; bad = 1 }
  } END { exit bad }' "$log" >&2
}

run_group() {
  local jobs=$1 group=$2 report="$reports/proof-$2" count start=$SECONDS
  local -a logs=("$scratch/$group.log")
  count=$(wc -l < "$scratch/$group")
  # Without a measurement for this shard, keep Kani's shared work queue.
  if [[ $jobs == 2 && $count -gt 1 ]] && grep -Fxqf "$scratch/$group" "$scratch/timed"; then
    # Kani 0.69 sorts by source location regardless of --harness order.
    distribute "$scratch/$group.ordered" "$group.0" "$group.1"
    local first second status=0
    run_batch 1 "$group.0" 0 &
    first=$!
    run_batch 1 "$group.1" 1 &
    second=$!
    # Reap both before cleanup. A later success must never hide a failure.
    wait "$first" || status=$?
    wait "$second" || status=$?
    if (( status != 0 )); then return "$status"; fi
    sort "$scratch/$group.0.ran" "$scratch/$group.1.ran" > "$scratch/$group.ran"
    diff -u "$scratch/$group" "$scratch/$group.ran"
    logs=("$scratch/$group.0.log" "$scratch/$group.1.log")
  else
    run_batch "$jobs" "$group"
  fi
  local elapsed=$(( SECONDS - start ))
  mkdir -p "$report"
  identity "$group" > "$report/identity"
  if [[ $group == client ]]; then cp "$scratch/client.all" "$report/all"; else cp "$scratch/core.all" "$report/all"; fi
  cp "$scratch/$group.ran" "$report/ran"
  printf '| %s | %s | %s | %s |\n' "$group" "$count" "$setup_seconds" "$elapsed" > "$report/shard"
  # Timing data is optional. Each raw log has its own worker namespace.
  if ! python3 ../../scripts/kani_timings.py "${logs[@]}" | sort > "$report/timings.tsv" ||
     ! cut -f1 "$report/timings.tsv" | diff -q "$report/ran" -; then
    echo "::warning::Incomplete Kani timings for $group. Review before refreshing estimates."
  fi
}

# Try single proofs without a report, so that nothing counts them as a whole check.
run_named() {
  local word target name
  for word in "$@"; do
    cat "$scratch/core.all" "$scratch/client.all" | grep -F -- "$word" ||
      { echo "No Kani harness contains $word" >&2; exit 1; }
  done | sort -u > "$scratch/named"
  for target in core client; do
    comm -12 "$scratch/named" "$scratch/$target.all" > "$scratch/named-$target.all"
    comm -23 "$scratch/named-$target.all" "$scratch/large" > "$scratch/named-$target"
    if [[ -s $scratch/named-$target ]]; then run_batch 2 "named-$target"; fi
  done
  comm -12 "$scratch/named" "$scratch/large" > "$scratch/named-large.all"
  while read -r name <&3; do
    echo "$name" > "$scratch/named-large"
    run_batch 1 named-large
  done 3< "$scratch/named-large.all"
}

if [[ ${parts[0]} == named ]]; then
  run_named "${parts[@]:1}"
  exit 0
fi

known=" all logic ${!large[*]} ${parallel[*]} client "
for part in "${parts[@]}"; do
  if [[ $known != *" $part "* ]]; then echo "Unknown proof part: $part" >&2; exit 1; fi
done
for group in "${!large[@]}"; do
  if wants "$group"; then run_group 1 "$group"; fi
done
for group in "${parallel[@]}" client; do
  if wants "$group"; then run_group 2 "$group"; fi
done
if [[ ${parts[0]} == all ]]; then audit logic kani-core kani-client; fi
