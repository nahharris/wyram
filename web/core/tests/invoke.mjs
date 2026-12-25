// An engine sends one ETF call at a time over an Erlang packet-4 port. The
// module is the one web/build.sh packs, so no test runs an older copy.
import { readFile } from "node:fs/promises";
import init, { invoke } from "../../dist/core/core.js";

await init({ module_or_path: await readFile(new URL("../../dist/core/core_bg.wasm", import.meta.url)) });

let pending = Buffer.alloc(0);
for await (const bytes of process.stdin) {
  pending = Buffer.concat([pending, bytes]);
  while (pending.length >= 4 && pending.length >= 4 + pending.readUInt32BE()) {
    const end = 4 + pending.readUInt32BE();
    const split = pending.indexOf(0, 4);
    const result = invoke(pending.toString("utf8", 4, split), pending.subarray(split + 1, end));
    const size = Buffer.alloc(4);
    size.writeUInt32BE(result.length);
    process.stdout.write(size);
    process.stdout.write(result);
    pending = pending.subarray(end);
  }
}
