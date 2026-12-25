// GitHub Pages serves the game without isolation headers. Keep the policy
// inside this bundle, including workers that need shared Wasm memory.
self.addEventListener("install", event => event.waitUntil(self.skipWaiting()));
self.addEventListener("activate", event => event.waitUntil(self.clients.claim()));
self.addEventListener("fetch", event => {
  const request = event.request;
  // A controlled page can also request resources elsewhere on the blog.
  if (request.method !== "GET" || !request.url.startsWith(self.registration.scope)) return;
  if (request.cache === "only-if-cached" && request.mode !== "same-origin") return;
  event.respondWith(load(request));
});

async function load(request) {
  // Modules and Wasm have stable names. Revalidate them on each new page
  // instead of keeping a second, independently versioned asset cache.
  const response = await fetch(request, { cache: "no-cache" });
  if (!response.ok || !response.url.startsWith(self.registration.scope)) return response;
  const headers = new Headers(response.headers);
  // Without this Chromium can reuse a previous page's in-memory scripts
  // without firing a fetch event, even on reload after a deployment.
  headers.set("Cache-Control", "no-store");
  if (["document", "worker", "sharedworker"].includes(request.destination)) {
    headers.set("Cross-Origin-Opener-Policy", "same-origin");
    headers.set("Cross-Origin-Embedder-Policy", "require-corp");
  }
  return new Response(response.body, {
    headers, status: response.status, statusText: response.statusText,
  });
}
