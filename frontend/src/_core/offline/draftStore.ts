import { createStore, del, get, set } from 'idb-keyval';

const draftStore = createStore('lifesolver-offline-db-v1', 'drafts');
const LS_FALLBACK_PREFIX = 'ls_draft_v1:';

export interface StoredDraft<T = unknown> {
  key: string;
  data: T;
  updatedAt: number;
}

export async function saveDraft<T>(key: string, data: T): Promise<void> {
  const payload: StoredDraft<T> = {
    key,
    data,
    updatedAt: Date.now()
  };

  try {
    localStorage.setItem(`${LS_FALLBACK_PREFIX}${key}`, JSON.stringify(payload));
  } catch {
    // Ignore localStorage quota limits
  }

  try {
    await set(key, payload, draftStore);
  } catch {
    // Ignore IDB restrictions
  }
}

export async function loadDraft<T>(key: string): Promise<StoredDraft<T> | null> {
  let lsDraft: StoredDraft<T> | null = null;
  try {
    const raw = localStorage.getItem(`${LS_FALLBACK_PREFIX}${key}`);
    if (raw) {
      lsDraft = JSON.parse(raw) as StoredDraft<T>;
    }
  } catch {
    lsDraft = null;
  }

  try {
    const idbDraft = await get<StoredDraft<T>>(key, draftStore);
    if (idbDraft && lsDraft) {
      return idbDraft.updatedAt >= lsDraft.updatedAt ? idbDraft : lsDraft;
    }
    return idbDraft ?? lsDraft;
  } catch {
    return lsDraft;
  }
}

export async function clearDraft(key: string): Promise<void> {
  try {
    localStorage.removeItem(`${LS_FALLBACK_PREFIX}${key}`);
  } catch {
    // Ignore
  }
  try {
    await del(key, draftStore);
  } catch {
    // Ignore
  }
}
