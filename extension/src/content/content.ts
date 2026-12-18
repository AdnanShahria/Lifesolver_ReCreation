/**
 * LifeSolver Content Script — Focus Gate, Feed Eradicator & Web Focus Bridge
 */

const DISTRACTING_DOMAINS = [
  'youtube.com',
  'twitter.com',
  'x.com',
  'linkedin.com',
  'facebook.com',
  'instagram.com',
  'reddit.com',
];

function syncLifeSolverAuthToken() {
  const host = window.location.hostname;
  if (host === 'localhost' || host === '127.0.0.1' || host.endsWith('orbitsaas.cloud')) {
    try {
      const token = window.localStorage.getItem('ls_token');
      chrome.runtime.sendMessage({
        type: 'LIFESOLVER_TOKEN_SYNC',
        token: token || null,
        apiBaseUrl: window.location.origin,
      });
    } catch {
      // Storage unavailable
    }
  }
}

// Listen for Focus state & auth lifecycle updates emitted by LifeSolver Web App
window.addEventListener('message', (event) => {
  if (event.source !== window) return;
  if (event.data?.type === 'LIFESOLVER_FOCUS_SYNC' && event.data.payload) {
    chrome.runtime.sendMessage({
      type: 'LIFESOLVER_FOCUS_STATE',
      payload: event.data.payload,
    });
  } else if (event.data?.type === 'LIFESOLVER_LOGOUT') {
    chrome.runtime.sendMessage({
      type: 'LIFESOLVER_TOKEN_SYNC',
      token: null,
      apiBaseUrl: window.location.origin,
    });
  }
});

function checkAndApplyFeedEradicator() {
  const host = window.location.hostname;
  const isTarget = DISTRACTING_DOMAINS.some((d) => host.includes(d));

  if (!isTarget) return;

  chrome.storage.local.get(['feedEradicatorActive', 'activeFocusBridge'], (res) => {
    if (res.feedEradicatorActive !== false) {
      const style = document.createElement('style');
      style.id = 'lifesolver-feed-eradicator';
      style.textContent = `
        /* YouTube Home & Shorts */
        ytd-browse[page-subtype="home"], ytd-reel-shelf-renderer, #shorts-container { display: none !important; }
        /* Twitter / X Feed */
        div[data-testid="primaryColumn"] section { display: none !important; }
        /* LinkedIn Feed */
        .scaffold-finite-scroll { display: none !important; }
      `;
      if (!document.getElementById('lifesolver-feed-eradicator')) {
        document.head.appendChild(style);
      }
    }

    const bridge = res.activeFocusBridge as
      | { status?: string; label?: string; allowlist?: string[] }
      | undefined;
    const isAllowlisted = (bridge?.allowlist || []).some((d) => host.includes(d));

    if (bridge?.status === 'running' && !isAllowlisted && !document.getElementById('lifesolver-focus-gate-banner')) {
      const banner = document.createElement('div');
      banner.id = 'lifesolver-focus-gate-banner';
      banner.textContent = `LifeSolver Focus Active (${bridge.label || 'Deep Work'}) — Stay intentional on ${host}`;
      banner.style.cssText =
        'position:fixed;bottom:14px;right:14px;z-index:2147483647;background:#09090b;color:#f8fafc;border:1px solid rgba(139,92,246,0.5);border-radius:999px;padding:8px 14px;font:600 12px/1.2 system-ui,sans-serif;box-shadow:0 8px 24px rgba(0,0,0,0.45);';
      document.body?.appendChild(banner);
    }
  });
}

syncLifeSolverAuthToken();
if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', checkAndApplyFeedEradicator);
} else {
  checkAndApplyFeedEradicator();
}
