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

Import `openEngine` from `./engine/engine.js` relative to the game page.
The packet callback can receive the initial catalog while the application
is starting. `send` and `stop` work at once. Packets sent early wait in
order until the engine can read them. `ready` rejects if startup fails, and
`onError` reports any failure once. `stop` can be called at any time, any
number of times.

```js
const engine = openEngine(onPacket, onError);
engine.send(packetBytes);
await engine.ready;
// When leaving play
engine.stop();
```

`startEngine(onPacket, onError)` resolves to the same object once the
engine is ready, for callers that only send after startup.

Both directions use the desktop packet bodies as `Uint8Array` values. The
worker removes a private byte that prevents Popcorn from converting valid
UTF-8 packets into strings. The port's four-byte length belongs only to the
desktop transport. The client negotiates packed formats with its usual
`capabilities` packet. The browser starts with a near radius of four chunks
and three distant rings. The browser compiles that radius into its copy of
`ChunkStream` and keeps the production ring rules. The normal view packet
can change both values during play.

Every call creates an independent worker with a Rust instance, a Popcorn VM
and a fresh page store. A lost store must end the session. Restarting it
would make unloaded edits disappear while the player was still in the
world. The same holds for the process in front of the Rust instance. The
page's client has already received its catalog and cannot take a second
one, so a lost client port ends the session too. The supervisor shuts down
with any of the three ([`lifetime.ex`](lib/lifetime.ex)) and its monitor
reports failure to the page.

The other processes restart one at a time as on desktop: the plugin
manager, world, sky, regions, liquids and characters. They read regions and
the clock back from the store. An abrupt region crash can lose the edits
since its last snapshot, as on desktop, and restarted characters begin at
the spawn again. A process that fails more than three times in five seconds
ends the session. A restart is only as good as the client port's patience:
a call into a process that is down still stops the port and the world.
Nothing has measured how often that happens in a browser.

Startup errors also reject the startup promise. Stopping the worker
discards the VM and generator handles.

```sh
cd web/engine
elixir test/lifetime_test.exs
elixir test/specs_test.exs
elixir test/sky_samples_test.exs
elixir test/client_port_test.exs
elixir test/world_test.exs
# Or load all five suites in one VM.
elixir -r 'test/*_test.exs' -e ''
```

## What stays shared

`prepare.exs` builds an ignored source tree under `_build/`. It keeps every engine
module in its folder and leaves those in subfolders untouched. It substitutes
the browser startup, transport and voxel calls, removes unreachable disk
recovery branches and compiles [the session adapters](../session/README.md).
The build fails if a source boundary is missing or ambiguous. Review the
generated files after changing any of those sections in the desktop engine.
The desktop project has no dependency on this tree.

Each build clears the browser's production build, plugin stage and engine
output. Mix compiles the engine and official plugin in `prod` using only
the public plugin API. The desktop manifest generator checks the profile,
module ownership and hashes. `catalog.exs` runs
`PluginCatalog.build` and `check_abilities` before packaging the lookup
tables. The browser uses `WorldSave.new` with the game's seed, without
scanning folders. Region owners, character steps, collision decisions,
revision rejection and wire encoders come from the desktop sources.

After Popcorn packages the engine, `elixir test/production.exs` checks the
shipped plugin modules against the manifest and checks the engine BEAMs
for development services, trace calls, teleportation and clock controls.
The player can still pass time and choose the weather.

The Rust bridge sends each existing batch as the external term for a list
of positional arguments and decodes the returned term. A single owner keeps
one invocation in flight. This can delay simulation behind terrain work.
The renderer continues independently.

## Waiting behind the one instance

On desktop every owner calls Rust from its own thread. Here each call waits
its turn at the single instance, at times for seconds while terrain is
made. Three adapters in `prepare.exs` keep that wait from ending a session.
None changes a rule of the game or a desktop file.

* The client port takes no sky sample itself. One task at a time does
  ([`sky_samples.ex`](lib/sky_samples.ex)). A regular refresh while a
  sample is on its way starts no other. A change of time or weather drops
  the answer on its way and takes exactly one more. The port reads input
  meanwhile, so the 250 ms after which a character lets go of its keys no
  longer depend on the sky.
* The sky's owner hands out its clock and weather, and the caller works out
  the sample. The owner itself never waits for the instance, so passing
  time and setting the weather answer at once.
* `World` waits for a region owner without the desktop's five seconds. A
  caller that gave up ended the session, or asked again while its first
  request was still on its way.

Nothing retries by itself. A dead owner still fails its caller at once
through the monitor of `GenServer.call`. A call into the instance that
never returns ends the session after 60 seconds in
[`core.ex`](lib/core.ex), and `worker.js` gives Popcorn the same 60
seconds to confirm a delivered packet. These are limits read from the
source. No measurement on a quiet machine stands behind them yet.

## Packets to the page

The page answers for each packet with its size, and
[`window.js`](window.js) makes the port wait while 16 packets or 8 MiB are
unanswered. `onPacket` answers by returning. A receiver that is behind
returns a promise instead and answers when it resolves. The game client
does so while 512 packets or 16 MiB wait for its frames
([`web/client/inbox`](../client/inbox/src/lib.rs)). So at most 527 packets
and 28 MiB wait on the page, against the 2048 packets and 64 MiB that end a
session.

A waiting port reads no input, and the page keeps the newest input for it.
The wait ends once the client has admitted the packets it kept back, 16 at
most, which a frame that keeps up does at once. A page that needs longer
than 250 ms for them sees its character let go of the keys until the port
reads again. Such a page was already more than 512 packets behind.

The engine's 180 seconds for startup count only while the page is visible,
like the page's own 240 seconds. Popcorn's limits inside the worker, 60
seconds to boot and 90 to start the application, run on regardless.

## Packets to the engine

The port acknowledges each packet it reads. [`outbox.js`](outbox.js) lets
16 unacknowledged packets travel and keeps the rest on the page, including
everything sent before the engine is ready. It follows the desktop
client's `queue.rs`. A waiting input or view gives way to a newer one,
which goes to the back of the queue. Each input carries the counted
presses and the keys still held, so a stalled engine costs intermediate
motion only, and the last input always arrives. Edits and other requests
keep their order. The session ends with an error once 128 of them wait,
as the desktop client does, since losing an edit silently would change
play. Movement alone never ends a session.

Order rests on Popcorn 1.0.2. Its `send` posts to the VM worker before its
first `await`, and the VM worker enqueues each message without yielding
(`index.mjs` `sendBridge`, `worker.mjs` `popcorn:send`). `JS.run!` awaits
the promise that `self.output` returns, which is what holds the port at 16
packets. This was read in the bundled runtime. It is not a documented
guarantee, so recheck it when the Popcorn version changes. An
acknowledgement for a packet that was never sent ends the session.

```sh
node --test "web/engine/test/*.test.mjs"
```

These also cover `window.js` and the page's side of both waits.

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
