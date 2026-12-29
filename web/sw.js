'use strict';

// Build ID ubacuje CI (sed zamjena placeholdera), npr. "a1b2c3d".
// Lokalni build ostavlja placeholder, što i dalje radi.
const BUILD_ID = '__BUILD_ID__';
const CACHE_NAME = `scramble-${BUILD_ID}`;

// Ljuska aplikacije, fontovi, zvukovi i odgovarajuća CanvasKit varijanta.
// Ostalo (npr. dodatni CanvasKit formati) kešira se tijekom korištenja
// (runtime caching u fetch handleru).
const PRECACHE_URLS = [
  './',
  'index.html',
  'flutter_bootstrap.js',
  'main.dart.js',
  'download/index.html',
  'manifest.json',
  'favicon.png',
  'icons/Icon-192.png',
  'icons/Icon-512.png',
  'assets/AssetManifest.bin',
  'assets/AssetManifest.bin.json',
  'assets/FontManifest.json',
  'assets/assets/fonts/Orbitron-Variable.ttf',
  'assets/assets/fonts/Rajdhani-Regular.ttf',
  'assets/assets/fonts/Rajdhani-SemiBold.ttf',
  'assets/assets/fonts/Rajdhani-Bold.ttf',
  'assets/assets/audio/bomb.wav',
  'assets/assets/audio/explosion.wav',
  'assets/assets/audio/extra_life.wav',
  'assets/assets/audio/game_over.wav',
  'assets/assets/audio/laser.wav',
  'assets/assets/audio/low_fuel.wav',
  'assets/assets/audio/pickup.wav',
  'assets/assets/audio/player_hit.wav',
  'assets/assets/audio/record.wav',
  'assets/assets/audio/rocket.wav',
  'assets/assets/audio/stage_clear.wav',
  'assets/assets/audio/ui_click.wav',
  'assets/fonts/MaterialIcons-Regular.otf',
  'assets/fonts/fallback/Roboto-Regular.ttf',
  'assets/packages/cupertino_icons/assets/CupertinoIcons.ttf',
  'assets/packages/wakelock_plus/assets/no_sleep.js',
];

// Flutterov loader bira CanvasKit varijantu prema mogućnostima browsera.
// Precacheiramo samo onu koja će se stvarno koristiti (ne obje, ~12 MB).
function canvasKitVariant() {
  const ua = self.navigator.userAgent || '';
  return /Chrome\/|Chromium\/|Edg\//.test(ua) ? 'chromium/' : '';
}

function precacheUrls() {
  const variant = canvasKitVariant();
  return PRECACHE_URLS.concat([
    `canvaskit/${variant}canvaskit.js`,
    `canvaskit/${variant}canvaskit.wasm`,
  ]);
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE_NAME);
      await Promise.all(
        precacheUrls().map(async (url) => {
          try {
            await cache.add(new Request(url, { cache: 'reload' }));
          } catch (error) {
            console.warn('[sw] precache failed:', url, error);
          }
        }),
      );
      await self.skipWaiting();
    })(),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(
        keys
          .filter((key) => key.startsWith('scramble-') && key !== CACHE_NAME)
          .map((key) => caches.delete(key)),
      );
      await self.clients.claim();
    })(),
  );
});

// Deploy dodaje ?v=<build> na entrypoint datoteke (cache-bust). Za keš ih
// tretiramo kao iste URL-ove kako se ne bi gomilale stare verzije.
function cacheKeyFor(request) {
  const url = new URL(request.url);
  const entrypoints = ['/main.dart.js', '/flutter_bootstrap.js'];
  if (entrypoints.includes(url.pathname) && url.searchParams.has('v')) {
    url.search = '';
  }
  return url.toString();
}

async function putInCache(request, response) {
  if (!response || response.status !== 200 || response.type !== 'basic') {
    return;
  }
  if (request.headers.has('range')) {
    return;
  }
  const cache = await caches.open(CACHE_NAME);
  await cache.put(cacheKeyFor(request), response);
}

self.addEventListener('fetch', (event) => {
  const request = event.request;
  if (request.method !== 'GET') {
    return;
  }

  const url = new URL(request.url);
  if (url.origin !== self.location.origin) {
    return;
  }
  // Preuzimanja (npr. APK) uvijek idu direktno na mrežu.
  if (url.pathname.startsWith('/downloads/')) {
    return;
  }

  if (request.mode === 'navigate') {
    event.respondWith(
      (async () => {
        const cache = await caches.open(CACHE_NAME);
        const path = new URL(request.url).pathname;
        // '/' -> 'index.html', '/download/' -> 'download/index.html'
        const key = (path.replace(/^\//, '') || 'index.html').replace(/\/$/, '/index.html');
        const cached =
          (await cache.match(key)) || (await cache.match('index.html'));
        try {
          const response = await fetch(request);
          const contentType = response.headers.get('content-type') || '';
          // Ako mreža vrati grešku ili ne-HTML, radije posluži keširanu
          // stranicu (offline ili Cloudflare incident).
          if (response.ok && contentType.includes('text/html')) {
            await cache.put(key, response.clone());
            return response;
          }
          return cached || response;
        } catch (error) {
          return cached || Response.error();
        }
      })(),
    );
    return;
  }

  event.respondWith(
    (async () => {
      const key = cacheKeyFor(request);
      const cached = await caches.match(key);
      if (cached) {
        // Posluži iz keša, a u pozadini osvježi za sljedeći posjet.
        fetch(request)
          .then((response) => putInCache(request, response))
          .catch(() => {});
        return cached;
      }
      const response = await fetch(request);
      await putInCache(request, response.clone());
      return response;
    })(),
  );
});
