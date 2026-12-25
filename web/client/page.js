// Listeners belong to the page's single session. Losing the tab does not
// necessarily blur the canvas, and Escape can be consumed by the browser.
export function watch(canvas, pointer, blur) {
    const locked = () => document.pointerLockElement === canvas;
    document.addEventListener("pointerlockchange", () => pointer(locked()));
    document.addEventListener("pointerlockerror", () => pointer(false));
    window.addEventListener("blur", blur);
    document.addEventListener("visibilitychange", () => {
        if (document.hidden) blur();
    });
    canvas.addEventListener("pointerdown", () => canvas.focus({ preventScroll: true }));
    canvas.addEventListener("contextmenu", event => event.preventDefault());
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
