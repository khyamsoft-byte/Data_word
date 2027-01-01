// Data Word offline service worker (Amir 2027-01-01).
//
// Flutter no longer precaches the app itself, so this worker does:
// after the first online load, the whole app (shell, CanvasKit from
// our own origin, fonts, WebP images, icons) is served from cache
// with no internet. Documents/folders/custom fonts live in
// localStorage, so home/editor/export all work offline.
//
// Strategy:
// - App shell code (index, bootstrap, main.dart.js, version.json):
//   stale-while-revalidate, so updates arrive when online and the
//   cached copy opens instantly offline.
// - Everything else same-origin (canvaskit, assets, fonts, icons):
//   cache-first, filled at runtime with whatever variant loads.
'use strict';

const CACHE = 'dataword-offline-v1';

const PRECACHE = [
  './',
  'index.html',
  'flutter_bootstrap.js',
  'flutter.js',
  'main.dart.js',
  'manifest.json',
  'version.json',
  'favicon.png',
  'icons/Icon-192.png',
  'icons/Icon-512.png',
  'icons/Icon-maskable-192.png',
  'icons/Icon-maskable-512.png',
  'assets/AssetManifest.bin',
  'assets/FontManifest.json',
  'assets/assets/fonts/Lalezar-Regular.ttf',
  'assets/assets/fonts/Vazirmatn-Regular.ttf',
  'assets/assets/fonts/Vazirmatn-Medium.ttf',
  'assets/assets/fonts/Vazirmatn-Bold.ttf',
  'assets/assets/images/mic_datadate.webp',
  'assets/assets/images/data_word_icon.webp',
  'assets/assets/images/folder_new.webp',
  'assets/assets/images/empty_documents.webp',
  'assets/assets/images/templates/template_letter.webp',
  'assets/assets/images/templates/template_minutes.webp',
  'assets/assets/images/templates/template_contract.webp',
  'assets/assets/images/templates/template_resume.webp',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches
      .open(CACHE)
      .then((cache) =>
        // Precache best-effort: one missing file must not block install.
        Promise.allSettled(PRECACHE.map((url) => cache.add(url))),
      )
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) =>
        Promise.all(
          keys.filter((k) => k !== CACHE).map((k) => caches.delete(k)),
        ),
      )
      .then(() => self.clients.claim()),
  );
});

function isShellCode(url) {
  return (
    url.pathname.endsWith('/') ||
    url.pathname.endsWith('index.html') ||
    url.pathname.endsWith('flutter_bootstrap.js') ||
    url.pathname.endsWith('flutter.js') ||
    url.pathname.endsWith('main.dart.js') ||
    url.pathname.endsWith('version.json') ||
    url.pathname.endsWith('manifest.json')
  );
}

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return; // never cache foreign

  if (isShellCode(url) || request.mode === 'navigate') {
    // Stale-while-revalidate.
    event.respondWith(
      caches.open(CACHE).then(async (cache) => {
        const cached = await cache.match(request, { ignoreSearch: true });
        const network = fetch(request)
          .then((response) => {
            if (response.ok) cache.put(request, response.clone());
            return response;
          })
          .catch(() => cached);
        return cached || network;
      }),
    );
    return;
  }

  // Cache-first for CanvasKit, assets, fonts and icons.
  event.respondWith(
    caches.open(CACHE).then(async (cache) => {
      const cached = await cache.match(request, { ignoreSearch: true });
      if (cached) return cached;
      const response = await fetch(request);
      if (response.ok) cache.put(request, response.clone());
      return response;
    }),
  );
});
