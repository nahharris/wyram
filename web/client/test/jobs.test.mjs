// The page side of the rendering workers, against a browser that refuses one.
// Run with `node --test "web/client/test/*.test.mjs"`.
import assert from "node:assert/strict";
import { afterEach, test } from "node:test";

const workers = [];
let refuse = () => {};
class FakeWorker {
  posted = [];
  terminated = 0;
  constructor(url, options) {
    this.name = options.name;
    refuse("construct", this.name);
    workers.push(this);
  }
  postMessage(data) {
    refuse("post", this.name);
    this.posted.push(data);
  }
  terminate() {
    this.terminated++;
  }
}
globalThis.Worker = FakeWorker;
const { launch } = await import("../jobs.js");

const catalog = Uint8Array.of(1, 2, 3);
const pipelines = ["mesh", "glow", "tile"];
const start = () => launch("module", catalog, pipelines, () => {});

afterEach(() => {
  workers.length = 0;
  refuse = () => {};
});

test("all three pipelines start in order, each with the catalog", () => {
  const started = start();
  assert.equal(started.length, 3);
  assert.deepEqual(workers.map(worker => worker.name), ["Wyram mesh", "Wyram glow", "Wyram tile"]);
  assert.deepEqual(workers.map(worker => worker.posted), pipelines.map(pipeline => [{ module: "module", catalog, pipeline }]));
  assert.deepEqual(workers.map(worker => worker.terminated), [0, 0, 0]);
  assert.equal(started[2].initialized(), false);
});

test("a browser that refuses a later worker keeps none of the earlier ones", () => {
  for (const failing of ["glow", "tile"]) {
    refuse = (step, name) => {
      if (step === "construct" && name === "Wyram " + failing) throw new Error("No more workers");
    };
    assert.throws(start, /No more workers/);
    assert.equal(workers.length, pipelines.indexOf(failing));
    assert.deepEqual(workers.map(worker => worker.terminated), workers.map(() => 1), failing);
    workers.length = 0;
  }
});

test("a worker that cannot take its catalog ends with the ones before it", () => {
  for (const failing of pipelines) {
    refuse = (step, name) => {
      if (step === "post" && name === "Wyram " + failing) throw new Error("Could not clone the module");
    };
    assert.throws(start, /clone/);
    // The refused worker exists too, and nobody else holds it.
    assert.equal(workers.length, pipelines.indexOf(failing) + 1);
    assert.deepEqual(workers.map(worker => worker.terminated), workers.map(() => 1), failing);
    workers.length = 0;
  }
});
