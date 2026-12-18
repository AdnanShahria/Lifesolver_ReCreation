import { useEffect, useState } from 'react';
import { createStore, get, set } from 'idb-keyval';
import { broadcastCrossTab, subscribeCrossTab } from './crossTabSync';

export type SyncDomain = 'planner' | 'mind' | 'finance' | 'profile';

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
    endpoint.includes('/orbitmail')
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
    while (queue.length > 0) {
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
          // Drop non-retryable 4xx so a single invalid mutation never stalls the outbox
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

    await writeQueue(queue);

    if (synced > 0) {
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
      void flushOfflineQueue();
    }
  });

  window.addEventListener('online', () => {
    emitState({ isOnline: true, lastError: null });
    void flushOfflineQueue();
  });

  window.addEventListener('offline', () => {
    emitState({ isOnline: false });
  });

  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'visible' && navigator.onLine) {
      void flushOfflineQueue();
    }
  });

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
