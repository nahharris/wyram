import { Outbox } from "./outbox.js";

/**
 * Runs `expired` once the page has been visible for `limit` milliseconds in
 * all, as the page's own startup clock does (web/site/play.js). A browser can
 * leave a hidden page little processor time, and nobody is waiting for it.
 * Without a document, all time counts. Returns what cancels the wait.
 */
function afterVisible(limit, expired) {
  const page = globalThis.document;
  let left = limit;
  let shown;
  let timer;
  function update() {
    clearTimeout(timer);
    if (shown !== undefined) left -= performance.now() - shown;
    shown = page?.hidden ? undefined : performance.now();
    if (shown !== undefined) timer = setTimeout(expired, Math.max(left, 0));
  }
  page?.addEventListener("visibilitychange", update);
  update();
  return () => {
    clearTimeout(timer);
    page?.removeEventListener("visibilitychange", update);
  };
}

/**
 * Start one fresh world. `send` and `stop` work at once: packets wait in order
 * until the engine can read them. `ready` settles when startup ends. Packet
 * callbacks can run before then. `onError` runs at most once, for any failure.
 *
 * The engine sends on while `onPacket` has returned for all but a few packets
 * (window.js). A receiver that is behind returns a promise instead, and the
 * engine counts the packet as taken when the promise resolves. It waits
 * meanwhile, which costs the player nothing but time. A rejection ends the
 * session.
 */
export function openEngine(onPacket, onError) {
  let worker;
  let stopped = false;
  let settle;
  const ready = new Promise((resolve, reject) => { settle = { resolve, reject }; });
  // The caller hears every failure through onError, with or without awaiting this.
  ready.catch(() => {});
  const started = afterVisible(180_000, () => fail(new Error("Wyram startup timed out")));
  const outbox = new Outbox(bytes => worker.postMessage(bytes, [bytes.buffer]));

  function stop() {
    if (stopped) return;
    stopped = true;
    started();
    worker?.terminate();
    settle.reject(new Error("Wyram was stopped"));
  }

  function fail(error) {
    if (stopped) return;
    settle.reject(error);
    stop();
    onError(error);
  }

  function send(bytes) {
    if (stopped) return;
    // Copy only the visible bytes. The caller may reuse its Wasm memory immediately.
    // Movement never fills the queue. Losing an edit silently would change play.
    if (!outbox.push(new Uint8Array(bytes))) fail(new Error("Wyram is no longer reading edits"));
  }

  try {
    if (!self.crossOriginIsolated || typeof SharedArrayBuffer === "undefined") {
      throw new Error("Wyram requires an isolated page with shared WebAssembly memory");
    }
    worker = new Worker(new URL("./worker.js", import.meta.url), { type: "module" });
    worker.onerror = event => fail(new Error(event.message || "Wyram worker failed to load"));
    worker.onmessageerror = () => fail(new Error("Unreadable Wyram worker message"));
    worker.onmessage = ({ data }) => {
      if (stopped) return;
      try {
        if (data === "ready") {
          started();
          outbox.open();
          settle.resolve();
        } else if (data === "received") {
          outbox.acknowledged();
        } else if (data instanceof Uint8Array) {
          // Read the size first. The receiver may keep or move the bytes.
          const size = data.byteLength;
          const answer = () => { if (!stopped) worker.postMessage(size); };
          const behind = onPacket(data);
          if (typeof behind?.then === "function") behind.then(answer, fail);
          else answer();
        } else {
          fail(new Error(data.error));
        }
      } catch (error) {
        fail(error);
      }
    };
  } catch (error) {
    fail(error);
  }
  return { send, stop, ready };
}

/** As openEngine, for callers that only send once the engine is ready. Rejects if startup fails. */
export async function startEngine(onPacket, onError) {
  const engine = openEngine(onPacket, onError);
  await engine.ready;
  return engine;
}
