// Stands in for web/engine/engine.js, whose own behaviour web/engine/test covers.
const test = (window.wyramTest ??= {});
test.log ??= [];

export function openEngine(onPacket, onError) {
  test.log.push("engine open");
  let settle;
  const ready = new Promise((resolve, reject) => { settle = { resolve, reject }; });
  ready.catch(() => {});
  let stopped = false;
  test.engine = {
    onPacket,
    ready: settle.resolve,
    fail(reason) {
      const error = new Error(reason);
      settle.reject(error);
      onError(error);
    },
  };
  return {
    ready,
    send: bytes => test.log.push("engine send " + Array.from(bytes)),
    stop() {
      if (!stopped) test.log.push("engine stop");
      stopped = true;
      settle.reject(new Error("Wyram was stopped"));
    },
  };
}
