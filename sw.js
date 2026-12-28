const CACHE_NAME = 'carguard-ios-liquid-v3';
const ASSETS = [
  './index.html',
  './manifest.json',
  './apple-touch-icon.png',
  './icon-512.png',
  './leaflet.css',
  './leaflet.js'
];

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(CACHE_NAME).then((c) => c.addAll(ASSETS)));
  self.skipWaiting();
});

self.addEventListener('activate', (e) => {
  e.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k)))
    )
  );
  self.clients.claim();
});

self.addEventListener('fetch', (e) => {
  if (e.request.url.includes('192.168.4.1') || e.request.url.includes('ntfy.sh') || e.request.url.includes('project-osrm.org')) {
    return;
  }
  e.respondWith(
    caches.match(e.request).then((cached) => cached || fetch(e.request))
  );
});
