/* Yonwa service worker — app shell offline + cache des assets statiques.
 * Stratégie :
 * - Navigations : network-first, repli sur la page d'accueil en cache si hors-ligne.
 * - Assets statiques (JS/CSS/images/fonts) : cache-first, mis en cache à la volée.
 * - API / Supabase / auth : network-only, jamais mis en cache.
 */

const VERSION = "yonwa-v2";
const STATIC_CACHE = `${VERSION}-static`;
const PAGES_CACHE = `${VERSION}-pages`;

const PRECACHE = ["/", "/manifest.webmanifest", "/favicon.svg"];

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches
      .open(PAGES_CACHE)
      .then((cache) => cache.addAll(PRECACHE))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) =>
        Promise.all(
          keys
            .filter((k) => k.startsWith("yonwa-") && k !== STATIC_CACHE && k !== PAGES_CACHE)
            .map((k) => caches.delete(k)),
        ),
      )
      .then(() => self.clients.claim()),
  );
});

function isApiRequest(url) {
  return (
    url.pathname.startsWith("/api/") ||
    url.pathname.startsWith("/auth/")
  );
}

function isSupabaseRequest(url) {
  const host = url.hostname;
  return host.includes("supabase.co") || host.includes("supabase.in");
}

self.addEventListener("fetch", (event) => {
  const { request } = event;
  if (request.method !== "GET") return;
  const url = new URL(request.url);

  // Seules les requêtes same-origin sont mises en cache.
  if (url.origin !== self.location.origin) {
    if (isSupabaseRequest(url)) return; // network-only
    return;
  }
  if (isApiRequest(url)) return; // network-only

  // Navigations : network-first + repli offline sur "/".
  if (request.mode === "navigate") {
    event.respondWith(
      fetch(request)
        .then((response) => {
          const copy = response.clone();
          caches.open(PAGES_CACHE).then((cache) => cache.put("/", copy));
          return response;
        })
        .catch(() => caches.match("/")),
    );
    return;
  }

  // Assets statiques : cache-first.
  if (
    url.pathname.startsWith("/assets/") ||
    url.pathname.startsWith("/icons/") ||
    url.pathname.startsWith("/font/") ||
    /\.(js|css|png|jpg|jpeg|webp|svg|ico|ttf|otf|woff|woff2)$/i.test(url.pathname)
  ) {
    event.respondWith(
      caches.match(request).then(
        (cached) =>
          cached ??
          fetch(request).then((response) => {
            if (response.ok) {
              const copy = response.clone();
              caches.open(STATIC_CACHE).then((cache) => cache.put(request, copy));
            }
            return response;
          }),
      ),
    );
  }
});
