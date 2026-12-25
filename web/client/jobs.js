// wasm-bindgen copies this module to snippets/<crate-hash>/jobs.js.
// A worker loads that same release's glue and instantiates the already compiled
// module with private memory. This needs neither a second download nor COOP/COEP.
export class Jobs {
    #worker;
    #results = [];
    #initialized = false;

    constructor(module, catalog, pipeline, error) {
        const worker = new Worker(import.meta.url, { type: "module", name: "Wyram " + pipeline });
        worker.onerror = event => error("Could not run the " + pipeline + " worker. " + event.message);
        worker.onmessage = ({ data }) => {
            if (data === "ready") this.#initialized = true;
            else if (data instanceof Uint8Array) this.#results.push(data);
            else error("Wyram " + pipeline + " failed. " + data);
        };
        try {
            worker.postMessage({ module, catalog, pipeline });
        } catch (reason) {
            // Nobody holds this worker yet. It would outlive the session.
            worker.terminate();
            throw reason;
        }
        this.#worker = worker;
    }

    initialized() {
        return this.#initialized;
    }

    submit(bytes) {
        // The input borrows the renderer's memory for this call only.
        const copy = bytes.slice();
        this.#worker.postMessage(copy, [copy.buffer]);
    }

    pop() {
        return this.#results.shift();
    }

    stop() {
        this.#worker.terminate();
    }
}

// All pipelines or none. A browser can refuse the second or third worker, and
// the ones before it would otherwise run on with nobody to stop them.
export function launch(module, catalog, pipelines, error) {
    const started = [];
    try {
        for (const pipeline of pipelines) started.push(new Jobs(module, catalog, pipeline, error));
    } catch (reason) {
        for (const jobs of started) jobs.stop();
        throw reason;
    }
    return started;
}

if (typeof WorkerGlobalScope !== "undefined" && self instanceof WorkerGlobalScope) {
    async function initialize({ module, catalog, pipeline }) {
        const { default: init, Builder } = await import("../../client.js");
        await init({ module_or_path: module });
        const builder = new Builder(catalog);
        return bytes => builder[pipeline](bytes);
    }

    let build;
    self.onmessage = async ({ data }) => {
        try {
            if (!build) {
                build = initialize(data);
                await build;
                self.postMessage("ready");
            } else {
                const result = (await build)(data);
                self.postMessage(result, [result.buffer]);
            }
        } catch (error) {
            self.postMessage(String(error));
            self.close();
        }
    };
}
