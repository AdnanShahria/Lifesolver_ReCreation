import { useEffect, useState } from 'react';
import { createStore, get, set } from 'idb-keyval';
import { broadcastCrossTab, subscribeCrossTab } from './crossTabSync';

export type SyncDomain = 'planner' | 'mind' | 'finance' | 'focus' | 'assets' | 'profile';

export interface QueuedMutation {
  id: string;
  method: 'POST' | 'PUT' | 'PATCH' | 'DELETE';
  endpoint: string;
  body?: unknown;
  domain: SyncDomain;
  tempId?: string;
  createdAt: number;
  retries: number;
  lastError?: string;
}

export interface OfflineSyncState {
  isOnline: boolean;
  pendingCount: number;
  isSyncing: boolean;
  lastSyncedAt: number | null;
  lastError: string | null;
}

const outboxStore = createStore('lifesolver-offline-db-v1', 'sync-outbox');
const OUTBOX_KEY = 'pending-mutations-v1';

let state: OfflineSyncState = {
  isOnline: typeof navigator !== 'undefined' ? navigator.onLine : true,
  pendingCount: 0,
  isSyncing: false,
  lastSyncedAt: null,
  lastError: null
};

const stateListeners = new Set<(s: OfflineSyncState) => void>();
let initialized = false;
let isFlushing = false;
let cachedQueue: QueuedMutation[] | null = null;

function emitState(partial: Partial<OfflineSyncState>) {
  state = { ...state, ...partial };
  for (const fn of stateListeners) {
    try {
      fn(state);
    } catch {
      // Ignore listener errors
    }
  }
}

async function readQueue(): Promise<QueuedMutation[]> {
  if (cachedQueue !== null) return cachedQueue;
  try {
    const stored = await get<QueuedMutation[]>(OUTBOX_KEY, outboxStore);
    cachedQueue = Array.isArray(stored) ? stored : [];
  } catch {
    cachedQueue = [];
  }
  emitState({ pendingCount: cachedQueue.length });
  return cachedQueue;
}

async function writeQueue(next: QueuedMutation[]): Promise<void> {
  cachedQueue = next;
  emitState({ pendingCount: next.length });
  broadcastCrossTab({ type: 'QUEUE_UPDATED', pendingCount: next.length });
  try {
    await set(OUTBOX_KEY, next, outboxStore);
  } catch {
    // Ignore IDB write error
  }
}

export function resolveMutationDomain(endpoint: string): SyncDomain | null {
  if (endpoint.startsWith('/api/planner')) return 'planner';
  if (endpoint.startsWith('/api/mind')) return 'mind';
  if (endpoint.startsWith('/api/finance')) return 'finance';
  if (endpoint.startsWith('/api/focus')) return 'focus';
  if (endpoint.startsWith('/api/assets')) return 'assets';
  if (endpoint.startsWith('/api/auth/profile')) return 'profile';
  return null;
}

export function isOfflineSyncableMutation(method: string, endpoint: string, body: unknown): boolean {
  const upper = method.toUpperCase();
  if (upper !== 'POST' && upper !== 'PUT' && upper !== 'PATCH' && upper !== 'DELETE') {
    return false;
  }
  if (typeof FormData !== 'undefined' && body instanceof FormData) {
    return false;
  }
  if (
    endpoint.includes('/summarize') ||
    endpoint.includes('/ai-') ||
    endpoint.includes('/import') ||
    endpoint.includes('/seed') ||
    endpoint.includes('/orbitmail') ||
    endpoint.includes('/ocr') ||
    endpoint.includes('/recalls/check') ||
    endpoint.includes('/barcode/lookup') ||
    endpoint.includes('/send-digest')
  ) {
    return false;
  }
  return resolveMutationDomain(endpoint) !== null;
}

export function buildOptimisticOfflineResponse(
  method: string,
  endpoint: string,
  rawBody: unknown,
  tempId: string
): unknown {
  const now = new Date().toISOString();
  const payload =
    rawBody && typeof rawBody === 'object' && !Array.isArray(rawBody)
      ? (rawBody as Record<string, unknown>)
      : {};

  if (method === 'DELETE') {
    return { ok: true, offlineQueued: true, message: 'Queued for sync when online' };
  }

  if (endpoint.startsWith('/api/mind/notes')) {
    return {
      note: {
        id: tempId,
        folderId: (payload.folderId as string | null | undefined) ?? null,
        title: (payload.title as string | undefined) || 'Untitled Note',
        content: (payload.content as string | undefined) ?? '',
        noteType: (payload.noteType as string | undefined) || 'note',
        checklist: Array.isArray(payload.checklist) ? payload.checklist : [],
        canvasData: payload.canvasData ?? null,
        paperPattern: (payload.paperPattern as string | undefined) || 'none',
        paperColor: (payload.paperColor as string | undefined) || '#FFFFFF',
        studySubject: (payload.studySubject as string | null | undefined) ?? null,
        aiSummary: (payload.aiSummary as string | null | undefined) ?? null,
        markedSnippet: (payload.markedSnippet as string | null | undefined) ?? null,
        tags: Array.isArray(payload.tags) ? payload.tags : [],
        isPinned: Boolean(payload.isPinned),
        isFavorite: Boolean(payload.isFavorite),
        isImportant: Boolean(payload.isImportant),
        color: (payload.color as string | undefined) || 'default',
        isArchived: Boolean(payload.isArchived),
        isTrashed: Boolean(payload.isTrashed),
        serialNumber: 0,
        lastOpenedAt: now,
        updatedAt: now,
        createdAt: now
      },
      offlineQueued: true
    };
  }

  if (endpoint.startsWith('/api/mind/folders')) {
    return {
      folder: {
        id: tempId,
        name: (payload.name as string | undefined) || 'New Folder',
        parentFolderId: (payload.parentFolderId as string | null | undefined) ?? null,
        color: (payload.color as string | undefined) || '#8b5cf6',
        icon: (payload.icon as string | undefined) || 'folder',
        orderIndex: 0,
        isCollapsed: Boolean(payload.isCollapsed),
        noteCount: 0,
        createdAt: now
      },
      offlineQueued: true
    };
  }

  if (endpoint.startsWith('/api/planner/tasks')) {
    return {
      task: {
        id: tempId,
        title: (payload.title as string | undefined) || 'Offline Task',
        description: (payload.description as string | undefined) ?? (payload.notes as string | undefined) ?? '',
        notes: (payload.notes as string | undefined) ?? (payload.description as string | undefined) ?? '',
        status: (payload.status as string | undefined) || (payload.completed ? 'done' : 'todo'),
        completed: Boolean(payload.completed || payload.status === 'done'),
        priority: (payload.priority as string | undefined) || 'medium',
        kind: (payload.kind as string | undefined) || 'TEXT',
        dueDate: (payload.dueDate as string | undefined) ?? undefined,
        dueTime: (payload.dueTime as string | undefined) ?? (payload.startTime as string | undefined) ?? undefined,
        listId: (payload.listId as string | undefined) ?? undefined,
        tags: Array.isArray(payload.tags) ? payload.tags : [],
        subtasks: Array.isArray(payload.subtasks) ? payload.subtasks : [],
        createdAt: now,
        updatedAt: now
      },
      offlineQueued: true
    };
  }

  if (endpoint.startsWith('/api/assets/inventory')) {
    return {
      item: {
        id: tempId,
        assetTag: (payload.assetTag as string | null) ?? 'OFFLINE',
        locationId: (payload.locationId as string | null) ?? null,
        parentItemId: (payload.parentItemId as string | null) ?? null,
        isKit: Boolean(payload.isKit),
        itemName: (payload.itemName as string | undefined) || 'Offline Asset',
        brand: (payload.brand as string | null) ?? null,
        modelNumber: (payload.modelNumber as string | null) ?? null,
        serialNumber: (payload.serialNumber as string | null) ?? null,
        barcode: (payload.barcode as string | null) ?? null,
        category: (payload.category as string | undefined) || 'Other',
        labels: Array.isArray(payload.labels) ? payload.labels : [],
        customFields: Array.isArray(payload.customFields) ? payload.customFields : [],
        quantity: Number(payload.quantity ?? 1),
        minQuantity: Number(payload.minQuantity ?? 0),
        isConsumable: Boolean(payload.isConsumable),
        cost: payload.cost != null ? Number(payload.cost) : null,
        currentValue: payload.currentValue != null ? Number(payload.currentValue) : null,
        estimatedValue: Number(payload.currentValue ?? payload.cost ?? 0),
        currency: (payload.currency as string | undefined) || 'BDT',
        condition: (payload.condition as string | undefined) || 'good',
        status: (payload.status as string | undefined) || 'active',
        isInsured: Boolean(payload.isInsured),
        isFavorite: Boolean(payload.isFavorite),
        isLowStock: false,
        recallStatus: (payload.recallStatus as string | undefined) || 'none',
        purchaseDate: (payload.purchaseDate as string | null) ?? null,
        warrantyExpiry: (payload.warrantyExpiry as string | null) ?? null,
        warrantyDaysLeft: null,
        returnDeadline: null,
        returnDaysLeft: null,
        createdAt: now,
        updatedAt: now
      },
      offlineQueued: true
    };
  }

  if (endpoint.startsWith('/api/auth/profile')) {
    return {
      user: {
        ...payload
      },
      offlineQueued: true
    };
  }

  return {
    id: tempId,
    ...payload,
    offlineQueued: true,
    message: 'Saved offline — will sync automatically when online'
  };
}

export async function enqueueOfflineMutation(input: {
  method: 'POST' | 'PUT' | 'PATCH' | 'DELETE';
  endpoint: string;
  body?: unknown;
  domain: SyncDomain;
}): Promise<{ item: QueuedMutation; optimisticResponse: unknown }> {
  const queue = [...(await readQueue())];
  const tempId =
    input.method === 'POST'
      ? `offline_${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 7)}`
      : undefined;

  // Coalesce consecutive PUT/PATCH updates to the exact same resource endpoint
  if (
    (input.method === 'PUT' || input.method === 'PATCH') &&
    input.body &&
    typeof input.body === 'object' &&
    !Array.isArray(input.body)
  ) {
    const existingIdx = queue.findIndex(
      (q) => q.method === input.method && q.endpoint === input.endpoint
    );
    if (existingIdx !== -1) {
      const existing = queue[existingIdx];
      const mergedBody =
        existing.body && typeof existing.body === 'object' && !Array.isArray(existing.body)
          ? { ...(existing.body as Record<string, unknown>), ...(input.body as Record<string, unknown>) }
          : input.body;
      const updatedItem: QueuedMutation = {
        ...existing,
        body: mergedBody,
        createdAt: Date.now()
      };
      queue[existingIdx] = updatedItem;
      await writeQueue(queue);
      return {
        item: updatedItem,
        optimisticResponse: buildOptimisticOfflineResponse(
          input.method,
          input.endpoint,
          mergedBody,
          tempId || 'updated'
        )
      };
    }
  }

  const item: QueuedMutation = {
    id:
      typeof crypto !== 'undefined' && crypto.randomUUID
        ? crypto.randomUUID()
        : `q_${Date.now()}_${Math.random().toString(36).slice(2, 7)}`,
    method: input.method,
    endpoint: input.endpoint,
    body: input.body,
    domain: input.domain,
    tempId,
    createdAt: Date.now(),
    retries: 0
  };

  queue.push(item);
  await writeQueue(queue);

  return {
    item,
    optimisticResponse: buildOptimisticOfflineResponse(
      input.method,
      input.endpoint,
      input.body,
      tempId || item.id
    )
  };
}

function replaceTempIdsInString(value: string, idMap: Map<string, string>): string {
  let result = value;
  for (const [tempId, serverId] of idMap.entries()) {
    if (result.includes(tempId)) {
      result = result.split(tempId).join(serverId);
    }
  }
  return result;
}

function replaceTempIdsInBody(body: unknown, idMap: Map<string, string>): unknown {
  if (idMap.size === 0 || body === undefined || body === null) return body;
  if (typeof body === 'string') return replaceTempIdsInString(body, idMap);
  if (Array.isArray(body)) return body.map((item) => replaceTempIdsInBody(item, idMap));
  if (typeof body === 'object') {
    const next: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(body as Record<string, unknown>)) {
      next[k] = replaceTempIdsInBody(v, idMap);
    }
    return next;
  }
  return body;
}

function extractCreatedServerId(payload: any): string | undefined {
  const data = payload?.data ?? payload;
  if (!data || typeof data !== 'object') return undefined;
  return (
    data?.note?.id ||
    data?.task?.id ||
    data?.folder?.id ||
    data?.list?.id ||
    data?.account?.id ||
    data?.transaction?.id ||
    data?.budget?.id ||
    data?.bill?.id ||
    data?.loan?.id ||
    data?.id
  );
}

const BATCH_CHUNK_SIZE = 25;
const VERSION_CHECK_COOLDOWN_MS = 60_000;
const REMOTE_POLL_BASE_MS = 90_000;

let lastKnownVersions: Partial<Record<SyncDomain, string>> = {};
let versionsEtag: string | null = null;
let lastVersionCheckAt = 0;

export function resetRemoteSyncVersions(): void {
  lastKnownVersions = {};
  versionsEtag = null;
  lastVersionCheckAt = 0;
}

export function applyKnownRemoteVersions(rawVersions: unknown): void {
  if (!rawVersions || typeof rawVersions !== 'object') return;
  const v = rawVersions as Record<string, unknown>;
  for (const domain of ['planner', 'mind', 'finance', 'profile'] as const) {
    if (typeof v[domain] === 'string' && v[domain]) {
      lastKnownVersions[domain] = v[domain] as string;
    }
  }
}

export async function checkRemoteSyncVersions(force = false): Promise<SyncDomain[]> {
  if (typeof window === 'undefined' || typeof navigator !== 'undefined' && !navigator.onLine) {
    return [];
  }
  if (!force && typeof document !== 'undefined' && document.visibilityState !== 'visible') {
    return [];
  }
  const token = typeof localStorage !== 'undefined' ? localStorage.getItem('ls_token') : null;
  if (!token) {
    return [];
  }
  const now = Date.now();
  if (!force && now - lastVersionCheckAt < VERSION_CHECK_COOLDOWN_MS) {
    return [];
  }
  lastVersionCheckAt = now;

  try {
    const headers = new Headers({ Authorization: `Bearer ${token}` });
    if (versionsEtag) {
      headers.set('If-None-Match', versionsEtag);
    }

    const res = await fetch('/api/sync/versions', {
      method: 'GET',
      headers,
      cache: 'no-store'
    });

    if (res.status === 304 || !res.ok) {
      return [];
    }

    const nextEtag = res.headers.get('ETag');
    if (nextEtag) {
      versionsEtag = nextEtag;
    }

    const json = await res.json().catch(() => null);
    const versions = (json?.data?.versions ?? json?.versions) as Record<string, unknown> | undefined;
    if (!versions || typeof versions !== 'object') {
      return [];
    }

    const hadBaseline = Object.keys(lastKnownVersions).length > 0;
    const changedDomains: SyncDomain[] = [];

    for (const domain of ['planner', 'mind', 'finance', 'profile'] as const) {
      const nextVal = versions[domain];
      if (typeof nextVal !== 'string' || !nextVal) continue;
      if (hadBaseline && lastKnownVersions[domain] && lastKnownVersions[domain] !== nextVal) {
        changedDomains.push(domain);
      }
      lastKnownVersions[domain] = nextVal;
    }

    if (changedDomains.length > 0) {
      window.dispatchEvent(
        new CustomEvent('lifesolver:sync_flushed', { detail: { domains: changedDomains } })
      );
      broadcastCrossTab({ type: 'QUERY_INVALIDATE', domains: changedDomains });
    }

    return changedDomains;
  } catch {
    return [];
  }
}

export async function flushOfflineQueue(): Promise<{ synced: number; remaining: number }> {
  if (typeof navigator !== 'undefined' && !navigator.onLine) {
    const current = await readQueue();
    return { synced: 0, remaining: current.length };
  }
  if (isFlushing) {
    const current = await readQueue();
    return { synced: 0, remaining: current.length };
  }

  const queue = [...(await readQueue())];
  if (queue.length === 0) {
    return { synced: 0, remaining: 0 };
  }

  isFlushing = true;
  emitState({ isSyncing: true, lastError: null });

  const idMap = new Map<string, string>();
  const touchedDomains = new Set<SyncDomain>();
  let synced = 0;

  try {
    // Primary path: batched replay via POST /api/sync/batch (1 request for up to 25 ops)
    let useSingleFallback = false;

    while (queue.length > 0 && !useSingleFallback) {
      if (typeof navigator !== 'undefined' && !navigator.onLine) {
        break;
      }

      const batchSlice = queue.slice(0, BATCH_CHUNK_SIZE);
      const token = typeof localStorage !== 'undefined' ? localStorage.getItem('ls_token') : null;
      const headers = new Headers({ 'Content-Type': 'application/json' });
      if (token) headers.set('Authorization', `Bearer ${token}`);

      try {
        const res = await fetch('/api/sync/batch', {
          method: 'POST',
          headers,
          body: JSON.stringify({
            operations: batchSlice.map((op) => ({
              opId: op.id,
              method: op.method,
              path: replaceTempIdsInString(op.endpoint, idMap),
              body: op.body !== undefined ? replaceTempIdsInBody(op.body, idMap) : undefined,
              tempId: op.tempId
            }))
          })
        });

        if (res.status === 404) {
          useSingleFallback = true;
          break;
        }
        if (res.status === 401) {
          emitState({ lastError: 'Sign in again to sync queued offline changes' });
          break;
        }
        if (res.status >= 500) {
          emitState({ lastError: `Server error (${res.status})` });
          break;
        }

        const json = await res.json().catch(() => null);
        const batchData = json?.data ?? json;
        const results = Array.isArray(batchData?.results) ? batchData.results : null;
        if (!results) {
          useSingleFallback = true;
          break;
        }

        if (batchData?.idMap && typeof batchData.idMap === 'object') {
          for (const [k, v] of Object.entries(batchData.idMap as Record<string, unknown>)) {
            if (typeof v === 'string' && v.length > 0) {
              idMap.set(k, v);
            }
          }
        }

        if (batchData?.versions) {
          applyKnownRemoteVersions(batchData.versions);
        }

        let stopLoop = false;
        for (let i = 0; i < batchSlice.length; i++) {
          const item = batchSlice[i];
          const r = results[i] as { ok?: boolean; status?: number; serverId?: string; error?: string } | undefined;

          if (r?.ok) {
            if (item.tempId && r.serverId) {
              idMap.set(item.tempId, r.serverId);
            }
            queue.shift();
            synced += 1;
            touchedDomains.add(item.domain);
          } else {
            const st = r?.status ?? 500;
            if (st === 401) {
              emitState({ lastError: 'Sign in again to sync queued offline changes' });
              stopLoop = true;
              break;
            }
            if (st >= 500) {
              item.retries += 1;
              item.lastError = r?.error || `Server error (${st})`;
              emitState({ lastError: item.lastError });
              stopLoop = true;
              break;
            }
            // Non-retryable 4xx -> drop poisoned item so queue never stalls
            queue.shift();
            emitState({ lastError: r?.error || `Dropped invalid offline change (${st})` });
          }
        }

        if (stopLoop) break;
      } catch {
        emitState({ lastError: 'Network unreachable' });
        break;
      }
    }

    // Fallback single-op replay (only if /api/sync/batch returned 404 on an older backend)
    while (useSingleFallback && queue.length > 0) {
      if (typeof navigator !== 'undefined' && !navigator.onLine) {
        break;
      }

      const item = queue[0];
      const token = typeof localStorage !== 'undefined' ? localStorage.getItem('ls_token') : null;
      const resolvedEndpoint = replaceTempIdsInString(item.endpoint, idMap);
      const resolvedBody = replaceTempIdsInBody(item.body, idMap);

      const headers = new Headers();
      if (token) headers.set('Authorization', `Bearer ${token}`);
      if (resolvedBody !== undefined) headers.set('Content-Type', 'application/json');

      try {
        const res = await fetch(resolvedEndpoint, {
          method: item.method,
          headers,
          body: resolvedBody !== undefined ? JSON.stringify(resolvedBody) : undefined
        });

        if (res.status === 401) {
          emitState({ lastError: 'Sign in again to sync queued offline changes' });
          break;
        }

        if (res.status >= 500) {
          item.retries += 1;
          item.lastError = `Server error (${res.status})`;
          emitState({ lastError: item.lastError });
          break;
        }

        if (res.status >= 400) {
          queue.shift();
          emitState({ lastError: `Dropped invalid offline change (${res.status})` });
          continue;
        }

        const json = await res.json().catch(() => null);
        if (item.tempId) {
          const serverId = extractCreatedServerId(json);
          if (serverId) {
            idMap.set(item.tempId, serverId);
          }
        }

        queue.shift();
        synced += 1;
        touchedDomains.add(item.domain);
      } catch {
        item.retries += 1;
        item.lastError = 'Network unreachable';
        break;
      }
    }

    // Rewrite any remaining queued items with discovered server IDs
    if (idMap.size > 0 && queue.length > 0) {
      for (const rem of queue) {
        rem.endpoint = replaceTempIdsInString(rem.endpoint, idMap);
        rem.body = replaceTempIdsInBody(rem.body, idMap);
      }
    }

    await writeQueue(queue);

    if (synced > 0) {
      if (typeof navigator !== 'undefined' && navigator.onLine) {
        // Versions from batch keep baseline current so this device doesn't immediately refetch its own writes
      }
      emitState({ lastSyncedAt: Date.now() });
      const domains = Array.from(touchedDomains);
      if (typeof window !== 'undefined') {
        window.dispatchEvent(new CustomEvent('lifesolver:sync_flushed', { detail: { domains } }));
      }
      broadcastCrossTab({ type: 'QUERY_INVALIDATE', domains });
    }

    return { synced, remaining: queue.length };
  } finally {
    isFlushing = false;
    emitState({ isSyncing: false });
  }
}

export async function clearOfflineSyncQueue(): Promise<void> {
  await writeQueue([]);
}

export function initOfflineSyncLifecycle(): void {
  if (initialized || typeof window === 'undefined') return;
  initialized = true;

  void readQueue().then((q) => {
    if (q.length > 0 && navigator.onLine) {
      void flushOfflineQueue().then(() => checkRemoteSyncVersions(true));
    } else if (navigator.onLine) {
      void checkRemoteSyncVersions(true);
    }
  });

  window.addEventListener('online', () => {
    emitState({ isOnline: true, lastError: null });
    void flushOfflineQueue().then(() => checkRemoteSyncVersions(true));
  });

  window.addEventListener('offline', () => {
    emitState({ isOnline: false });
  });

  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible' && navigator.onLine) {
      void flushOfflineQueue().then(() => checkRemoteSyncVersions());
    }
  });

  // Periodic jittered batch sync (~45-55s), zero calls when queue is empty
  const jitterMs = Math.floor(Math.random() * 10_000);
  window.setInterval(() => {
    if (navigator.onLine && state.pendingCount > 0 && !isFlushing) {
      void flushOfflineQueue();
    }
  }, 45_000 + jitterMs);

  // Foreground multi-device version check (~90-105s, 0 D1 queries & 0 calls when backgrounded)
  const pollJitterMs = Math.floor(Math.random() * 15_000);
  window.setInterval(() => {
    if (
      typeof document !== 'undefined' &&
      document.visibilityState === 'visible' &&
      navigator.onLine &&
      !isFlushing
    ) {
      void checkRemoteSyncVersions();
    }
  }, REMOTE_POLL_BASE_MS + pollJitterMs);

  subscribeCrossTab((msg) => {
    if (msg.type === 'QUEUE_UPDATED') {
      cachedQueue = null;
      void readQueue();
    }
  });
}

export function getOfflineSyncState(): OfflineSyncState {
  return state;
}

export function useOfflineSyncState(): OfflineSyncState & { syncNow: () => Promise<void> } {
  const [snap, setSnap] = useState<OfflineSyncState>(state);

  useEffect(() => {
    initOfflineSyncLifecycle();
    setSnap(state);
    const listener = (next: OfflineSyncState) => setSnap(next);
    stateListeners.add(listener);
    return () => {
      stateListeners.delete(listener);
    };
  }, []);

  return {
    ...snap,
    syncNow: async () => {
      await flushOfflineQueue();
    }
  };
}
