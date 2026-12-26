# Browser voxel operations

Build this crate from the repository root with the project's Rust toolchain, the
`wasm32-unknown-unknown` target and wasm-bindgen CLI 0.2.129.

```powershell
cargo build --manifest-path web/core/Cargo.toml --locked --target wasm32-unknown-unknown --release
wasm-bindgen web/core/target/wasm32-unknown-unknown/release/wyram_web_core.wasm --target web --out-name core --out-dir web/dist/core
```

Initialize `core.js` once in the worker running the engine. Call
`invoke(name, bytes)` with the bare NIF name and uncompressed
`:erlang.term_to_binary(args)` where `args` is a list in native argument order.
Decode the returned bytes with `:erlang.binary_to_term/1`. The module implements
the gameplay calls from `Wyram.Engine.Native`. Elixir still wraps `sweep_packed`
in `sweep_bodies` to resolve surface properties.

Each successful `compile_generator` returns `{:ok, handle}`. A positive integer
identifies one immutable generator for the lifetime of this Wasm instance.
Keep the handle in the same worker. Discard the instance when the page ends.
A single mutable slot would change the terrain of an earlier handle when
another generator is compiled. The registry retains generators until teardown,
so compile at world startup, never per region. Regions own the returned data.

## Run the desktop's checks of the world

`tests/world.exs` starts the browser's own engine modules without a browser. It
sends their calls to the web files above through Node 22.7 or later and runs
desktop scripts unchanged, with their expectations of the official seed 2026
world. Run `web/engine/build.sh` first, then the following on Linux.

```sh
cd web/engine
export MIX_ENV=prod MIX_BUILD_PATH="$PWD/_build/prod"
mix run --no-start --no-compile ../core/tests/world.exs open-sea kelp skies
```

`flight`, `giant-trees`, `kelp`, `liquids`, `open-sea`, `realms`, `red-desert`,
`skies`, `stone-trunks` and `trees` exercise the shared engine. `red-desert`
reconstructs the former mixed terrain in memory. The desktop smoke suite
separately opens an edited world in `test-legacy-surface-save.exs`.
`worldgen` checks its terrain and edits,
then stops where it reopens a saved world, which the browser cannot do. Other
scripts need the desktop's control server, client port or plugin files. This does
not replace the comparison with Windows below.

## Compare with packaged Windows

Run `mise run package` at the same revision, build the web files above, then run
the following with Node.js on PATH from the repository root.

```powershell
pwsh -NoProfile -File web/core/tests/compare.ps1
```

The packaged engine boots with its own official plugin in a fresh data directory
under the ignored Cargo target. It sends real ETF arguments to the web module
loaded in Node and compares decoded results with the Windows NIF. This includes
the short byte lists OTP can encode as STRING_EXT, a stale edit followed by a
fresh edit, collision and immersion, seed 2026 terrain from all four realms and
a visible distant edit. Only biome air weights allow a rounding difference
(up to 1e-15 absolute, reported when present). This comparison leaves browser
startup, scheduling, rendering and live play to the static release test.
