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
  let engine;
  let stopped = false;
  const deadline = setTimeout(() => fail("Starting the world took too long."), 240_000);

  function stop() {
    stopped = true;
    clearTimeout(deadline);
    engine?.stop();
    if (document.pointerLockElement === canvas) document.exitPointerLock();
    canvas.hidden = true;
  }

  function fail(error) {
    if (stopped) return;
    stop();
    let message = "Wyram couldn’t load. Check your connection and try again.";
    if (landing.hidden) message = "The game stopped. Try again to start a new world.";
    else if (/WebGPU|graphics adapter/i.test(String(error))) {
      message = "Wyram couldn’t start WebGPU. Check graphics acceleration or try another desktop browser.";
    } else if (/timed out|too long/i.test(String(error))) {
      message = "Starting the world took too long. Try again or play on Windows.";
    }
    landing.hidden = false;
    unavailable(message, error);
    retry.focus();
  }

  function ready() {
    if (stopped) return;
    clearTimeout(deadline);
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
      stop();
      unavailable("Wyram was updated. Reload to play the new version.");
      retry.textContent = "Reload";
      retry.focus();
      return;
    }
    const [client, { startEngine }] = await Promise.all([
      import("./client/client.js"),
      import("./engine/engine.js"),
    ]);
    await client.default();
    if (stopped) return;
    status.textContent = "Generating a new world…";

    // Both endpoints can speak during startup. Keep one FIFO until both
    // have returned, including any replies produced while draining it.
    let pending = [];
    let queuedBytes = 0;
    function dispatch(deliver, bytes) {
      if (stopped) return;
      if (pending) {
        queuedBytes += bytes.byteLength;
        if (pending.length >= 1024 || queuedBytes > 32 * 1024 * 1024) {
          fail("Too many packets while starting Wyram.");
          return;
        }
        pending.push([deliver, bytes.slice()]);
      } else {
        try {
          deliver(bytes);
        } catch (error) {
          fail(error);
        }
      }
    }

    const send = bytes => engine.send(bytes);
    client.start(canvas, bytes => dispatch(send, bytes), fail, ready);
    if (stopped) return;
    engine = await startEngine(bytes => dispatch(client.receive, bytes), fail);
    if (stopped) {
      engine.stop();
      return;
    }
    for (const [deliver, bytes] of pending) {
      if (stopped) return;
      deliver(bytes);
    }
    pending = null;
  } catch (error) {
    fail(error);
  }
}, { once: true });
