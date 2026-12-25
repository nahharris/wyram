#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

revision=$(git rev-parse --verify HEAD)
check_source() {
  if [[ $(git rev-parse HEAD) != "$revision" || -n $(git status --porcelain) ]]; then
    echo "A pinned web build requires a clean checkout at $revision." >&2
    exit 1
  fi
}
check_source

export RUSTUP_TOOLCHAIN=1.98.1
target=wasm32-unknown-unknown
rustup target add --toolchain "$RUSTUP_TOOLCHAIN" "$target"

# Keep the CLI local to each lock version. The two crates can upgrade separately.
build_wasm() (
  name=$1
  crate=$2
  dir="web/$name"
  version=$(python3 - "$dir/Cargo.lock" <<'PY'
import sys, tomllib
with open(sys.argv[1], "rb") as lock:
    packages = tomllib.load(lock)["package"]
version, = [p["version"] for p in packages if p["name"] == "wasm-bindgen"]
print(version)
PY
  )
  tools="$PWD/web/.tools/wasm-bindgen-$version"
  export PATH="$tools/bin:$PATH"
  if [[ $(wasm-bindgen --version 2>/dev/null || true) != "wasm-bindgen $version" ]]; then
    cargo install wasm-bindgen-cli --version "=$version" --locked --bin wasm-bindgen --root "$tools"
  fi

  if [[ $name == client && -f web/client/build.sh ]]; then
    bash web/client/build.sh
  else
    cargo build --manifest-path "$dir/Cargo.toml" --locked --release \
      --target "$target" --target-dir "$dir/target"
    wasm-bindgen "$dir/target/$target/release/$crate.wasm" \
      --target web --out-dir "web/dist/$name" --out-name "$name"
  fi
)

# An overlay would carry workers and other files removed since the last build.
rm -rf -- web/dist
mkdir -p web/dist web/release
git archive "$revision:web/site" | tar -x -C web/dist
client=native/crates/wyram_client
cp LICENSE "$client/assets/sixpeak.txt" "$client/fonts/Jersey10-Regular.ttf" \
  "$client/fonts/OFL.txt" web/dist/
printf '%s\n' "$revision" >web/dist/REVISION

build_wasm core wyram_web_core
build_wasm client client
bash web/engine/build.sh

check_source
for file in web/dist/{index.html,core/core.js,core/core_bg.wasm,client/client.js,client/client_bg.wasm} \
  web/dist/engine/{engine.js,worker.js,index.mjs,worker.mjs,beam.emu.mjs,beam.wasm,otp/manifest.json} \
  web/dist/engine/otp/lib/{app,deps,stdlib}.*.tar; do
  if [[ ! -s "$file" ]]; then
    echo "Missing web release file: $file" >&2
    exit 1
  fi
done

# Pages serves the original URLs. Only drop Popcorn's optional encodings when
# neither the runtime nor its manifest asks for a compressed URL.
(
  cd web/dist/engine
  if grep -Eq '\.(br|gz)\b' ./*.js ./*.mjs otp/manifest.json; then
    echo "Keeping compression variants referenced by the engine."
  else
    [[ $? == 1 ]] || exit 1
    for original in index.mjs worker.mjs beam.emu.mjs beam.wasm otp/lib/*.tar; do
      if [[ -s "$original" ]]; then
        rm -f -- "$original.br" "$original.gz"
      fi
    done
  fi
)

archive="wyram-web-$revision.tar.gz"
tar --sort=name --mtime="@$(git show -s --format=%ct "$revision")" \
  --owner=0 --group=0 --numeric-owner -czf "web/release/$archive" -C web/dist .
cd web/release
sha256sum "$archive" | tee "$archive.sha256"
