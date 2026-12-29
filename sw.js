/* Service worker for the Kunkwan HSK 2 app.
 *
 * Strategy
 *   - navigations  -> network first, fall back to the cached shell (offline use)
 *   - video list   -> network first, fall back to the cached copy
 *   - other GETs   -> cache first, then network (and populate the cache)
 *
 * Bump VERSION when the app shell itself changes in a way that must be
 * re-precached; normal `index.html` edits are picked up by the network-first
 * navigation handler.
 */
const VERSION = 'v56';
const CACHE = `khsk2-${VERSION}`;

const APP_SHELL = [
  './',
  './index.html',
  './manifest.webmanifest',
  './icons/icon-192.png',
  './icons/icon-512.png',
  './icons/icon-maskable-192.png',
  './icons/icon-maskable-512.png',
  './icons/apple-touch-icon.png',
  './icons/favicon-32.png',
  './assets/correct.wav',
  './assets/incorrect.wav',
  './assets/finish.mp3',
  './assets/fonts/nunito-latin-var.woff2',
  './assets/fonts/nunito-latin-ext-var.woff2',
  './assets/hanzi-writer.min.js',
  './stickers/stickers.js',
  './assets/hw.json',
  './assets/data/stories_hsk1.json',
  './assets/data/stories_hsk2.json',
  './assets/data/podcasts_hsk2.json',
  './assets/data/clips_hsk2.json',
  './assets/data/grammar.json',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches
      .open(CACHE)
      // Skip the HTTP cache, or a new VERSION could store the previous release.
      .then((cache) => cache.addAll(APP_SHELL.map((u) => new Request(u, { cache: 'no-cache' }))))
      .then(() => self.skipWaiting())
      .catch(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;

  let url;
  try {
    url = new URL(req.url);
  } catch {
    return;
  }
  if (url.origin !== self.location.origin) return;
  // Local-only personal content: never cache, always read the current file.
  if (url.pathname.includes('/local-content/')) return;

  // Page loads: try the network so updates land, fall back to cache offline.
  if (req.mode === 'navigate') {
    event.respondWith(
      fetch(req, { cache: 'no-cache' })
        .then((res) => {
          const copy = res.clone();
          caches
            .open(CACHE)
            .then((c) => c.put('./index.html', copy))
            .catch(() => {});
          return res;
        })
        .catch(() =>
          caches
            .match('./index.html')
            .then((r) => r || caches.match('./'))
            .then((r) => r || new Response('Offline', { status: 503, statusText: 'Offline' }))
        )
    );
    return;
  }

  // The page is always fresh, so a cached video list would miss new videos on the first visit after a release.
  if (url.pathname.endsWith('/assets/data/clips_hsk2.json')) {
    event.respondWith(
      fetch(req, { cache: 'no-cache' })
        .then((res) => {
          if (!res.ok) throw new Error(res.status);
          const copy = res.clone();
          caches
            .open(CACHE)
            .then((c) => c.put(req, copy))
            .catch(() => {});
          return res;
        })
        .catch(() => caches.match(req).then((r) => r || Response.error()))
    );
    return;
  }

  // Everything else: cache first.
  event.respondWith(
    caches.match(req).then((cached) => {
      if (cached) return cached;
      // Revalidate, or a new VERSION could be filled with stale files from the HTTP cache.
      return fetch(req, { cache: 'no-cache' }).then((res) => {
        if (res && res.status === 200 && res.type === 'basic') {
          const copy = res.clone();
          caches
            .open(CACHE)
            .then((c) => c.put(req, copy))
            .catch(() => {});
        }
        return res;
      });
    })
  );
});
