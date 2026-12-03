{{flutter_js}}
{{flutter_build_config}}

const loadFlutterApp = () => _flutter.loader.load();
const waitForServiceWorkerControl = () => {
  if (navigator.serviceWorker.controller) {
    return Promise.resolve();
  }
  return new Promise((resolve) => {
    navigator.serviceWorker.addEventListener('controllerchange', resolve, { once: true });
  });
};

if ('serviceWorker' in navigator) {
  const workerUrl = new URL('pwa_service_worker.js', document.baseURI);
  const appScope = new URL('.', document.baseURI).pathname;
  const startupTimeout = new Promise((resolve) => setTimeout(resolve, 4000));

  navigator.serviceWorker.register(workerUrl, { scope: appScope })
    .then(() => Promise.race([waitForServiceWorkerControl(), startupTimeout]))
    .then(loadFlutterApp)
    .catch((error) => {
      console.error('No se pudo registrar el service worker de la PWA.', error);
      loadFlutterApp();
    });
} else {
  loadFlutterApp();
}
