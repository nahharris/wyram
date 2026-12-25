// The engine's packets on their way to the page. The page answers for each
// one with its size, at once while it keeps up and later while it is behind
// (web/client/inbox). The single ClientPort waits when the page owes it too
// many answers, so a slow or hidden page cannot pile up the world's stream.

/** Packets the page may owe an answer for before the engine waits. */
export const PACKETS = 16;
/** Credit in bytes. The packet that reaches this mark is still sent. */
export const BYTES = 8 * 1024 * 1024;
// Even the smallest FIFO admission must return useful space (web/client/inbox).
const charge = bytes => Math.max(bytes, BYTES / PACKETS);

export class Window {
  #packets = 0;
  #bytes = 0;
  #credit = 0;
  #wait;

  #full() {
    return this.#packets >= PACKETS || this.#credit >= BYTES;
  }

  /** The engine posted a packet. Returns a promise if it has to wait before the next one. */
  sent(bytes) {
    this.#packets++;
    this.#bytes += bytes;
    this.#credit += charge(bytes);
    if (!this.#full()) return undefined;
    if (!this.#wait) {
      let resume;
      const promise = new Promise(resolve => { resume = resolve; });
      this.#wait = { promise, resume };
    }
    return this.#wait.promise;
  }

  /** The page answered for one packet of this size. */
  answered(bytes) {
    if (!Number.isInteger(bytes) || bytes < 0 || !this.#packets || bytes > this.#bytes) {
      throw new Error("The page answered for a packet it was never sent");
    }
    this.#packets--;
    this.#bytes -= bytes;
    this.#credit -= charge(bytes);
    if (this.#wait && !this.#full()) {
      this.#wait.resume();
      this.#wait = undefined;
    }
  }
}
