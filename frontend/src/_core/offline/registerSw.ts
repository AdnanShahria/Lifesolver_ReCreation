let waitingWorker: ServiceWorker | null = null;

function notifyUpdateAvailable(sw: ServiceWorker | null) {
  if (!sw || typeof window === 'undefined') return;
  waitingWorker = sw;
  window.dispatchEvent(new CustomEvent('lifesolver:sw-update-available'));
}

export function registerServiceWorker(): void {
  if (typeof window === 'undefined' || !('serviceWorker' in navigator)) return;
  if (!import.meta.env.PROD) return;

  window.addEventListener('load', () => {
    navigator.serviceWorker
      .register('/sw.js', { scope: '/', updateViaCache: 'none' })
      .then((registration) => {
        // Immediately trigger an edge check in case a newer build was just pushed
        void registration.update().catch(() => {});

        if (registration.waiting) {
          notifyUpdateAvailable(registration.waiting);
        }

        registration.addEventListener('updatefound', () => {
          const installing = registration.installing;
          if (!installing) return;
          installing.addEventListener('statechange', () => {
            if (installing.state === 'installed' && navigator.serviceWorker.controller) {
              notifyUpdateAvailable(installing);
            }
          });
        });

        // Re-check for pushed SW updates whenever user returns to installed PWA or reconnects
        const checkForSwUpdate = () => {
          if (typeof navigator === 'undefined' || !navigator.onLine) return;
          void registration.update().catch(() => {});
        };
        document.addEventListener('visibilitychange', () => {
          if (document.visibilityState === 'visible') {
            checkForSwUpdate();
          }
        });
        window.addEventListener('online', checkForSwUpdate);
      })
      .catch(() => {
        // SW registration failed silently (e.g. insecure origin)
      });

    let refreshing = false;
    navigator.serviceWorker.addEventListener('controllerchange', () => {
      if (refreshing) return;
      refreshing = true;
      window.location.reload();
    });
  });
}

export function applySwUpdate(): void {
  if (waitingWorker) {
    waitingWorker.postMessage({ type: 'SKIP_WAITING' });
    return;
  }
  if (typeof navigator !== 'undefined' && 'serviceWorker' in navigator) {
    navigator.serviceWorker.getRegistration().then((reg) => {
      if (reg?.waiting) {
        reg.waiting.postMessage({ type: 'SKIP_WAITING' });
      }
    });
  }
}

export function clearSwApiCache(): void {
  if (typeof navigator === 'undefined' || !('serviceWorker' in navigator)) return;
  if (navigator.serviceWorker.controller) {
    navigator.serviceWorker.controller.postMessage({ type: 'CLEAR_API_CACHE' });
  }
}
