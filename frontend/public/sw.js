const CACHE_VERSION = 'ls-v3.2.2';
const SHELL_CACHE = `ls-shell-${CACHE_VERSION}`;
const ASSETS_CACHE = `ls-assets-${CACHE_VERSION}`;
const STATIC_CACHE = `ls-static-${CACHE_VERSION}`;
const FONTS_CACHE = `ls-fonts-${CACHE_VERSION}`;
const API_CACHE = `ls-api-${CACHE_VERSION}`;

const PRECACHE_URLS = [
  '/',
  '/index.html',
  '/manifest.webmanifest',
  '/logo-192.png',
  '/logo-512.png',
  '/favicon-32.png',
  '/apple-touch-icon.png'
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches
      .open(SHELL_CACHE)
      .then(async (cache) => {
        await Promise.allSettled(
          PRECACHE_URLS.map((url) =>
            fetch(url, { cache: 'reload' }).then((res) => {
              if (res && res.ok) {
                return cache.put(url, res);
              }
            })
          )
        );
      })
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  const activeCaches = new Set([
    SHELL_CACHE,
    ASSETS_CACHE,
    STATIC_CACHE,
    FONTS_CACHE,
    API_CACHE
  ]);

  event.waitUntil(
    caches
      .keys()
      .then((keys) =>
        Promise.all(
          keys.map((key) => {
            if (!activeCaches.has(key)) {
              return caches.delete(key);
            }
            return Promise.resolve(false);
          })
        )
      )
      .then(() => self.clients.claim())
  );
});

self.addEventListener('message', (event) => {
  const data = event.data;
  if (!data || typeof data !== 'object') return;

  if (data.type === 'SKIP_WAITING') {
    self.skipWaiting();
  } else if (data.type === 'CLEAR_API_CACHE') {
    event.waitUntil(caches.delete(API_CACHE));
  }
});

async function fetchWithTimeout(request, timeoutMs) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    return await fetch(request, { signal: controller.signal });
  } finally {
    clearTimeout(timer);
  }
}

async function handleNavigationRequest(request) {
  const cache = await caches.open(SHELL_CACHE);
  try {
    const networkRes = await fetchWithTimeout(request, 3500);
    if (networkRes && networkRes.type === 'opaqueredirect') {
      return networkRes;
    }
    if (networkRes && networkRes.ok) {
      cache.put('/index.html', networkRes.clone()).catch(() => {});
      return networkRes;
    }
  } catch {
    // Offline or timeout — serve cached SPA shell
  }

  return (
    (await cache.match('/index.html')) ||
    (await cache.match('/')) ||
    new Response('Offline — LifeSolver shell unavailable', {
      status: 503,
      headers: { 'Content-Type': 'text/plain; charset=UTF-8' }
    })
  );
}

async function cacheFirst(request, cacheName) {
  const cache = await caches.open(cacheName);
  const cached = await cache.match(request);
  if (cached) return cached;

  const networkRes = await fetch(request);
  if (networkRes && networkRes.ok) {
    cache.put(request, networkRes.clone()).catch(() => {});
  }
  return networkRes;
}

async function staleWhileRevalidate(request, cacheName) {
  const cache = await caches.open(cacheName);
  const cached = await cache.match(request);
  const networkPromise = fetch(request)
    .then((networkRes) => {
      if (networkRes && networkRes.ok) {
        cache.put(request, networkRes.clone()).catch(() => {});
      }
      return networkRes;
    })
    .catch(() => null);

  return cached || (await networkPromise) || Response.error();
}

function hashAuthHeader(authHeader) {
  const input = authHeader || 'anon';
  let hash = 0x811c9dc5;
  for (let i = 0; i < input.length; i++) {
    hash ^= input.charCodeAt(i);
    hash = Math.imul(hash, 0x01000193);
  }
  return (hash >>> 0).toString(16).padStart(8, '0');
}

function buildUserScopedApiCacheKey(request) {
  const url = new URL(request.url);
  const authHash = hashAuthHeader(request.headers.get('Authorization'));
  url.searchParams.set('__swu', authHash);
  return new Request(url.toString(), { method: 'GET' });
}

async function networkFirstApi(request) {
  const cache = await caches.open(API_CACHE);
  const cacheKey = buildUserScopedApiCacheKey(request);
  try {
    const networkRes = await fetch(request);
    if (networkRes.status === 200) {
      cache.put(cacheKey, networkRes.clone()).catch(() => {});
    }
    return networkRes;
  } catch {
    const cached = await cache.match(cacheKey);
    if (cached) {
      const headers = new Headers(cached.headers);
      headers.set('X-SW-Offline-Fallback', '1');
      return new Response(cached.body, {
        status: cached.status,
        statusText: cached.statusText,
        headers
      });
    }
    return new Response(
      JSON.stringify({
        ok: false,
        error: 'OFFLINE',
        message: 'You are offline and no cached response was found.'
      }),
      {
        status: 503,
        headers: { 'Content-Type': 'application/json; charset=UTF-8' }
      }
    );
  }
}

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET') return;

  let url;
  try {
    url = new URL(request.url);
  } catch {
    return;
  }

  if (url.protocol !== 'http:' && url.protocol !== 'https:') return;

  // Never intercept OAuth navigation redirects, APK downloads, sync, admin API, or CDN responses
  if (
    url.origin === self.location.origin &&
    (url.pathname.startsWith('/api/auth/google') ||
      url.pathname.startsWith('/api/system/download-apk') ||
      url.pathname.startsWith('/api/sync/') ||
      url.pathname.startsWith('/adm/api/') ||
      url.pathname.startsWith('/cdn/'))
  ) {
    return;
  }

  // 1. SPA Navigations (all client-side routes work offline after restart)
  if (request.mode === 'navigate') {
    if (url.origin !== self.location.origin || url.pathname.startsWith('/api/')) {
      return;
    }
    event.respondWith(handleNavigationRequest(request));
    return;
  }

  // 2. External Fonts
  if (
    url.hostname === 'fonts.googleapis.com' ||
    url.hostname === 'fonts.gstatic.com' ||
    url.hostname === 'fonts.cdnfonts.com'
  ) {
    event.respondWith(staleWhileRevalidate(request, FONTS_CACHE));
    return;
  }

  // Only handle same-origin requests below
  if (url.origin !== self.location.origin) return;

  // 3. Vite Hashed Build Assets
  if (url.pathname.startsWith('/assets/')) {
    event.respondWith(cacheFirst(request, ASSETS_CACHE));
    return;
  }

  // 4. API GETs (network-first with offline cache fallback; skip OAuth, sync & APK downloads)
  if (url.pathname.startsWith('/api/')) {
    if (
      url.pathname.startsWith('/api/auth/google') ||
      url.pathname.startsWith('/api/system/download-apk') ||
      url.pathname.startsWith('/api/sync/')
    ) {
      return;
    }
    event.respondWith(networkFirstApi(request));
    return;
  }

  // 5. Static PWA icons, manifest, SVGs
  if (
    url.pathname === '/manifest.webmanifest' ||
    /\.(png|jpg|jpeg|svg|webp|ico|woff2?)$/i.test(url.pathname)
  ) {
    event.respondWith(staleWhileRevalidate(request, STATIC_CACHE));
  }
});
