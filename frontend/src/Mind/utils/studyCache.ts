import { createStore, del, get, keys, set } from 'idb-keyval';
import type {
  FlashcardItem,
  McqItem,
  McqStats,
  MindCounts,
  NoteFolder,
  NoteItem,
  StudyCanvasData,
  StudyPageData,
} from '../types';

const draftStore = createStore('lifesolver-study-drafts-v1', 'drafts');
const mediaStore = createStore('lifesolver-study-media-v1', 'media');
const vaultStore = createStore('lifesolver-study-vault-v1', 'vault');

export const IDB_MEDIA_PREFIX = 'idb://';
export const LOCAL_MEDIA_PREFIX = 'local://';
export const LOCAL_ID_PREFIX = 'local_';
export const CLOUD_CANVAS_MAX_BYTES = 900_000;

export type MindSyncStatus = 'synced' | 'pendingSync' | 'offline' | 'localOnly';

export interface PendingSyncOp {
  id: string;
  entity: 'note' | 'folder' | 'flashcard' | 'mcq';
  action:
    | 'create'
    | 'update'
    | 'delete'
    | 'batch'
    | 'emptyTrash'
    | 'review'
    | 'attempt';
  targetId?: string;
  payload?: unknown;
  createdAt: number;
  retries: number;
  lastError?: string;
}

export interface StudySyncStatusSnapshot {
  status: MindSyncStatus;
  pendingCount: number;
  lastSyncedAt: number | null;
  lastLocalWriteAt: number | null;
  lastError: string | null;
}

export interface StudyVaultBackup {
  schemaVersion: 1;
  exportedAt: string;
  ownerId: string;
  notes: NoteItem[];
  folders: NoteFolder[];
  flashcards: FlashcardItem[];
  mcqs: McqItem[];
  pendingSyncOps: PendingSyncOp[];
}

const LS_FALLBACK_PREFIX = 'ls_mind_vault_v1::';

function readImageUri(im: { dataUrl?: string; src?: string }): string {
  return (im.dataUrl || im.src || '').trim();
}

export function isLocalOnlyId(id: string | null | undefined): boolean {
  return Boolean(id && id.startsWith(LOCAL_ID_PREFIX));
}

export function generateLocalId(prefix = 'item'): string {
  const rand =
    typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function'
      ? crypto.randomUUID().slice(0, 12)
      : Math.random().toString(36).slice(2, 14);
  return `${LOCAL_ID_PREFIX}${prefix}_${Date.now()}_${rand}`;
}

export function getActiveMindOwnerId(): string {
  try {
    const raw =
      localStorage.getItem('ls_user') || localStorage.getItem('user') || '';
    if (raw) {
      const parsed = JSON.parse(raw) as { id?: string; email?: string };
      if (parsed?.id) return String(parsed.id);
      if (parsed?.email) return String(parsed.email);
    }
  } catch {
    // Ignore storage/parse errors
  }
  return 'local';
}

export function hasAuthToken(): boolean {
  try {
    return Boolean(localStorage.getItem('ls_token')?.trim());
  } catch {
    return false;
  }
}

export function isNetworkOnline(): boolean {
  if (typeof navigator === 'undefined') return true;
  return navigator.onLine !== false;
}

function vaultKey(ownerId: string | null | undefined, bucket: string): string {
  return `${ownerId || 'local'}::${bucket}`;
}

function lsGet<T>(key: string): T | null {
  try {
    if (typeof localStorage === 'undefined') return null;
    const raw = localStorage.getItem(`${LS_FALLBACK_PREFIX}${key}`);
    if (!raw) return null;
    return JSON.parse(raw) as T;
  } catch {
    return null;
  }
}

function lsSet<T>(key: string, value: T): void {
  try {
    if (typeof localStorage === 'undefined') return;
    localStorage.setItem(`${LS_FALLBACK_PREFIX}${key}`, JSON.stringify(value));
  } catch {
    // Ignore quota errors on fallback; IndexedDB is the primary durable store
  }
}

function lsDel(key: string): void {
  try {
    if (typeof localStorage === 'undefined') return;
    localStorage.removeItem(`${LS_FALLBACK_PREFIX}${key}`);
  } catch {
    // Ignore
  }
}

async function vaultRead<T>(key: string, fallback: T): Promise<T> {
  try {
    const fromIdb = await get<T>(key, vaultStore);
    if (fromIdb !== undefined && fromIdb !== null) {
      return fromIdb;
    }
  } catch {
    // Fall through to localStorage fallback
  }
  const fromLs = lsGet<T>(key);
  return fromLs ?? fallback;
}

async function vaultWrite<T>(key: string, value: T): Promise<void> {
  let wroteIdb = false;
  try {
    await set(key, value, vaultStore);
    wroteIdb = true;
  } catch {
    // Fall back to localStorage below
  }
  if (!wroteIdb) {
    lsSet(key, value);
  }
}

// ── Sync Status Pub/Sub ────────────────────────────────────────────

type SyncListener = (snapshot: StudySyncStatusSnapshot) => void;
const syncListeners = new Set<SyncListener>();
let latestSyncSnapshot: StudySyncStatusSnapshot = {
  status: 'localOnly',
  pendingCount: 0,
  lastSyncedAt: null,
  lastLocalWriteAt: null,
  lastError: null,
};

export function getLatestSyncSnapshot(): StudySyncStatusSnapshot {
  return latestSyncSnapshot;
}

export function subscribeSyncStatus(listener: SyncListener): () => void {
  syncListeners.add(listener);
  listener(latestSyncSnapshot);
  return () => {
    syncListeners.delete(listener);
  };
}

function emitSyncSnapshot(next: StudySyncStatusSnapshot): void {
  latestSyncSnapshot = next;
  syncListeners.forEach((fn) => {
    try {
      fn(next);
    } catch {
      // Never break callers
    }
  });
}

function computeStatus(
  pendingCount: number,
  lastError: string | null,
): MindSyncStatus {
  if (!hasAuthToken()) return 'localOnly';
  if (!isNetworkOnline()) return pendingCount > 0 ? 'pendingSync' : 'offline';
  if (pendingCount > 0) return 'pendingSync';
  if (lastError) return 'offline';
  return 'synced';
}

export async function refreshSyncStatusSnapshot(
  ownerId?: string | null,
  overrides?: Partial<Pick<StudySyncStatusSnapshot, 'lastSyncedAt' | 'lastLocalWriteAt' | 'lastError'>>,
): Promise<StudySyncStatusSnapshot> {
  const owner = ownerId || getActiveMindOwnerId();
  const queue = await loadPendingSyncOps(owner);
  const metaKey = vaultKey(owner, 'sync_meta');
  const prevMeta = await vaultRead<{
    lastSyncedAt: number | null;
    lastLocalWriteAt: number | null;
    lastError: string | null;
  }>(metaKey, {
    lastSyncedAt: null,
    lastLocalWriteAt: null,
    lastError: null,
  });
  const merged = {
    lastSyncedAt:
      overrides?.lastSyncedAt !== undefined
        ? overrides.lastSyncedAt
        : prevMeta.lastSyncedAt,
    lastLocalWriteAt:
      overrides?.lastLocalWriteAt !== undefined
        ? overrides.lastLocalWriteAt
        : prevMeta.lastLocalWriteAt,
    lastError:
      overrides?.lastError !== undefined
        ? overrides.lastError
        : prevMeta.lastError,
  };
  await vaultWrite(metaKey, merged);
  const snapshot: StudySyncStatusSnapshot = {
    status: computeStatus(queue.length, merged.lastError),
    pendingCount: queue.length,
    ...merged,
  };
  emitSyncSnapshot(snapshot);
  return snapshot;
}

// ── Durable Vault CRUD (Notes, Folders, Flashcards, MCQs, Sync Queue) ──

export async function loadLocalNotes(
  ownerId?: string | null,
): Promise<NoteItem[]> {
  return vaultRead<NoteItem[]>(vaultKey(ownerId || getActiveMindOwnerId(), 'notes'), []);
}

export async function saveLocalNotes(
  notes: NoteItem[],
  ownerId?: string | null,
): Promise<void> {
  const owner = ownerId || getActiveMindOwnerId();
  await vaultWrite(vaultKey(owner, 'notes'), notes);
  await refreshSyncStatusSnapshot(owner, { lastLocalWriteAt: Date.now() });
}

export async function upsertLocalNote(
  note: NoteItem,
  ownerId?: string | null,
): Promise<NoteItem[]> {
  const owner = ownerId || getActiveMindOwnerId();
  const current = await loadLocalNotes(owner);
  const idx = current.findIndex((n) => n.id === note.id);
  const next =
    idx >= 0
      ? current.map((n, i) => (i === idx ? note : n))
      : [note, ...current];
  await saveLocalNotes(next, owner);
  return next;
}

export async function deleteLocalNote(
  id: string,
  ownerId?: string | null,
): Promise<NoteItem[]> {
  const owner = ownerId || getActiveMindOwnerId();
  const current = await loadLocalNotes(owner);
  const next = current.filter((n) => n.id !== id);
  await saveLocalNotes(next, owner);
  return next;
}

export async function loadLocalFolders(
  ownerId?: string | null,
): Promise<NoteFolder[]> {
  return vaultRead<NoteFolder[]>(
    vaultKey(ownerId || getActiveMindOwnerId(), 'folders'),
    [],
  );
}

export async function saveLocalFolders(
  folders: NoteFolder[],
  ownerId?: string | null,
): Promise<void> {
  const owner = ownerId || getActiveMindOwnerId();
  await vaultWrite(vaultKey(owner, 'folders'), folders);
  await refreshSyncStatusSnapshot(owner, { lastLocalWriteAt: Date.now() });
}

export async function upsertLocalFolder(
  folder: NoteFolder,
  ownerId?: string | null,
): Promise<NoteFolder[]> {
  const owner = ownerId || getActiveMindOwnerId();
  const current = await loadLocalFolders(owner);
  const idx = current.findIndex((f) => f.id === folder.id);
  const next =
    idx >= 0
      ? current.map((f, i) => (i === idx ? folder : f))
      : [...current, folder];
  await saveLocalFolders(next, owner);
  return next;
}

export async function loadLocalFlashcards(
  ownerId?: string | null,
): Promise<FlashcardItem[]> {
  return vaultRead<FlashcardItem[]>(
    vaultKey(ownerId || getActiveMindOwnerId(), 'flashcards'),
    [],
  );
}

export async function saveLocalFlashcards(
  flashcards: FlashcardItem[],
  ownerId?: string | null,
): Promise<void> {
  const owner = ownerId || getActiveMindOwnerId();
  await vaultWrite(vaultKey(owner, 'flashcards'), flashcards);
  await refreshSyncStatusSnapshot(owner, { lastLocalWriteAt: Date.now() });
}

export async function loadLocalMcqs(
  ownerId?: string | null,
): Promise<McqItem[]> {
  return vaultRead<McqItem[]>(
    vaultKey(ownerId || getActiveMindOwnerId(), 'mcqs'),
    [],
  );
}

export async function saveLocalMcqs(
  mcqs: McqItem[],
  ownerId?: string | null,
): Promise<void> {
  const owner = ownerId || getActiveMindOwnerId();
  await vaultWrite(vaultKey(owner, 'mcqs'), mcqs);
  await refreshSyncStatusSnapshot(owner, { lastLocalWriteAt: Date.now() });
}

export async function loadPendingSyncOps(
  ownerId?: string | null,
): Promise<PendingSyncOp[]> {
  return vaultRead<PendingSyncOp[]>(
    vaultKey(ownerId || getActiveMindOwnerId(), 'sync_queue'),
    [],
  );
}

export async function savePendingSyncOps(
  ops: PendingSyncOp[],
  ownerId?: string | null,
): Promise<void> {
  const owner = ownerId || getActiveMindOwnerId();
  await vaultWrite(vaultKey(owner, 'sync_queue'), ops);
  const metaKey = vaultKey(owner, 'sync_meta');
  const prevMeta = await vaultRead<{
    lastSyncedAt: number | null;
    lastLocalWriteAt: number | null;
    lastError: string | null;
  }>(metaKey, {
    lastSyncedAt: null,
    lastLocalWriteAt: null,
    lastError: null,
  });
  emitSyncSnapshot({
    status: computeStatus(ops.length, prevMeta.lastError),
    pendingCount: ops.length,
    ...prevMeta,
  });
}

export async function enqueuePendingSyncOp(
  op: Omit<PendingSyncOp, 'id' | 'createdAt' | 'retries'>,
  ownerId?: string | null,
): Promise<PendingSyncOp> {
  const owner = ownerId || getActiveMindOwnerId();
  const current = await loadPendingSyncOps(owner);
  const entry: PendingSyncOp = {
    ...op,
    id: generateLocalId('op'),
    createdAt: Date.now(),
    retries: 0,
  };

  // Coalesce consecutive updates on the same entity/id to keep queue lean
  const next =
    op.action === 'update' && op.targetId
      ? current.map((existing) => {
          if (
            existing.entity === op.entity &&
            existing.action === 'update' &&
            existing.targetId === op.targetId &&
            typeof existing.payload === 'object' &&
            existing.payload !== null &&
            typeof op.payload === 'object' &&
            op.payload !== null
          ) {
            return {
              ...existing,
              payload: {
                ...(existing.payload as Record<string, unknown>),
                ...(op.payload as Record<string, unknown>),
              },
              createdAt: entry.createdAt,
            };
          }
          return existing;
        })
      : current;

  const coalesced =
    op.action === 'update' &&
    op.targetId &&
    current.some(
      (e) =>
        e.entity === op.entity &&
        e.action === 'update' &&
        e.targetId === op.targetId,
    );

  const finalQueue = coalesced ? next : [...next, entry];
  await savePendingSyncOps(finalQueue, owner);
  return entry;
}

export async function remapLocalNoteId(
  oldId: string,
  newId: string,
  ownerId?: string | null,
): Promise<void> {
  if (!oldId || !newId || oldId === newId) return;
  const owner = ownerId || getActiveMindOwnerId();

  const notes = await loadLocalNotes(owner);
  const nextNotes = notes.map((n) => (n.id === oldId ? { ...n, id: newId } : n));
  await vaultWrite(vaultKey(owner, 'notes'), nextNotes);

  const draft = await loadStudyDraft(owner, oldId);
  if (draft) {
    await saveStudyDraft(owner, newId, { ...draft, noteId: newId });
    await clearStudyDraft(owner, oldId);
  }

  const queue = await loadPendingSyncOps(owner);
  const nextQueue = queue.map((op) => {
    if (op.entity === 'note' && op.targetId === oldId) {
      return { ...op, targetId: newId };
    }
    return op;
  });
  await vaultWrite(vaultKey(owner, 'sync_queue'), nextQueue);
}

export function computeLocalCounts(
  notes: NoteItem[],
  mcqs: McqItem[],
  flashcards: FlashcardItem[],
): MindCounts {
  const active = notes.filter((n) => !n.isTrashed && !n.isArchived);
  const importantNotes = active.filter((n) => n.isImportant).length;
  const importantMcqs = mcqs.filter((m) => m.isImportant).length;
  const todayIso = new Date().toISOString().slice(0, 10);
  const dueFlashcards = flashcards.filter(
    (c) => c.isDue || (c.nextReviewDate || '').slice(0, 10) <= todayIso,
  ).length;
  return {
    all: active.length,
    notes: active.filter((n) => n.noteType !== 'study_canvas').length,
    study: active.filter((n) => n.noteType === 'study_canvas').length,
    pinned: active.filter((n) => n.isPinned).length,
    favorites: active.filter((n) => n.isFavorite).length,
    important: importantNotes + importantMcqs,
    importantNotes,
    importantMcqs,
    mcqs: mcqs.length,
    archived: notes.filter((n) => n.isArchived && !n.isTrashed).length,
    trash: notes.filter((n) => n.isTrashed).length,
    dueFlashcards,
  };
}

export function computeLocalSubjects(notes: NoteItem[]): string[] {
  const set = new Set<string>();
  for (const n of notes) {
    const s = n.studySubject?.trim();
    if (s && !n.isTrashed) set.add(s);
  }
  return Array.from(set).sort((a, b) => a.localeCompare(b));
}

export function computeLocalMcqStats(mcqs: McqItem[]): McqStats {
  const total = mcqs.length;
  const important = mcqs.filter((m) => m.isImportant).length;
  const totalAttempts = mcqs.reduce((acc, m) => acc + (m.attemptsCount || 0), 0);
  const totalCorrect = mcqs.reduce((acc, m) => acc + (m.correctCount || 0), 0);
  const accuracyPct =
    totalAttempts > 0 ? Math.round((totalCorrect / totalAttempts) * 100) : 0;
  return { total, important, accuracyPct };
}

export function mergeByIdKeepingLocal<T extends { id: string }>(
  remote: T[],
  local: T[],
  protectedLocalIds: Set<string>,
): T[] {
  const localMap = new Map<string, T>();
  for (const item of local) {
    localMap.set(item.id, item);
  }
  const seen = new Set<string>();
  const merged: T[] = [];

  // Keep any brand-new local-only records or items with pending updates
  for (const item of local) {
    if (isLocalOnlyId(item.id) || protectedLocalIds.has(item.id)) {
      merged.push(item);
      seen.add(item.id);
    }
  }
  for (const item of remote) {
    if (seen.has(item.id)) continue;
    merged.push(item);
    seen.add(item.id);
  }
  return merged;
}

// ── Export / Import Full Local Backup ──────────────────────────────

export async function exportStudyVaultBackup(
  ownerId?: string | null,
): Promise<StudyVaultBackup> {
  const owner = ownerId || getActiveMindOwnerId();
  const [notes, folders, flashcards, mcqs, pendingSyncOps] = await Promise.all([
    loadLocalNotes(owner),
    loadLocalFolders(owner),
    loadLocalFlashcards(owner),
    loadLocalMcqs(owner),
    loadPendingSyncOps(owner),
  ]);
  return {
    schemaVersion: 1,
    exportedAt: new Date().toISOString(),
    ownerId: owner,
    notes,
    folders,
    flashcards,
    mcqs,
    pendingSyncOps,
  };
}

export async function downloadStudyVaultBackup(
  ownerId?: string | null,
): Promise<boolean> {
  try {
    const backup = await exportStudyVaultBackup(ownerId);
    const blob = new Blob([JSON.stringify(backup, null, 2)], {
      type: 'application/json',
    });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `lifesolver-mind-backup-${new Date().toISOString().slice(0, 10)}.json`;
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);
    return true;
  } catch {
    return false;
  }
}

export async function importStudyVaultBackup(
  raw: string | Partial<StudyVaultBackup>,
  ownerId?: string | null,
): Promise<{ notes: number; folders: number; flashcards: number; mcqs: number }> {
  const owner = ownerId || getActiveMindOwnerId();
  const parsed = (
    typeof raw === 'string' ? JSON.parse(raw) : raw
  ) as Partial<StudyVaultBackup>;

  const mergeLists = <T extends { id: string }>(existing: T[], incoming: T[]) => {
    const map = new Map<string, T>();
    for (const item of existing) map.set(item.id, item);
    for (const item of incoming) map.set(item.id, item);
    return Array.from(map.values());
  };

  const [curNotes, curFolders, curCards, curMcqs] = await Promise.all([
    loadLocalNotes(owner),
    loadLocalFolders(owner),
    loadLocalFlashcards(owner),
    loadLocalMcqs(owner),
  ]);

  const inNotes = Array.isArray(parsed.notes) ? parsed.notes : [];
  const inFolders = Array.isArray(parsed.folders) ? parsed.folders : [];
  const inCards = Array.isArray(parsed.flashcards) ? parsed.flashcards : [];
  const inMcqs = Array.isArray(parsed.mcqs) ? parsed.mcqs : [];

  await Promise.all([
    saveLocalNotes(mergeLists(curNotes, inNotes), owner),
    saveLocalFolders(mergeLists(curFolders, inFolders), owner),
    saveLocalFlashcards(mergeLists(curCards, inCards), owner),
    saveLocalMcqs(mergeLists(curMcqs, inMcqs), owner),
  ]);

  return {
    notes: inNotes.length,
    folders: inFolders.length,
    flashcards: inCards.length,
    mcqs: inMcqs.length,
  };
}

export async function listStoredVaultKeys(): Promise<string[]> {
  try {
    const allKeys = await keys(vaultStore);
    return allKeys.map((k) => String(k));
  } catch {
    return [];
  }
}

// ── Existing Draft & Media Store API (Preserved + Fallback) ────────

export interface StudyDraftSnapshot {
  noteId: string | null;
  title: string;
  studySubject: string;
  isImportant: boolean;
  markedSnippet: string;
  activePageIndex: number;
  darkPaper: boolean;
  darkBackdrop: boolean;
  sourcePdfName?: string;
  sourcePdfUrl?: string;
  sourcePdfPageCount?: number;
  pages: StudyPageData[];
  savedAt: number;
  pendingCloudSync: boolean;
}

export async function requestPersistentStorage(): Promise<boolean> {
  try {
    if (typeof navigator === 'undefined' || !navigator.storage?.persist) {
      return false;
    }
    const already = await navigator.storage.persisted?.();
    if (already) return true;
    return await navigator.storage.persist();
  } catch {
    return false;
  }
}

export function getDraftKey(
  ownerId: string | null | undefined,
  noteId: string | null,
): string {
  return `${ownerId || 'guest'}::${noteId || 'new'}`;
}

export async function saveStudyDraft(
  ownerId: string | null | undefined,
  noteId: string | null,
  draft: StudyDraftSnapshot,
): Promise<void> {
  const key = getDraftKey(ownerId, noteId);
  try {
    await set(key, draft, draftStore);
  } catch {
    // Fallback to localStorage for tiny text-only drafts if IndexedDB is blocked
    try {
      const approx = JSON.stringify(draft).length;
      if (approx < 500_000) {
        lsSet(`draft::${key}`, draft);
      }
    } catch {
      // Ignore quota errors
    }
  }
}

export async function loadStudyDraft(
  ownerId: string | null | undefined,
  noteId: string | null,
): Promise<StudyDraftSnapshot | null> {
  const key = getDraftKey(ownerId, noteId);
  try {
    const found = await get<StudyDraftSnapshot>(key, draftStore);
    if (found) return found;
  } catch {
    // Fall through to localStorage fallback
  }
  return lsGet<StudyDraftSnapshot>(`draft::${key}`);
}

export async function clearStudyDraft(
  ownerId: string | null | undefined,
  noteId: string | null,
): Promise<void> {
  const key = getDraftKey(ownerId, noteId);
  try {
    await del(key, draftStore);
  } catch {
    // Ignore storage errors
  }
  lsDel(`draft::${key}`);
}

export async function saveStudyMedia(
  mediaId: string,
  dataUrl: string,
): Promise<void> {
  try {
    await set(mediaId, dataUrl, mediaStore);
  } catch {
    // Media blobs can exceed 5MB localStorage ceiling; skip fallback silently
  }
}

export async function loadStudyMedia(mediaId: string): Promise<string | null> {
  try {
    const val = await get<string>(mediaId, mediaStore);
    return val ?? null;
  } catch {
    return null;
  }
}

export async function hydrateCanvasPages(pages: StudyPageData[]): Promise<{
  pages: StudyPageData[];
  missingMediaCount: number;
}> {
  let missingMediaCount = 0;
  const hydratedPages = await Promise.all(
    pages.map(async (page) => {
      const hasRefs = page.images.some((im) => {
        const uri = readImageUri(im);
        return uri.startsWith(IDB_MEDIA_PREFIX) || (!im.dataUrl && Boolean(im.src));
      });
      if (!hasRefs) return page;

      const nextImages = await Promise.all(
        page.images.map(async (im) => {
          const uri = readImageUri(im);
          if (uri.startsWith(IDB_MEDIA_PREFIX)) {
            const mediaId = uri.slice(IDB_MEDIA_PREFIX.length);
            const resolved = await loadStudyMedia(mediaId);
            if (!resolved) {
              missingMediaCount += 1;
              return im;
            }
            return { ...im, dataUrl: resolved, src: resolved };
          }
          if (!im.dataUrl && uri) {
            return { ...im, dataUrl: uri, src: uri };
          }
          return im;
        }),
      );
      return { ...page, images: nextImages };
    }),
  );

  return { pages: hydratedPages, missingMediaCount };
}

/**
 * Keeps Cloudflare D1 payloads safely under row size limits by uploading inline
 * base64 images to R2 cloud storage when available and falling back to device IndexedDB (`idb://`).
 */
export async function dehydrateCanvasForCloud(
  canvasData: StudyCanvasData,
  optionsOrMaxBytes?:
    | number
    | {
        maxBytes?: number;
        alwaysUploadInlineMedia?: boolean;
        uploadImage?: (dataUrl: string, id: string) => Promise<string | null>;
      },
): Promise<{ payload: StudyCanvasData; slimmed: boolean }> {
  const opts =
    typeof optionsOrMaxBytes === 'number'
      ? { maxBytes: optionsOrMaxBytes }
      : (optionsOrMaxBytes ?? {});
  const maxBytes = opts.maxBytes ?? CLOUD_CANVAS_MAX_BYTES;
  const alwaysUpload = Boolean(opts.alwaysUploadInlineMedia && opts.uploadImage);
  const serializedLen = JSON.stringify(canvasData).length;
  if (serializedLen <= maxBytes && !alwaysUpload) {
    return { payload: canvasData, slimmed: false };
  }

  let didSlim = false;
  const nextPages = await Promise.all(
    canvasData.pages.map(async (page) => {
      const hasInlineData = page.images.some((im) =>
        readImageUri(im).startsWith('data:'),
      );
      if (!hasInlineData) return page;

      const nextImages = await Promise.all(
        page.images.map(async (im) => {
          const uri = readImageUri(im);
          if (!uri.startsWith('data:')) return im;
          await saveStudyMedia(im.id, uri);
          if (opts.uploadImage) {
            try {
              const remoteUrl = await opts.uploadImage(uri, im.id);
              if (
                remoteUrl &&
                (remoteUrl.startsWith('https://') ||
                  remoteUrl.startsWith('http://') ||
                  remoteUrl.startsWith('/cdn/'))
              ) {
                didSlim = true;
                return { ...im, dataUrl: remoteUrl, src: remoteUrl };
              }
            } catch {
              // Fallback below if offline or upload failed
            }
          }
          if (serializedLen > maxBytes) {
            didSlim = true;
            return {
              ...im,
              dataUrl: `${IDB_MEDIA_PREFIX}${im.id}`,
              src: `${IDB_MEDIA_PREFIX}${im.id}`,
            };
          }
          return { ...im, dataUrl: uri, src: uri };
        }),
      );
      return { ...page, images: nextImages };
    }),
  );

  return {
    payload: {
      ...canvasData,
      pages: nextPages,
    },
    slimmed: didSlim,
  };
}
