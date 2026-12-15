// Service worker minimal : l'application s'ouvre hors ligne (le dernier résumé sera mis en cache au palier 8).
const CACHE = "domaine-v0";
self.addEventListener("install", e => e.waitUntil(caches.open(CACHE).then(c => c.addAll(["./", "./index.html", "./app.js", "./manifest.webmanifest"]))));
self.addEventListener("fetch", e => {
  if (e.request.method !== "GET" || new URL(e.request.url).pathname.includes("/v2/")) return;
  e.respondWith(caches.match(e.request).then(r => r || fetch(e.request)));
});
