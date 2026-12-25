/** Start one fresh world. Packet callbacks can run before the promise resolves. */
export async function startEngine(onPacket, onError) {
  return new Promise((resolve, reject) => {
    let worker;
    let stopped = false;
    let pending = 0;
    const timer = setTimeout(() => fail(new Error("Wyram startup timed out")), 180_000);

    function stop() {
      stopped = true;
      clearTimeout(timer);
      worker?.terminate();
    }

    function fail(error) {
      if (stopped) return;
      stop();
      reject(error);
      onError(error);
    }

    function send(bytes) {
      if (stopped) return;
      if (pending >= 128) return fail(new Error("Wyram is no longer consuming input"));
      pending++;
      // Clone only the visible bytes. The caller may reuse its Wasm memory immediately.
      const copy = new Uint8Array(bytes);
      worker.postMessage(copy, [copy.buffer]);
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
        if (data === "ready") {
          clearTimeout(timer);
          resolve({ send, stop });
        } else if (data === "received") {
          pending--;
        } else if (data instanceof Uint8Array) {
          try {
            onPacket(data);
            worker.postMessage("consumed");
          } catch (error) {
            fail(error);
          }
        } else {
          fail(new Error(data.error));
        }
      };
    } catch (error) {
      fail(error);
    }
  });
}
