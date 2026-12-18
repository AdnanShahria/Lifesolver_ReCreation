import { createStore, del, get, set } from 'idb-keyval';
import type { PersistedClient, Persister } from '@tanstack/react-query-persist-client';

const queryCacheStore = createStore('lifesolver-offline-db-v1', 'query-cache');
const QUERY_CACHE_KEY = 'rq-cache-v1';

let lastPersistWrite: Promise<void> = Promise.resolve();

export const idbPersister: Persister = {
  persistClient: async (client: PersistedClient) => {
    lastPersistWrite = lastPersistWrite
      .then(() => set(QUERY_CACHE_KEY, client, queryCacheStore))
      .catch(() => {
        // Fail gracefully if browser blocks IndexedDB writes (e.g., private mode)
      });
    return lastPersistWrite;
  },
  restoreClient: async () => {
    try {
      const cached = await get<PersistedClient>(QUERY_CACHE_KEY, queryCacheStore);
      return cached ?? undefined;
    } catch {
      return undefined;
    }
  },
  removeClient: async () => {
    try {
      await del(QUERY_CACHE_KEY, queryCacheStore);
    } catch {
      // Ignore storage cleanup errors
    }
  }
};

export async function clearOfflineQueryCache(): Promise<void> {
  try {
    await del(QUERY_CACHE_KEY, queryCacheStore);
  } catch {
    // Ignore
  }
}

export async function requestPersistentStorage(): Promise<boolean> {
  try {
    if (typeof navigator === 'undefined' || !navigator.storage?.persist) {
      return false;
    }
    const alreadyPersisted = await navigator.storage.persisted?.();
    if (alreadyPersisted) return true;
    return await navigator.storage.persist();
  } catch {
    return false;
  }
}

export interface StorageHealthInfo {
  usageBytes: number;
  quotaBytes: number;
  usageMb: number;
  quotaMb: number;
  persisted: boolean;
}

export async function getStorageEstimate(): Promise<StorageHealthInfo> {
  let usageBytes = 0;
  let quotaBytes = 0;
  let persisted = false;

  try {
    if (typeof navigator !== 'undefined' && navigator.storage) {
      if (navigator.storage.estimate) {
        const est = await navigator.storage.estimate();
        usageBytes = Number(est.usage ?? 0);
        quotaBytes = Number(est.quota ?? 0);
      }
      if (navigator.storage.persisted) {
        persisted = Boolean(await navigator.storage.persisted());
      }
    }
  } catch {
    // Ignore restricted storage APIs
  }

  return {
    usageBytes,
    quotaBytes,
    usageMb: Math.round((usageBytes / (1024 * 1024)) * 10) / 10,
    quotaMb: Math.round((quotaBytes / (1024 * 1024)) * 10) / 10,
    persisted
  };
}
