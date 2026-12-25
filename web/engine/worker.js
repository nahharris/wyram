import { Popcorn } from "./index.mjs";
import initCore, { invoke } from "../core/core.js";
import { Window } from "./window.js";

// This worker owns both the Rust instance (including its generator handles) and the
// Popcorn JS callbacks. The VM runs in Popcorn's nested workers. No Wasm on the UI thread.
let vm;
const page = new Window();

function fail(reason) {
  self.postMessage({ error: String(reason) });
}

self.invoke = (operation, args) => {
  try {
    return invoke(operation, args);
  } catch (error) {
    // wasm-bindgen can throw strings. Popcorn requires Error instances.
    const reason = new Error(operation + ": " + error);
    fail(reason);
    throw reason;
  }
};

// The single ClientPort waits only when the page owes answers for a full window of
// packets. A slow or backgrounded page must not accumulate an unlimited stream.
self.output = packet => {
  const bytes = packet.subarray(1);
  // The buffer leaves with the message and is empty here afterwards.
  const size = bytes.byteLength;
  self.postMessage(bytes, [bytes.buffer]);
  return page.sent(size);
};

self.onmessage = ({ data }) => {
  if (typeof data === "number") {
    try {
      page.answered(data);
    } catch (error) {
      fail(error);
    }
  } else {
    vm.send("Elixir.Wyram.Engine.ClientPort", data).catch(fail);
  }
};

try {
  await initCore();
  vm = await Popcorn.init({
    beam: {
      otpAssetsRoot: new URL("./otp/", import.meta.url).href,
      env: { WYRAM_NEAR_VIEW_RADIUS: "4", WYRAM_DISTANT_RINGS: "3" },
    },
    // Popcorn confirms a delivered packet on this thread, which one Rust call can
    // occupy for as long as Wyram.Web.Core allows it: 60 seconds. Popcorn's own
    // 5 seconds would end a session that the engine itself still waits for.
    timeoutsMs: { boot: 60_000, appStartup: 90_000, send: 60_000 },
    onEvent(event) {
      if (event === "received") self.postMessage(event);
      if (event === "engine_stopped") fail("The Wyram world stopped.");
    },
    onError: event => fail(event.data ?? event.kind),
  });
  self.postMessage("ready");
} catch (error) {
  fail(error);
}
