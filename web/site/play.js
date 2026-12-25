const play = document.querySelector("#play");
const status = document.querySelector("#status");
const retry = document.querySelector("#retry");
const landing = document.querySelector("#landing");
const canvas = document.querySelector("#game");
let revision;

function unavailable(message, error) {
  if (error) console.error(error);
  play.hidden = true;
  status.classList.remove("loading");
  status.textContent = message;
  retry.hidden = false;
}

// Runs `expired` once the page has been visible for `limit` milliseconds in
// all. A hidden page draws no frame, so however healthy its session is, the
// first frame of the world cannot come. Returns what cancels the wait.
function afterVisible(limit, expired) {
  let left = limit;
  let shown;
  let timer;
  function update() {
    clearTimeout(timer);
    if (shown !== undefined) left -= performance.now() - shown;
    shown = document.hidden ? undefined : performance.now();
    if (shown !== undefined) timer = setTimeout(expired, Math.max(left, 0));
  }
  document.addEventListener("visibilitychange", update);
  update();
  return () => {
    clearTimeout(timer);
    document.removeEventListener("visibilitychange", update);
  };
}

// What a failure says about itself decides the advice. The page shows none of
// its words, which name internals.
function explain(error, playing) {
  const reason = String(error);
  if (/shapes of connecting blocks/i.test(reason)) {
    return "Wyram couldn’t read this world’s blocks in the browser. Try again or play on Windows.";
  }
  if (/could not keep up|no longer reading edits/i.test(reason)) {
    return "This browser couldn’t keep up with the world. Try again or play on Windows.";
  }
  if (playing) return "The game stopped. Try again to start a new world.";
  if (/WebGPU|graphics adapter/i.test(reason)) {
    return "Wyram couldn’t start WebGPU. Check graphics acceleration or try another desktop browser.";
  }
  if (/timed out|too long/i.test(reason)) {
    return "Starting the world took too long. Try again or play on Windows.";
  }
  return "Wyram couldn’t load. Check your connection and try again.";
}

async function readRevision() {
  const response = await fetch("./REVISION", { cache: "no-store", signal: AbortSignal.timeout(15000) });
  if (!response.ok) throw new Error("Missing game revision");
  return (await response.text()).trim();
}

async function controlPage() {
  const worker = new URL("./isolate.js", import.meta.url);
  const service = navigator.serviceWorker;
  await service.register(worker, { scope: "./", updateViaCache: "none" });
  if (service.controller?.scriptURL !== worker.href) {
    await new Promise(resolve => service.addEventListener("controllerchange", resolve, { once: true }));
  }
  if (service.controller?.scriptURL !== worker.href) throw new Error("Game worker did not take control");
}

async function prepare() {
  status.textContent = "Checking browser support…";
  if (!window.isSecureContext) {
    unavailable("Open this page over HTTPS to play Wyram.");
    return;
  }
  if (!navigator.gpu || !window.WebAssembly || !window.Worker || !document.body.requestPointerLock) {
    unavailable("Wyram needs a desktop browser with WebGPU, WebAssembly, web workers and mouse capture. Check that graphics acceleration is enabled.");
    return;
  }
  // A claim can control the current page, but only a new navigation can
  // apply the isolation headers. Never reload an active game on updates.
  const attempted = history.state?.wyramIsolation;
  if (attempted) history.replaceState(null, "");
  if (!window.crossOriginIsolated) {
    if (attempted || !navigator.serviceWorker) {
      unavailable("This browser can’t isolate the game. Open it directly over HTTPS in a browser with service workers enabled.");
      return;
    }
    const timeout = new Promise((_, reject) => {
      setTimeout(() => reject(new Error("Game worker timed out")), 15000);
    });
    await Promise.race([controlPage(), timeout]);
    history.replaceState({ wyramIsolation: true }, "");
    location.reload();
    return;
  }
  if (!window.SharedArrayBuffer) {
    unavailable("This browser can’t share memory with the game’s workers. Try a current desktop browser.");
    return;
  }
  try {
    revision = await readRevision();
  } catch (error) {
    unavailable("Wyram couldn’t load the game version. Check your connection and try again.", error);
    return;
  }
  status.textContent = "";
  play.hidden = false;
}

prepare().catch(error => unavailable("The browser couldn’t isolate the game. Allow service workers and try again.", error));

play.addEventListener("click", async () => {
  play.hidden = true;
  canvas.hidden = false;
  status.classList.add("loading");
  status.textContent = "Loading Wyram…";
  let client;
  let engine;
  let stopped = false;
  const settled = afterVisible(240_000, () => fail("Starting the world took too long."));

  // Every ending comes through here once. Both sides hold workers, and the
  // client also holds its frame loop and WebGPU device.
  function stop() {
    if (stopped) return;
    stopped = true;
    settled();
    engine?.stop();
    client?.stop();
    if (document.pointerLockElement === canvas) document.exitPointerLock();
    canvas.hidden = true;
  }

  function fail(error) {
    if (stopped) return;
    stop();
    const message = explain(error, landing.hidden);
    landing.hidden = false;
    unavailable(message, error);
    retry.focus();
  }

  function updated() {
    stop();
    unavailable("Wyram was updated. Reload to play the new version.");
    retry.textContent = "Reload";
    retry.focus();
  }

  // The client calls this after its first frame of the world. Every game file
  // has loaded by then, and from here on play needs no network.
  async function ready() {
    if (stopped) return;
    let current;
    try {
      // Loading can take minutes. A deployment since the click would have
      // mixed files from two versions.
      current = await readRevision();
    } catch (error) {
      fail(error);
      return;
    }
    if (stopped) return;
    if (current !== revision) {
      updated();
      return;
    }
    settled();
    landing.hidden = true;
    canvas.inert = false;
    canvas.focus({ preventScroll: true });
  }

  // A page restored from the back/forward cache must not revive an old world.
  window.addEventListener("pagehide", stop, { once: true });
  window.addEventListener("pageshow", event => {
    if (event.persisted) location.reload();
  });

  try {
    // The visitor might have left the landing page open across a deployment.
    if (await readRevision() !== revision) {
      updated();
      return;
    }
    const [module, { openEngine }] = await Promise.all([
      import("./client/client.js"),
      import("./engine/engine.js"),
    ]);
    await module.default();
    if (stopped) return;
    client = module;
    status.textContent = "Generating a new world…";

    // Both endpoints can speak during startup. The engine keeps what the
    // client sends until it can read, and the client takes packets as soon
    // as start returns. No worker message can arrive between the two calls.
    engine = openEngine(bytes => client.receive(bytes), fail);
    if (stopped) return;
    client.start(canvas, engine.send, fail, ready);
    await engine.ready;
  } catch (error) {
    fail(error);
  }
}, { once: true });
