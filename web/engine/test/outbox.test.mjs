// Run with `node --test web/engine/test/`.
import assert from "node:assert/strict";
import { test } from "node:test";
import { CAPACITY, Outbox, WINDOW } from "../outbox.js";

const encoder = new TextEncoder();
const decoder = new TextDecoder();
const bytes = packet => encoder.encode(JSON.stringify(packet));
const input = (sequence, more = {}) => bytes({ type: "input", sequence, forward: 1, ...more });
const edit = x => bytes({ type: "edit", x, y: 0, z: 0, id: 1 });
const view = near => bytes({ type: "view", near, rings: 3 });

/** An engine that takes packets and acknowledges them only when told to. */
function engine({ ready = true } = {}) {
  const taken = [];
  const outbox = new Outbox(packet => taken.push(JSON.parse(decoder.decode(packet))));
  if (ready) outbox.open();
  let acknowledged = 0;
  return {
    outbox,
    taken,
    /** Acknowledge everything, including what each acknowledgement lets through. */
    resume() {
      while (acknowledged < taken.length) {
        acknowledged++;
        outbox.acknowledged();
      }
    },
  };
}

test("an engine that stops answering never ends play over held movement", () => {
  const { outbox, taken } = engine();
  for (let sequence = 1; sequence <= 10_000; sequence++) {
    assert.equal(outbox.push(input(sequence)), true);
  }
  assert.equal(taken.length, WINDOW);
  assert.deepEqual(taken.map(packet => packet.sequence), Array.from({ length: WINDOW }, (_, i) => i + 1));
});

test("the final key release arrives last once the engine answers again", () => {
  const { outbox, taken, resume } = engine();
  for (let sequence = 1; sequence <= 1000; sequence++) outbox.push(input(sequence));
  outbox.push(input(1001, { forward: 0 }));
  // The player stops sending. Nothing else may be needed to flush the release.
  resume();
  assert.equal(taken.length, WINDOW + 1);
  assert.deepEqual(taken.at(-1), { type: "input", sequence: 1001, forward: 0 });
});

test("edits keep their order and a newer input stays behind the edits before it", () => {
  const { outbox, taken, resume } = engine();
  for (let sequence = 1; sequence <= WINDOW; sequence++) outbox.push(input(sequence));
  outbox.push(edit(1));
  outbox.push(input(100));
  outbox.push(edit(2));
  outbox.push(input(101));
  outbox.push(edit(3));
  resume();
  const waited = taken.slice(WINDOW).map(packet => packet.type === "edit" ? "edit " + packet.x : "input " + packet.sequence);
  assert.deepEqual(waited, ["edit 1", "edit 2", "input 101", "edit 3"]);
});

test("only the newest view distance waits", () => {
  const { outbox, taken, resume } = engine();
  for (let sequence = 1; sequence <= WINDOW; sequence++) outbox.push(input(sequence));
  outbox.push(view(4));
  outbox.push(edit(1));
  outbox.push(view(9));
  resume();
  assert.deepEqual(taken.slice(WINDOW), [
    { type: "edit", x: 1, y: 0, z: 0, id: 1 },
    { type: "view", near: 9, rings: 3 },
  ]);
});

test("a full queue refuses an edit, still takes input and recovers", () => {
  const { outbox, taken, resume } = engine();
  for (let sequence = 1; sequence <= WINDOW; sequence++) outbox.push(input(sequence));
  for (let x = 1; x <= CAPACITY; x++) assert.equal(outbox.push(edit(x)), true);
  assert.equal(outbox.push(edit(CAPACITY + 1)), false);
  assert.equal(outbox.push(bytes({ type: "pass_time", hours: 3 })), false);
  assert.equal(outbox.push(input(500)), true);
  resume();
  assert.equal(outbox.push(edit(CAPACITY + 2)), true);
  resume();
  const edits = taken.filter(packet => packet.type === "edit").map(packet => packet.x);
  assert.deepEqual(edits, [...Array.from({ length: CAPACITY }, (_, i) => i + 1), CAPACITY + 2]);
});

test("everything sent while the engine starts waits in the same bounded queue", () => {
  const { outbox, taken, resume } = engine({ ready: false });
  outbox.push(view(4));
  outbox.push(bytes({ type: "capabilities", chunk_protocol: 2 }));
  // Far more than the page could once hold before the engine was ready.
  for (let sequence = 1; sequence <= 5000; sequence++) assert.equal(outbox.push(input(sequence)), true);
  assert.deepEqual(taken, []);
  outbox.open();
  resume();
  assert.deepEqual(taken.map(packet => packet.type + (packet.sequence ?? "")), ["view", "capabilities", "input5000"]);
});

test("a packet that is not JSON keeps its place and is never replaced", () => {
  const taken = [];
  const outbox = new Outbox(packet => taken.push(decoder.decode(packet)));
  outbox.push(encoder.encode("not JSON"));
  outbox.push(input(1));
  outbox.push(encoder.encode("[1, 2]"));
  outbox.push(input(2));
  outbox.open();
  assert.deepEqual(taken, ["not JSON", "[1, 2]", decoder.decode(input(2))]);
});

test("an acknowledgement for nothing in flight is reported", () => {
  const { outbox } = engine();
  outbox.push(input(1));
  outbox.acknowledged();
  assert.throws(() => outbox.acknowledged(), /acknowledged/);
});

// The same walk as the desktop queue's test, two steps shorter: every order of six inputs, edits, views,
// other wishes and acknowledgements.
test("every order of packets keeps the counted presses, the edits and their order", () => {
  const kinds = 5;
  for (let order = 0; order < kinds ** 6; order++) {
    const taken = [];
    const outbox = new Outbox(packet => taken.push(JSON.parse(decoder.decode(packet))));
    outbox.open();
    // Start with a stalled engine so that every packet below has to wait.
    for (let i = 0; i < WINDOW; i++) outbox.push(bytes({ type: "filler" }));
    let acknowledged = 0;
    let [inputs, edits, views, wishes, jumps] = [0, 0, 0, 0, 0];
    let held = false;
    for (let step = 0; step < 6; step++) {
      const kind = Math.floor(order / kinds ** step) % kinds;
      if (kind === 0) {
        jumps += step + 1;
        held = !held;
        assert.equal(outbox.push(input(++inputs, { jump_request: jumps, hook: held })), true);
      } else if (kind === 1) assert.equal(outbox.push(edit(++edits)), true);
      else if (kind === 2) assert.equal(outbox.push(view(++views)), true);
      else if (kind === 3) assert.equal(outbox.push(bytes({ type: "pass_time", hours: ++wishes })), true);
      else if (acknowledged < taken.length) {
        acknowledged++;
        outbox.acknowledged();
      }
      assert.ok(taken.length - acknowledged <= WINDOW);
    }
    while (acknowledged < taken.length) {
      acknowledged++;
      outbox.acknowledged();
    }

    let last;
    let [placed, seen, passed] = [0, 0, 0];
    for (const packet of taken.slice(WINDOW)) {
      if (packet.type === "input") {
        assert.ok(packet.sequence > (last?.sequence ?? 0));
        last = packet;
      } else if (packet.type === "edit") assert.equal(packet.x, ++placed);
      else if (packet.type === "view") {
        assert.ok(packet.near > seen);
        seen = packet.near;
      } else assert.equal(packet.hours, ++passed);
    }
    if (inputs) assert.deepEqual([last.sequence, last.jump_request, last.hook], [inputs, jumps, held]);
    assert.deepEqual([placed, seen, passed], [edits, views, wishes]);
  }
});
