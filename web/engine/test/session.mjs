// Run inside a real, isolated browser page served alongside the static distribution.
export async function checkSession() {
  const { startEngine } = await import("./engine/engine.js");
  const decoder = new TextDecoder();
  const encoder = new TextEncoder();
  const failed = Promise.withResolvers();
  const startup = Promise.withResolvers();
  const edited = Promise.withResolvers();
  const moved = Promise.withResolvers();
  let phase = "startup";
  const timeout = setTimeout(() => failed.reject(new Error("Timeout during " + phase)), 120_000);
  let engine;
  let player;
  let stone;
  let sky = false;
  let terrain = false;
  let distant = false;

  function packetReceived(bytes) {
    if (!(bytes instanceof Uint8Array)) throw new Error("Expected a packet of bytes");
    const header = decoder.decode(bytes.subarray(0, 4));
    if (header === "WYC2" || header === "WYD1") {
      const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
      const count = view.getUint16(4);
      if (!count || count > 16) throw new Error("Invalid terrain batch");
      if (header === "WYC2") terrain = true;
      if (header === "WYD1" && view.getUint32(15) > 0) distant = true;
    } else {
      const packet = JSON.parse(decoder.decode(bytes));
      if (packet.type === "hello") {
        player = packet.characters.find(character => character.id === "player");
        stone = packet.blocks["wyram:stone"];
        if (!player || !packet.blocks["wyram:grass"] || !stone) {
          throw new Error("Missing dwarf or official blocks");
        }
      }
      if (packet.type === "sky") sky = true;
      // A high empty cell beside the player in the official seed 2026 world.
      if (packet.type === "chunk" && packet.key.join() === "42,0,42" && packet.revision > 0) {
        const data = atob(packet.data);
        const index = 2 * (2 + 16 * 0 + 256 * 15);
        const block = data.charCodeAt(index) + 256 * data.charCodeAt(index + 1);
        if (block === stone) edited.resolve(packet.revision);
      }
      if (packet.type === "character_states") {
        const current = packet.characters.find(character => character.id === "player");
        if (current.input_sequence > 0 && Math.hypot(current.x - player.x, current.z - player.z) > 0.1) {
          moved.resolve(current);
        }
      }
    }
    if (player && sky && terrain && distant) startup.resolve();
  }

  async function play() {
    engine = await startEngine(packetReceived, failed.reject);
    const send = packet => engine.send(encoder.encode(JSON.stringify(packet)));
    send({ type: "capabilities", chunk_protocol: 2, forget_protocol: 1, distant_protocol: 1 });
    await startup.promise;
    phase = "placing stone";
    send({ type: "edit", x: 674, y: 15, z: 672, id: stone });
    const revision = await edited.promise;
    phase = "walking";
    let sequence = 0;
    const input = setInterval(() => send({
      type: "input", epoch: player.epoch, sequence: ++sequence,
      forward: 1, right: 0, yaw: 0, pitch: 0, jump: false, running: false,
    }), 50);
    try {
      const current = await Promise.race([moved.promise, failed.promise]);
      return { spawn: player.feet, moved: current.feet, revision };
    } finally {
      clearInterval(input);
    }
  }

  try {
    return await Promise.race([play(), failed.promise]);
  } finally {
    clearTimeout(timeout);
    engine?.stop();
  }
}
