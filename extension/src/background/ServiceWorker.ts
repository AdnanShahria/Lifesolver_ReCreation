/**
 * LifeSolver Chrome MV3 Service Worker
 * Tracks active domain duration via chrome.storage.session, syncs telemetry to
 * /api/focus/extension-sync, and enforces Strict Mode declarativeNetRequest blocking.
 */

interface FocusBridgePayload {
  status: 'idle' | 'running' | 'paused' | 'break';
  mode: string;
  label: string;
  seconds: number;
  strictMode: boolean;
  allowlist: string[];
  blocklist: string[];
}

const SYNC_ALARM_NAME = 'lifesolver_focus_sync';
const DYNAMIC_RULE_BASE_ID = 4100;

chrome.runtime.onInstalled.addListener(() => {
  chrome.alarms.create(SYNC_ALARM_NAME, { periodInMinutes: 5 });
});

chrome.runtime.onStartup.addListener(() => {
  chrome.alarms.create(SYNC_ALARM_NAME, { periodInMinutes: 5 });
});

let activeDomain = '';
let activeStartTime = Date.now();

chrome.tabs.onActivated.addListener(async (activeInfo) => {
  try {
    const tab = await chrome.tabs.get(activeInfo.tabId);
    handleDomainChange(tab.url);
  } catch {
    // Tab closed before fetch
  }
});

chrome.tabs.onUpdated.addListener((_tabId, changeInfo, tab) => {
  if (changeInfo.url) {
    handleDomainChange(tab.url);
  }
});

function handleDomainChange(url?: string) {
  if (!url || !url.startsWith('http')) return;
  try {
    const domain = new URL(url).hostname;
    const now = Date.now();

    if (activeDomain && activeDomain !== domain) {
      const durationSeconds = Math.round((now - activeStartTime) / 1000);
      void recordUsage(activeDomain, durationSeconds);
    }

    activeDomain = domain;
    activeStartTime = now;
  } catch {
    // Invalid URL format
  }
}

async function recordUsage(domain: string, durationSeconds: number) {
  if (durationSeconds < 2) return;
  const key = `usage_${domain}`;
  const data = await chrome.storage.session.get(key);
  const current = (data[key] as number) || 0;
  await chrome.storage.session.set({ [key]: current + durationSeconds });
}

async function syncBufferedTelemetry() {
  const local = await chrome.storage.local.get(['lsToken', 'apiBaseUrl', 'frictionQueue']);
  const token = local.lsToken as string | undefined;
  const apiBase = (local.apiBaseUrl as string | undefined) || 'http://localhost:8788';
  if (!token) return;

  const sessionData = await chrome.storage.session.get(null);
  const usage: Array<{ domain: string; durationSeconds: number; date: string }> = [];
  const todayIso = new Date().toISOString().slice(0, 10);
  const keysToClear: string[] = [];

  for (const [k, v] of Object.entries(sessionData)) {
    if (k.startsWith('usage_') && typeof v === 'number' && v >= 5) {
      usage.push({
        domain: k.slice('usage_'.length),
        durationSeconds: Math.round(v),
        date: todayIso,
      });
      keysToClear.push(k);
    }
  }

  const frictionEvents = Array.isArray(local.frictionQueue) ? local.frictionQueue : [];
  if (usage.length === 0 && frictionEvents.length === 0) return;

  try {
    const res = await fetch(`${apiBase}/api/focus/extension-sync`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ usage, frictionEvents }),
    });
    if (res.ok) {
      if (keysToClear.length > 0) await chrome.storage.session.remove(keysToClear);
      if (frictionEvents.length > 0) await chrome.storage.local.set({ frictionQueue: [] });
    }
  } catch {
    // Retry on next alarm tick
  }
}

chrome.alarms.onAlarm.addListener((alarm) => {
  if (alarm.name === SYNC_ALARM_NAME) {
    void syncBufferedTelemetry();
  }
});

async function applyStrictRules(payload: FocusBridgePayload) {
  const existing = await chrome.declarativeNetRequest.getDynamicRules();
  const removeRuleIds = existing
    .map((r) => r.id)
    .filter((id) => id >= DYNAMIC_RULE_BASE_ID && id < DYNAMIC_RULE_BASE_ID + 200);

  const shouldBlock = payload.status === 'running' && payload.strictMode;
  const allowSet = new Set((payload.allowlist || []).map((d) => d.toLowerCase()));
  const blockedDomains = shouldBlock
    ? (payload.blocklist || []).filter((d) => !allowSet.has(d.toLowerCase())).slice(0, 150)
    : [];

  const addRules: chrome.declarativeNetRequest.Rule[] = blockedDomains.map((domain, idx) => ({
    id: DYNAMIC_RULE_BASE_ID + idx,
    priority: 1,
    action: { type: 'block' as chrome.declarativeNetRequest.RuleActionType },
    condition: {
      urlFilter: `||${domain}^`,
      resourceTypes: ['main_frame' as chrome.declarativeNetRequest.ResourceType],
    },
  }));

  await chrome.declarativeNetRequest.updateDynamicRules({
    removeRuleIds,
    addRules,
  });
}

chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  if (message?.type === 'LIFESOLVER_FOCUS_STATE') {
    const payload = message.payload as FocusBridgePayload;
    void chrome.storage.local.set({ activeFocusBridge: payload });

    if (payload.status === 'running' || payload.status === 'break') {
      const mins = Math.max(1, Math.ceil(payload.seconds / 60));
      void chrome.action.setBadgeText({ text: `${mins}m` });
      void chrome.action.setBadgeBackgroundColor({
        color: payload.strictMode ? '#f43f5e' : '#8b5cf6',
      });
    } else if (payload.status === 'paused') {
      void chrome.action.setBadgeText({ text: 'II' });
      void chrome.action.setBadgeBackgroundColor({ color: '#f59e0b' });
    } else {
      void chrome.action.setBadgeText({ text: '' });
    }

    void applyStrictRules(payload);
    sendResponse({ ok: true });
    return true;
  }

  if (message?.type === 'LIFESOLVER_TOKEN_SYNC') {
    void (async () => {
      const prev = await chrome.storage.local.get(['lsToken']);
      const nextToken = (message.token as string | null) || null;
      if (prev.lsToken !== nextToken) {
        // Account logout or user switch: wipe previous user's buffered telemetry & active strict rules
        const sessionAll = await chrome.storage.session.get(null);
        const usageKeys = Object.keys(sessionAll).filter((k) => k.startsWith('usage_'));
        if (usageKeys.length > 0) {
          await chrome.storage.session.remove(usageKeys);
        }
        await chrome.storage.local.set({
          frictionQueue: [],
          activeFocusBridge: { status: 'idle', mode: 'pomodoro', label: 'Focus', seconds: 0, strictMode: false, allowlist: [], blocklist: [] },
        });
        await chrome.action.setBadgeText({ text: '' });
        await applyStrictRules({
          status: 'idle',
          mode: 'pomodoro',
          label: 'Focus',
          seconds: 0,
          strictMode: false,
          allowlist: [],
          blocklist: [],
        });
      }
      await chrome.storage.local.set({
        lsToken: nextToken,
        apiBaseUrl: message.apiBaseUrl || 'http://localhost:8788',
      });
      sendResponse({ ok: true });
    })();
    return true;
  }

  if (message?.type === 'LIFESOLVER_FRICTION_EVENT') {
    void (async () => {
      const local = await chrome.storage.local.get(['frictionQueue']);
      const prev = Array.isArray(local.frictionQueue) ? local.frictionQueue : [];
      prev.push({
        domain: message.domain,
        eventType: message.eventType || 'blocked_attempt',
        metadata: message.metadata || {},
      });
      await chrome.storage.local.set({ frictionQueue: prev.slice(-50) });
      sendResponse({ ok: true });
    })();
    return true;
  }

  return false;
});
