/* 每次發布網站時同步更新 CACHE_VERSION 與 version.json。 */
const CACHE_VERSION = 'insurance-center-20261203-1';
const CACHE_NAME = `${CACHE_VERSION}-runtime`;

self.addEventListener('install', event => {
  self.skipWaiting();
});

self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys
      .filter(key => key.startsWith('insurance-center-') && key !== CACHE_NAME)
      .map(key => caches.delete(key)));
    await self.clients.claim();
  })());
});

self.addEventListener('message', event => {
  if (event.data && event.data.type === 'SKIP_WAITING') self.skipWaiting();
});

self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;

  // 所有同網域 GET 資源皆網路優先，避免 HTML/JS/CSS/JSON 使用過期 HTTP 或 SW 快取。
  // 若離線，才使用目前版本的快取副本。
  event.respondWith((async () => {
    const cache = await caches.open(CACHE_NAME);
    try {
      const response = await fetch(request, { cache: 'no-store' });
      if (response && response.ok && response.type !== 'opaque') {
        await cache.put(request, response.clone());
      }
      return response;
    } catch (error) {
      const cached = await cache.match(request);
      return cached || Response.error();
    }
  })());
});
