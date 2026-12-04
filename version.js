/* 全站版本號：首頁與管理頁共用根目錄 version.json。 */
(() => {
  'use strict';

  const script = document.currentScript;
  if (!script || !script.src) return;

  const versionUrl = new URL('version.json', script.src);
  const updateVersionLabels = (version) => {
    if (!version) return;
    document.querySelectorAll('.site-version').forEach((element) => {
      element.textContent = version;
    });
  };

  fetch(versionUrl.href, { cache: 'no-store' })
    .then((response) => {
      if (!response.ok) throw new Error(`version.json 載入失敗：${response.status}`);
      return response.json();
    })
    .then((data) => {
      if (data && typeof data.version === 'string' && data.version.trim()) {
        updateVersionLabels(data.version.trim());
      }
    })
    .catch((error) => {
      console.warn('無法讀取網站版本號，保留頁面原有版本文字。', error);
    });
})();
