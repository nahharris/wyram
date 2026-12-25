// Listeners belong to the page's single session. Losing the tab does not
// necessarily blur the canvas, and Escape can be consumed by the browser.
let session;

export function watch(canvas, pointer, blur) {
    session = new AbortController();
    const options = { signal: session.signal };
    const locked = () => document.pointerLockElement === canvas;
    document.addEventListener("pointerlockchange", () => pointer(locked()), options);
    document.addEventListener("pointerlockerror", () => pointer(false), options);
    window.addEventListener("blur", blur, options);
    document.addEventListener("visibilitychange", () => {
        if (document.hidden) blur();
    }, options);
    canvas.addEventListener("pointerdown", () => canvas.focus({ preventScroll: true }), options);
    canvas.addEventListener("contextmenu", event => event.preventDefault(), options);
}

// The session ended. Its callbacks must not reach a client that has stopped.
export function unwatch() {
    session?.abort();
}

// A hidden page gets no animation frames to admit packets in.
export function hidden() {
    return document.hidden;
}

export function capture(canvas, on) {
    if (on) {
        // Browsers report a denied lock through pointerlockerror, and some
        // also reject a promise (for example, immediately after Escape).
        canvas.requestPointerLock()?.catch(() => {});
    } else if (document.pointerLockElement === canvas) {
        document.exitPointerLock();
    }
}
