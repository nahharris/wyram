// Run with `node --test "web/engine/test/*.test.mjs"`.
import assert from "node:assert/strict";
import { test } from "node:test";
import { BYTES, PACKETS, Window } from "../window.js";

/** Whether the promise that makes the engine wait has settled. */
async function settled(wait) {
  let done = false;
  wait.then(() => { done = true; });
  await new Promise(resolve => setImmediate(resolve));
  return done;
}

test("the engine sends on until the page owes it an answer for 16 packets", async () => {
  const window = new Window();
  for (let sent = 1; sent < PACKETS; sent++) assert.equal(window.sent(100), undefined);
  const wait = window.sent(100);
  assert.equal(await settled(wait), false);
  window.answered(100);
  assert.equal(await settled(wait), true);
  // One packet fills the window again.
  assert.notEqual(window.sent(100), undefined);
});

test("a few large packets make the engine wait as well", async () => {
  const window = new Window();
  const large = BYTES / 2;
  assert.equal(window.sent(large - 1), undefined);
  const wait = window.sent(large + 1);
  assert.equal(await settled(wait), false);
  window.answered(large + 1);
  assert.equal(await settled(wait), true);
  assert.equal(window.sent(1), undefined);
  assert.notEqual(window.sent(large), undefined);
});

test("small packets spend one slot of credit even ahead of a maximum packet", async () => {
  const window = new Window();
  for (let i = 0; i < 8; i++) assert.equal(window.sent(1), undefined);
  const wait = window.sent(4 * 1024 * 1024);
  assert.ok(wait);
  window.answered(1);
  assert.equal(await settled(wait), true);
});

test("the engine keeps waiting while the page owes it too many bytes", async () => {
  const window = new Window();
  for (let sent = 0; sent < 3; sent++) window.sent(BYTES);
  const wait = window.sent(BYTES);
  window.answered(BYTES);
  window.answered(BYTES);
  assert.equal(await settled(wait), false);
  window.answered(BYTES);
  window.answered(BYTES);
  assert.equal(await settled(wait), true);
});

test("an answer for a packet that was never sent is reported", () => {
  const window = new Window();
  assert.throws(() => window.answered(0), /never sent/);
  window.sent(10);
  assert.throws(() => window.answered(11), /never sent/);
  window.answered(10);
  assert.throws(() => window.answered(0), /never sent/);
  for (const answer of ["consumed", -1, 1.5, NaN]) {
    window.sent(10);
    assert.throws(() => window.answered(answer), /never sent/);
  }
});

test("empty packets count toward the 16", () => {
  const window = new Window();
  for (let sent = 1; sent < PACKETS; sent++) assert.equal(window.sent(0), undefined);
  assert.notEqual(window.sent(0), undefined);
});
