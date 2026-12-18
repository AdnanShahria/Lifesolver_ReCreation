export type CrossTabMessage =
  | { type: 'THEME_CHANGE'; theme: 'light' | 'dark' }
  | { type: 'QUERY_INVALIDATE'; domains: string[] }
  | { type: 'QUEUE_UPDATED'; pendingCount: number }
  | { type: 'AUTH_LOGOUT' }
  | { type: 'AUTH_LOGIN'; userId?: string }
  | { type: 'DRAFT_UPDATED'; key: string };

const CHANNEL_NAME = 'lifesolver_sync_v1';
const STORAGE_BRIDGE_KEY = 'lifesolver_xtab_bridge_v1';
const TAB_ID =
  typeof crypto !== 'undefined' && crypto.randomUUID
    ? crypto.randomUUID()
    : `${Date.now()}-${Math.random().toString(36).slice(2, 8)}`;

type MessageListener = (msg: CrossTabMessage) => void;

const listeners = new Set<MessageListener>();
let channel: BroadcastChannel | null = null;
let initialized = false;

function dispatchToListeners(msg: CrossTabMessage) {
  for (const fn of listeners) {
    try {
      fn(msg);
    } catch {
      // Ignore individual listener errors
    }
  }
}

function ensureInitialized() {
  if (initialized || typeof window === 'undefined') return;
  initialized = true;

  if ('BroadcastChannel' in window) {
    try {
      channel = new BroadcastChannel(CHANNEL_NAME);
      channel.onmessage = (event: MessageEvent<{ sender?: string; payload?: CrossTabMessage }>) => {
        const data = event.data;
        if (!data?.payload || data.sender === TAB_ID) return;
        dispatchToListeners(data.payload);
      };
    } catch {
      channel = null;
    }
  }

  window.addEventListener('storage', (event: StorageEvent) => {
    if (event.key !== STORAGE_BRIDGE_KEY || !event.newValue) return;
    try {
      const parsed = JSON.parse(event.newValue) as { sender?: string; payload?: CrossTabMessage };
      if (!parsed?.payload || parsed.sender === TAB_ID) return;
      dispatchToListeners(parsed.payload);
    } catch {
      // Ignore malformed bridge events
    }
  });
}

export function broadcastCrossTab(payload: CrossTabMessage): void {
  if (typeof window === 'undefined') return;
  ensureInitialized();

  const envelope = { sender: TAB_ID, payload, ts: Date.now() };
  if (channel) {
    try {
      channel.postMessage(envelope);
      return;
    } catch {
      // Fall through to localStorage bridge
    }
  }

  try {
    localStorage.setItem(STORAGE_BRIDGE_KEY, JSON.stringify(envelope));
  } catch {
    // Ignore storage quota / private mode errors
  }
}

export function subscribeCrossTab(listener: MessageListener): () => void {
  ensureInitialized();
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
}
