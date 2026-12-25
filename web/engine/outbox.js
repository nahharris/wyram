// The page's packets on their way to the engine. Like the desktop client's
// queue (native/crates/wyram_client/src/queue.rs), a waiting input or view
// gives way to a newer one. Every input carries the counted presses and the
// keys still held, so a slow engine costs nothing but intermediate motion.

/** Packets the engine may hold before it acknowledges one. */
export const WINDOW = 16;
/** Waiting packets that nothing replaces, such as edits. The desktop limit. */
export const CAPACITY = 128;

const decoder = new TextDecoder();
const replaceable = new Set(["input", "view"]);

function kind(bytes) {
  try {
    const type = JSON.parse(decoder.decode(bytes))?.type;
    return replaceable.has(type) ? type : null;
  } catch {
    return null;
  }
}

export class Outbox {
  #post;
  #waiting = [];
  #ordered = 0;
  #inFlight = 0;
  #open = false;

  /** `post` takes ownership of each `Uint8Array` in the order the engine must read them. */
  constructor(post) {
    this.#post = post;
  }

  /** The engine can take packets from now on. Until then everything waits. */
  open() {
    this.#open = true;
    this.#flush();
  }

  /** False if the engine has left too many edits waiting. The packet is then lost. */
  push(bytes) {
    // In ordinary play the engine keeps up and nothing needs a second look.
    if (this.#open && this.#inFlight < WINDOW && !this.#waiting.length) {
      this.#inFlight++;
      this.#post(bytes);
      return true;
    }
    const type = kind(bytes);
    if (type) {
      const older = this.#waiting.findIndex(packet => packet.type === type);
      if (older >= 0) this.#waiting.splice(older, 1);
    } else if (this.#ordered === CAPACITY) {
      return false;
    } else {
      this.#ordered++;
    }
    this.#waiting.push({ type, bytes });
    return true;
  }

  /** The engine read the oldest packet in flight. */
  acknowledged() {
    if (!this.#inFlight) throw new Error("The engine acknowledged a packet it was never sent");
    this.#inFlight--;
    this.#flush();
  }

  #flush() {
    while (this.#open && this.#inFlight < WINDOW && this.#waiting.length) {
      const { type, bytes } = this.#waiting.shift();
      if (!type) this.#ordered--;
      this.#inFlight++;
      this.#post(bytes);
    }
  }
}
