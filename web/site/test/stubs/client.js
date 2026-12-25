// Stands in for the wasm-bindgen client module (web/client). It records what
// the page asks of it and lets the test play the client's part.
const test = (window.wyramTest ??= {});
test.log ??= [];

export default function init() {
  test.log.push("client init");
  return new Promise(resolve => {
    test.finishInit = resolve;
    if (!test.holdInit) resolve();
  });
}

export function start(canvas, onPacket, onError, onReady) {
  test.log.push("client start");
  test.client = { onPacket, onError, onReady };
}

export function receive(bytes) {
  test.log.push("client receive " + Array.from(bytes));
}

export function stop() {
  test.log.push("client stop");
}
