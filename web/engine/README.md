# Browser engine

Run `bash web/engine/build.sh` from the repository root on Ubuntu 24.04.
Use OTP 29.1.1, Elixir 1.20.4 compiled for OTP 29, Hex, Rebar3, Make and a C
compiler. Install Hex and Rebar with `mix local.hex --force` and
`mix local.rebar --force` if needed. The standalone Mix project locks Popcorn
1.0.2, including its matching VM, worker scripts and JavaScript API. The build
replaces `web/dist/engine/`. Keep the generated directory layout intact.

The page also needs `web/dist/core/core.js` and `core_bg.wasm` from the same
revision. Serve JavaScript modules as JavaScript and Wasm as
`application/wasm`. Popcorn needs cross-origin isolation, shared memory and
permission to evaluate JavaScript on its worker. See the
[Popcorn deployment guide](https://hexdocs.pm/popcorn/1.0.2/deployment.html).
Keep isolation scoped to the game.

## One session

Import `startEngine` from `./engine/engine.js` relative to the game page.
Install the packet callback before awaiting startup. It can receive the
initial catalog while the application is starting.

```js
const engine = await startEngine(onPacket, onError);
engine.send(packetBytes);
// When leaving play
engine.stop();
```

Both directions use the desktop packet bodies as `Uint8Array` values. The
worker removes a private byte that prevents Popcorn from converting valid
UTF-8 packets into strings. The port's four-byte length belongs only to the
desktop transport. The client negotiates packed formats with its usual
`capabilities` packet. The browser starts with a near radius of four chunks
and three distant rings. The normal view packet can change these.

Every call creates an independent worker with a Rust instance, a Popcorn VM
and a fresh page store. A lost store must end the session. Restarting it
would make unloaded edits disappear while the player was still in the
world. The supervisor allows zero restarts and its monitor reports failure
to the page. Startup errors also reject the startup promise. Stopping the
worker discards the VM and generator handles.

## What stays shared

`prepare.exs` builds an ignored source tree under `_build/`. It substitutes
the browser startup, transport and voxel calls, removes unreachable disk
recovery branches and compiles [the session adapters](../session/README.md).
The build fails if a source boundary is missing or ambiguous. Review the
generated files after changing any of those sections in the desktop engine.
The desktop project has no dependency on this tree.

Mix compiles the official plugin through its own public API and runs the
desktop manifest generator's module and hash checks. `catalog.exs` runs
`PluginCatalog.build` and `check_abilities` before packaging the lookup
tables. The browser uses `WorldSave.new` with the game's seed, without
scanning folders. Region owners, character steps, collision decisions,
revision rejection and wire encoders come from the desktop sources.

The Rust bridge sends each existing batch as the external term for a list
of positional arguments and decodes the returned term. A single owner keeps
one invocation in flight. This can delay simulation behind terrain work.
The renderer continues independently. At 16 outstanding packets the port
waits for consumption. The page reports an error if 128 inputs pile up
before the port accepts them, since silently dropping an edit or a key
release would change play.

## Check a static build

With Playwright installed for Node, point `GAME_URL` at the isolated game
page including its trailing slash. Run this from the repository root before
clicking Play. The check starts and stops its own independent engine.

```sh
node --input-type=module <<'JS'
import { chromium } from "playwright";
import { checkSession } from "./web/engine/test/session.mjs";
const browser = await chromium.launch();
try {
  const page = await browser.newPage();
  await page.goto(process.env.GAME_URL);
  await page.waitForFunction(() => crossOriginIsolated);
  console.log(await page.evaluate(checkSession));
} finally {
  await browser.close();
}
JS
```

The test expects seed 2026. It requires the official dwarf, grass and stone,
sky, packed near and distant terrain, a revised chunk with the placed stone
and horizontal movement in response to sequenced input. This checks the
browser packet boundary. Canvas presentation, actual controls, session
isolation, reload, long travel, hosting and Windows parity still need the
release checks. No formal result covers the new worker bridge.
