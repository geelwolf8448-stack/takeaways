const CACHE_NAME = "takeaways-tonight-v89";
const APP_FILES = [
  "./",
  "./index.html",
  "./privacy.html",
  "./terms.html",
  "./manifest.webmanifest?v=85",
  "./restaurant.webmanifest?v=85",
  "./install-app.js?v=85",
  "./icon-192.png",
  "./icon-512.png",
  "./icon.svg",
  "./logo.svg",
  "./hero-art.svg",
  "./splash.svg",
  "./config.js",
  "./admin.html",
  "./owner.webmanifest",
  "./reset-password.html",
  "./account.html",
  "./restaurant-portal.html",
  "./native-auth.js",
  "./native-push.js",
  "./push-tap-handler.js"
];

self.addEventListener("install", event => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then(cache => cache.addAll(APP_FILES))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener("activate", event => {
  event.waitUntil(
    caches.keys()
      .then(keys => Promise.all(keys.filter(key => key.startsWith("takeaways-tonight-") && key !== CACHE_NAME).map(key => caches.delete(key))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", event => {
  const request = event.request;
  if (request.method !== "GET" || new URL(request.url).origin !== self.location.origin) return;

  if (request.mode === "navigate") {
    event.respondWith(
      fetch(request).then(response => {
        if (response.ok) {
          const copy = response.clone();
          caches.open(CACHE_NAME).then(cache => cache.put(request, copy));
        }
        return response;
      }).catch(() => caches.match(request).then(cached => {
        if (cached) return cached;
        return caches.match("./index.html");
      }))
    );
    return;
  }

  event.respondWith(
    caches.match(request).then(cached => cached || fetch(request).then(response => {
      if (response.ok) {
        const copy = response.clone();
        caches.open(CACHE_NAME).then(cache => cache.put(request, copy));
      }
      return response;
    }))
  );
});
