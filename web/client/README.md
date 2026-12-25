# WebGPU client

[Build and check the static release](../README.md) to play. The standalone
Cargo project compiles the Windows client's game loop, packet codecs, egui
interface, renderer and shaders for `wasm32-unknown-unknown`. The Windows
workspace has no dependency on this project. For a client-only rebuild from
the repository root, use the wasm-bindgen CLI matching this lockfile.

```sh
cargo build --locked --manifest-path web/client/Cargo.toml --release --target wasm32-unknown-unknown
wasm-bindgen web/client/target/wasm32-unknown-unknown/release/client.wasm \
  --target web --out-name client --out-dir web/dist/client
```

Keep the generated `snippets/` directory alongside the glue and Wasm. Load
the module once per page and await its default initializer. Call
`start(canvas, onPacket, onError, onReady)` once. Have the outbound queue
ready first, since the client immediately sends the view and capabilities.
`receive(bytes)` can run as soon as `start` returns, including during WebGPU
startup. Each `Uint8Array` in either direction contains one desktop packet
without the port's length prefix. The client reports a terminal error on
invalid input or inbox overflow. Retry by reloading the page.

`receive` returns nothing while the client keeps up. Each packet costs its
wire size or 512 KiB, whichever is larger. Above 32 MiB of credit the client
returns a separate promise for each packet. Admissions free credit for whole
answers in order ([packets to the page](../engine/README.md#packets-to-the-page)).
A visible page admits up to 32 packets per frame, checking a 1 ms budget
before each. A hidden page schedules one such batch per event when 64 packets
wait or credit is owed. Drains can resume when WebGPU becomes ready.
The inbox and its limits are plain Rust:

```sh
cargo test --locked --manifest-path web/client/inbox/Cargo.toml
```

Call `stop()` when the page ends the session, for example after an engine
error, a startup timeout or `pagehide`. It is safe at any time and any number
of times, including before `start` and after the client reported an error of
its own. The first ending stops the three workers and the page listeners and
destroys the WebGPU device at once, also while WebGPU is still starting or
after a handler has panicked. A device that arrives later is destroyed on
arrival. The event loop then wakes, also in a hidden tab that draws no
frames, to exit. From then on `receive` ignores packets and no later failure
reaches `onError`. A session reports at most one error, and a stop by the
page reports none. Losing focus never ends the session.

The three workers start together or not at all: if one cannot start, the
ones already running are terminated before the error is reported.

```sh
node --test "web/client/test/*.test.mjs"
```

The page can go offline from `onReady`. This requires a rendered world,
an available player and three initialized module workers. Starting a worker
only when its first job arrives can require a network fetch long after play
starts, for example when placing a luminous block for the first time.

## Sending input

The web-only `Game::send_packet` in [browser.rs](browser.rs) serializes
JSON on the canvas thread and passes the bytes to JavaScript. The
[Windows IPC contract](../../docs/outbound-ipc.md) puts serialization,
stdout writes and flushes on a worker. The browser has no stdout pipe.
Its [packets](../../native/crates/wyram_client/src/packet.rs) have fixed
fields of bounded size, including counters and a choice of static weather
names. No world data or user text enters this serialization.

The [outbox](../engine/outbox.js) copies or queues the packet without
waiting for the engine. Up to 16 travel without acknowledgement. The
queue keeps the latest waiting input and view at their new positions,
plus up to 128 ordered requests, including edits. Another ordered request
ends the session with an error. The engine acknowledges reading a packet
before applying it. These bounds give no measured frame or input latency.

## The run key

Browsers close the tab on Ctrl+W and switch tabs on Ctrl+1 to 9, and a page
cannot prevent either. On Windows Left Ctrl runs and zooms while W and the
number keys are in use. In the browser **Z** takes its place: hold it to run
and turn the wheel with it to zoom. Left Ctrl does nothing there. The
controls screen and the landing page name Z. Tapping W twice runs on both.
The Windows client keeps Left Ctrl.

## Work in flight

Each worker owns its own memory and catalog and replies in submission order.
The client counts queued work and replies awaiting collection against limits
of 16 chunk meshes, 8 light bricks and 8 distant meshes. It keeps at most one
waiting update per wanted tile. Admission happens on the canvas thread.

* A chunk must still have the dispatched generation at upload.
* A light slot must still identify the requested chunk and turn, with no
  pending invalidation.
* A distant tile can leave view and return at the same key while its first
  job is running. Membership alone would accept the old heights. A forget
  or replacement invalidates the old position in the worker's FIFO. The
  later result for the same key can still be admitted.

The light rule shows no brick older than the last change near it. In
exchange, a slot gets new light only when a job finishes between two such
changes. The engine advances liquids every 100 ms, a change near a light
makes up to 27 slots wait, and one worker answers in order with at most 8
jobs ahead. Beside a running flow, light can therefore stay as it was until
the flow pauses for that long. Windows shows the intermediate bricks
instead. Nobody has measured how often a browser reaches this.

## Check the page boundary

Use a clean browser profile with WebGPU and the official engine. After the
canvas takes focus, go offline, click to capture, then move with W. Release
pointer lock while holding W. Movement must stop, the menu must appear and
resuming must allow fresh movement. Hold Z while moving to run, and check
that Left Ctrl changes nothing. Open and close inventory with E, cycle
the camera with F5, resize the page, then aim down and place and remove a
blue crystal with the mouse. Check both edits in the scene. Watch for worker
fetches after startup and for uncaught errors or device loss.

Repeat the [travel and return checks](../session/acceptance.md) against the
same revision on Windows. Record browser, adapter, viewport, focus, startup
and frame intervals. Browser callback intervals measure scheduling.
These checks sample real sessions. They do not cover every
worker interleaving or establish a timing guarantee.
