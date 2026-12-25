// The page side of the engine boundary, against a worker that speaks worker.js's protocol:
// "ready", "received" per packet read, Uint8Array packets and { error }.
import assert from "node:assert/strict";
import { afterEach, mock, test } from "node:test";

const workers = [];
class FakeWorker {
  posted = [];
  terminated = 0;
  constructor() {
    workers.push(this);
  }
  postMessage(data) {
    if (!this.terminated) this.posted.push(data);
  }
  terminate() {
    this.terminated++;
  }
  /** What worker.js would post to the page. */
  say(data) {
    this.onmessage({ data });
  }
  packets() {
    return this.posted.filter(data => data instanceof Uint8Array).map(data => JSON.parse(decoder.decode(data)));
  }
}
globalThis.self = globalThis;
globalThis.crossOriginIsolated = true;
globalThis.Worker = FakeWorker;
const { openEngine, startEngine } = await import("../engine.js");

const encoder = new TextEncoder();
const decoder = new TextDecoder();
const bytes = packet => encoder.encode(JSON.stringify(packet));
const input = sequence => bytes({ type: "input", sequence });
const edit = x => bytes({ type: "edit", x });

const engines = [];
function open() {
  const errors = [];
  const received = [];
  const engine = openEngine(packet => received.push(packet), error => errors.push(error));
  engines.push(engine);
  return { engine, errors, received, worker: workers.at(-1) };
}

// A running engine keeps its startup timer, which would hold the test process open.
afterEach(() => {
  for (const engine of engines.splice(0)) engine.stop();
  workers.length = 0;
});

test("packets sent before the engine is ready reach it afterwards, in order", async () => {
  const { engine, errors, worker } = open();
  engine.send(bytes({ type: "view", near: 4 }));
  engine.send(bytes({ type: "capabilities" }));
  for (let sequence = 1; sequence <= 2000; sequence++) engine.send(input(sequence));
  assert.deepEqual(worker.posted, []);
  worker.say("ready");
  await engine.ready;
  assert.deepEqual(worker.packets(), [{ type: "view", near: 4 }, { type: "capabilities" }, { type: "input", sequence: 2000 }]);
  assert.deepEqual(errors, []);
});

test("a stalled engine keeps the session through sustained movement and then gets the final input", () => {
  const { engine, errors, worker } = open();
  worker.say("ready");
  engine.send(edit(1));
  for (let sequence = 1; sequence <= 20_000; sequence++) engine.send(input(sequence));
  engine.send(edit(2));
  engine.send(input(20_001));
  assert.equal(worker.packets().length, 16);
  assert.equal(worker.terminated, 0);
  // The player lets go and sends nothing more. The engine comes back.
  for (let read = 0; read < worker.packets().length; read++) worker.say("received");
  const packets = worker.packets();
  assert.deepEqual(packets.slice(16), [{ type: "edit", x: 2 }, { type: "input", sequence: 20_001 }]);
  assert.deepEqual(errors, []);
});

test("the caller may reuse its buffer as soon as send returns", () => {
  const { engine, worker } = open();
  const buffer = input(7);
  engine.send(buffer);
  buffer.fill(0);
  worker.say("ready");
  assert.deepEqual(worker.packets(), [{ type: "input", sequence: 7 }]);
});

test("too many unread edits end the session once, with the reason", async () => {
  const { engine, errors, worker } = open();
  worker.say("ready");
  for (let x = 0; x < 16 + 128; x++) engine.send(edit(x));
  assert.deepEqual(errors, []);
  engine.send(edit(999));
  engine.send(edit(1000));
  assert.equal(errors.length, 1);
  assert.match(errors[0].message, /edits/);
  assert.equal(worker.terminated, 1);
});

test("an acknowledgement for nothing sent ends the session", () => {
  const { errors, worker } = open();
  worker.say("ready");
  worker.say("received");
  assert.equal(errors.length, 1);
  assert.equal(worker.terminated, 1);
});

test("a world packet reaches the page and is answered at once with its size, for the engine's own window", () => {
  const { received, worker } = open();
  const packet = Uint8Array.of(1, 2, 3);
  worker.say(packet);
  assert.deepEqual(received, [packet]);
  assert.deepEqual(worker.posted, [3]);
  worker.say(new Uint8Array(0));
  assert.deepEqual(worker.posted, [3, 0]);
});

/** A receiver that takes packets and lets the engine wait for as long as the test says. */
function slowPage() {
  const errors = [];
  const received = [];
  let wait;
  const engine = openEngine(packet => {
    received.push(packet);
    return wait?.promise;
  }, error => errors.push(error));
  engines.push(engine);
  return {
    engine, errors, received, worker: workers.at(-1),
    fallBehind() { wait = Promise.withResolvers(); },
    catchUp() { wait.resolve(); wait = undefined; },
    fail(error) { wait.reject(error); },
  };
}
const turn = () => new Promise(resolve => setImmediate(resolve));

test("a page that falls behind answers for nothing, and for every packet once it has caught up", async () => {
  const page = slowPage();
  page.worker.say(Uint8Array.of(1));
  page.fallBehind();
  // The engine's window lets 16 packets through before it waits for an answer.
  for (let size = 2; size <= 17; size++) page.worker.say(new Uint8Array(size));
  await turn();
  assert.equal(page.received.length, 17);
  assert.deepEqual(page.worker.posted, [1]);
  page.catchUp();
  await turn();
  assert.deepEqual(page.worker.posted, [1, ...Array.from({ length: 16 }, (_, i) => i + 2)]);
  // From here on the page keeps up again.
  page.worker.say(new Uint8Array(40));
  assert.equal(page.worker.posted.at(-1), 40);
  assert.deepEqual(page.errors, []);
});

test("returning one packet's credit leaves the next packet outstanding", async () => {
  const first = Promise.withResolvers();
  const second = Promise.withResolvers();
  const engine = openEngine(packet => packet.length === 1 ? first.promise : second.promise, assert.fail);
  engines.push(engine);
  const worker = workers.at(-1);
  worker.say(Uint8Array.of(1));
  worker.say(Uint8Array.of(2, 3));
  first.resolve();
  await turn();
  assert.deepEqual(worker.posted, [1]);
  second.resolve();
  await turn();
  assert.deepEqual(worker.posted, [1, 2]);
});

test("a page that stops while the engine waits for it answers for nothing later", async () => {
  const page = slowPage();
  page.fallBehind();
  page.worker.say(Uint8Array.of(1));
  page.engine.stop();
  page.catchUp();
  await turn();
  assert.deepEqual(page.worker.posted, []);
  assert.deepEqual(page.errors, []);
});

test("a receiver that fails while the engine waits ends the session once", async () => {
  const page = slowPage();
  page.fallBehind();
  page.worker.say(Uint8Array.of(1));
  page.worker.say(Uint8Array.of(2));
  page.fail(new Error("The browser client stopped."));
  await turn();
  assert.deepEqual(page.errors.map(error => error.message), ["The browser client stopped."]);
  assert.equal(page.worker.terminated, 1);
  assert.deepEqual(page.worker.posted, []);
});

test("stopping twice, or before the engine is ready, terminates one worker and delivers nothing later", async () => {
  const { engine, errors, received, worker } = open();
  engine.stop();
  engine.stop();
  assert.equal(worker.terminated, 1);
  worker.say("ready");
  worker.say(Uint8Array.of(1));
  worker.say({ error: "late" });
  engine.send(input(1));
  assert.deepEqual([worker.posted, received, errors], [[], [], []]);
  await assert.rejects(engine.ready, /stopped/);
});

test("an engine error rejects startup and reports once", async () => {
  const { engine, errors, worker } = open();
  worker.say({ error: "The Wyram world stopped." });
  worker.say({ error: "again" });
  await assert.rejects(engine.ready, /world stopped/);
  assert.deepEqual(errors.map(error => error.message), ["The Wyram world stopped."]);
  assert.equal(worker.terminated, 1);
});

test("startEngine still resolves once ready and rejects on a startup failure", async () => {
  const errors = [];
  const starting = startEngine(() => {}, error => errors.push(error));
  workers.at(-1).say("ready");
  const engine = await starting;
  engines.push(engine);
  engine.send(input(1));
  assert.deepEqual(workers.at(-1).packets(), [{ type: "input", sequence: 1 }]);

  const failing = startEngine(() => {}, error => errors.push(error));
  workers.at(-1).onerror({ message: "404" });
  await assert.rejects(failing, /404/);
  assert.equal(errors.length, 1);
});

test("an engine that never becomes ready times out and is terminated", async () => {
  mock.timers.enable({ apis: ["setTimeout"] });
  try {
    const { engine, errors, worker } = open();
    mock.timers.tick(179_999);
    assert.equal(worker.terminated, 0);
    mock.timers.tick(1);
    assert.equal(worker.terminated, 1);
    assert.match(errors[0].message, /timed out/);
    await assert.rejects(engine.ready, /timed out/);
  } finally {
    mock.timers.reset();
  }
});

/** The page's document, as far as the engine looks at it. */
class FakePage extends EventTarget {
  hidden = false;
  listening = 0;
  addEventListener(...listener) {
    this.listening++;
    super.addEventListener(...listener);
  }
  removeEventListener(...listener) {
    this.listening--;
    super.removeEventListener(...listener);
  }
  show(visible) {
    this.hidden = !visible;
    this.dispatchEvent(new Event("visibilitychange"));
  }
}

/** Runs `body` with a page and a clock that only `pass` moves. */
async function withPage(body) {
  let now = 0;
  mock.timers.enable({ apis: ["setTimeout"] });
  mock.method(performance, "now", () => now);
  const page = (globalThis.document = new FakePage());
  try {
    await body(page, milliseconds => {
      now += milliseconds;
      mock.timers.tick(milliseconds);
    });
  } finally {
    delete globalThis.document;
    mock.restoreAll();
    mock.timers.reset();
  }
}

test("startup time passes only while the page is visible, and what is left still ends a stalled engine", () =>
  withPage(async (page, pass) => {
    const { engine, errors, worker } = open();
    pass(100_000);
    page.show(false);
    pass(3_600_000);
    assert.equal(worker.terminated, 0);
    page.show(true);
    pass(79_999);
    assert.deepEqual([worker.terminated, errors.length], [0, 0]);
    pass(1);
    assert.equal(worker.terminated, 1);
    assert.match(errors[0].message, /timed out/);
    await assert.rejects(engine.ready, /timed out/);
    assert.equal(page.listening, 0);
  }));

test("an engine opened on a hidden page starts its startup time when the page shows", () =>
  withPage(async (page, pass) => {
    page.hidden = true;
    const { errors, worker } = open();
    pass(3_600_000);
    page.show(true);
    pass(179_999);
    assert.deepEqual([worker.terminated, errors.length], [0, 0]);
    pass(1);
    assert.equal(errors.length, 1);
  }));

test("a ready or stopped engine no longer watches the page", () =>
  withPage(async (page, pass) => {
    const ready = open();
    assert.equal(page.listening, 1);
    ready.worker.say("ready");
    assert.equal(page.listening, 0);
    const stopped = open();
    stopped.engine.stop();
    assert.equal(page.listening, 0);
    page.show(false);
    page.show(true);
    pass(3_600_000);
    assert.deepEqual([ready.errors, stopped.errors, ready.worker.terminated], [[], [], 0]);
  }));

test("a page without isolation fails without starting a worker", async () => {
  globalThis.crossOriginIsolated = false;
  try {
    const { engine, errors } = open();
    assert.equal(workers.length, 0);
    assert.match(errors[0].message, /isolated/);
    await assert.rejects(engine.ready, /isolated/);
    engine.send(input(1));
    engine.stop();
  } finally {
    globalThis.crossOriginIsolated = true;
  }
});
