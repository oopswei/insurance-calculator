/* 全站版本檢查：版本檔採 no-store；支援首次註冊、等待中的 SW、回到前景時檢查。 */
(() => {
  'use strict';
  const APP_VERSION = '2026.12.03.1';
  const VERSION_URL = new URL('version.json', document.currentScript && document.currentScript.src || location.href);
  const SW_URL = new URL('sw.js', VERSION_URL);
  const SCOPE_URL = new URL('./', VERSION_URL);
  const CHECK_INTERVAL = 5 * 60 * 1000;
  let checking = false;
  let reloading = false;
  let lastCheck = 0;

  const reloadOnce = () => {
    if (reloading) return;
    reloading = true;
    const key = 'insurance-center-reload-version';
    try {
      if (sessionStorage.getItem(key) === APP_VERSION) return;
      sessionStorage.setItem(key, APP_VERSION);
    } catch (_) {}
    location.reload();
  };

  const waitForActivation = (registration) => new Promise(resolve => {
    const worker = registration.installing;
    if (!worker) return resolve(!!registration.waiting || !!registration.active);
    if (worker.state === 'activated') return resolve(true);
    const timer = setTimeout(() => resolve(false), 15000);
    worker.addEventListener('statechange', () => {
      if (worker.state === 'activated') { clearTimeout(timer); resolve(true); }
      if (worker.state === 'redundant') { clearTimeout(timer); resolve(false); }
    });
  });

  const checkVersion = async (registration) => {
    if (checking) return;
    checking = true;
    try {
      const response = await fetch(new URL(VERSION_URL.href), {
        cache: 'no-store',
        headers: { 'Cache-Control': 'no-cache' }
      });
      if (!response.ok) throw new Error('version.json HTTP ' + response.status);
      const remote = await response.json();
      if (!remote.version || String(remote.version) === APP_VERSION) return;

      // 發現網站版本不同時，先要求瀏覽器立即檢查並安裝新版 SW。
      await registration.update();
      if (registration.waiting) registration.waiting.postMessage({ type: 'SKIP_WAITING' });
      const activated = await waitForActivation(registration);
      // 即使 SW 更新因瀏覽器限制未能完成，也重新向網路載入最新 HTML。
      if (activated || remote.version) reloadOnce();
    } catch (error) {
      console.warn('網站版本檢查暫時無法完成，保留目前頁面。', error);
    } finally {
      checking = false;
      lastCheck = Date.now();
    }
  };

  if (!('serviceWorker' in navigator)) return;
  window.addEventListener('load', async () => {
    try {
      const registration = await navigator.serviceWorker.register(SW_URL.href, {
        scope: SCOPE_URL.pathname,
        updateViaCache: 'none'
      });
      await registration.update();
      if (registration.waiting && navigator.serviceWorker.controller) {
        registration.waiting.postMessage({ type: 'SKIP_WAITING' });
      }
      navigator.serviceWorker.addEventListener('controllerchange', () => {
        // 避免首次接管時無意義地重整；只在偵測到新版或有 waiting worker 時重整。
        if (registration.waiting || registration.active) {
          const key = 'insurance-center-sw-controller';
          try {
            if (sessionStorage.getItem(key) === APP_VERSION) return;
            sessionStorage.setItem(key, APP_VERSION);
          } catch (_) {}
        }
      });
      await checkVersion(registration);
      const maybeCheck = () => {
        if (document.visibilityState === 'visible' && Date.now() - lastCheck >= CHECK_INTERVAL) checkVersion(registration);
      };
      document.addEventListener('visibilitychange', maybeCheck);
      window.addEventListener('focus', maybeCheck);
      setInterval(maybeCheck, CHECK_INTERVAL);
    } catch (error) {
      console.warn('網站更新檢查未完成，仍可使用目前版本。', error);
    }
  }, { once: true });
})();
