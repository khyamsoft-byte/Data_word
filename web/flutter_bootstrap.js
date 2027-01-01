// Data Word offline bootstrap (Amir 2027-01-01): CanvasKit must load
// from the app's own origin (canvaskit/ next to this file), never from
// the gstatic CDN, so the installed PWA opens with no internet after
// the first load. The deploy build also passes
// --no-web-resources-cdn so the service worker precaches CanvasKit
// and every asset/font/image for offline use.
{{flutter_js}}
{{flutter_build_config}}
_flutter.loader.load({
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}}
  },
  config: {
    canvasKitBaseUrl: "canvaskit/"
  }
});
