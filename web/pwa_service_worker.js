const CACHE_NAME = 'gimnasio-pwa-v2';
const APP_SCOPE = new URL(self.registration.scope);
const APP_SHELL = new URL('index.html', APP_SCOPE).href;
const INITIAL_FILES = [
  new URL('./', APP_SCOPE).href,
  APP_SHELL,
  new URL('manifest.json', APP_SCOPE).href,
  new URL('flutter_bootstrap.js', APP_SCOPE).href,
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(INITIAL_FILES)),
  );
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) => Promise.all(
      keys
        .filter((key) => key.startsWith('gimnasio-pwa-') && key !== CACHE_NAME)
        .map((key) => caches.delete(key)),
    )).then(() => self.clients.claim()),
  );
});

self.addEventListener('fetch', (event) => {
  const request = event.request;
  const url = new URL(request.url);
  const scopePath = APP_SCOPE.pathname;

  if (
    request.method !== 'GET'
    || url.origin !== APP_SCOPE.origin
    || !url.pathname.startsWith(scopePath)
  ) {
    return;
  }

  event.respondWith((async () => {
    const cache = await caches.open(CACHE_NAME);

    try {
      const response = await fetch(request, { cache: 'no-cache' });
      if (response.ok) {
        try {
          await cache.put(request, response.clone());
        } catch (error) {
          console.error('No se pudo guardar un recurso de la PWA en caché.', error);
        }
      }
      return response;
    } catch (error) {
      const cachedResponse = await cache.match(request);
      if (cachedResponse) {
        return cachedResponse;
      }

      if (request.mode === 'navigate') {
        const appShell = await cache.match(APP_SHELL);
        if (appShell) {
          return appShell;
        }
      }

      throw error;
    }
  })());
});
