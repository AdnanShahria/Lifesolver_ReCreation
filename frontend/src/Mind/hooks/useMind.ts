import { useEffect, useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api } from '../../_core/api';
import {
  computeLocalCounts,
  computeLocalMcqStats,
  computeLocalSubjects,
  deleteLocalNote,
  enqueuePendingSyncOp,
  generateLocalId,
  getActiveMindOwnerId,
  getLatestSyncSnapshot,
  hasAuthToken,
  isLocalOnlyId,
  isNetworkOnline,
  loadLocalFlashcards,
  loadLocalFolders,
  loadLocalMcqs,
  loadLocalNotes,
  loadPendingSyncOps,
  mergeByIdKeepingLocal,
  refreshSyncStatusSnapshot,
  remapLocalNoteId,
  requestPersistentStorage,
  saveLocalFlashcards,
  saveLocalFolders,
  saveLocalMcqs,
  saveLocalNotes,
  savePendingSyncOps,
  subscribeSyncStatus,
  upsertLocalFolder,
  upsertLocalNote,
  type PendingSyncOp,
  type StudySyncStatusSnapshot,
} from '../utils/studyCache';
import type {
  BatchNoteAction,
  CreateNoteInput,
  FlashcardItem,
  McqItem,
  McqStats,
  MindCounts,
  MindView,
  NoteFolder,
  NoteItem,
  UpdateNoteInput,
} from '../types';

export const MIND_KEYS = {
  all: ['mind'] as const,
  notes: (params?: Record<string, string | undefined>) =>
    ['mind', 'notes', params ?? {}] as const,
  noteDetail: (id: string) => ['mind', 'note', id] as const,
  folders: () => ['mind', 'folders'] as const,
  flashcards: (params?: Record<string, string | undefined>) =>
    ['mind', 'flashcards', params ?? {}] as const,
  mcqs: (params?: Record<string, string | undefined>) =>
    ['mind', 'mcqs', params ?? {}] as const,
};

const EMPTY_COUNTS: MindCounts = {
  all: 0,
  notes: 0,
  study: 0,
  pinned: 0,
  favorites: 0,
  important: 0,
  importantNotes: 0,
  importantMcqs: 0,
  mcqs: 0,
  archived: 0,
  trash: 0,
  dueFlashcards: 0,
};

export interface NotesQueryResult {
  notes: NoteItem[];
  counts: MindCounts;
  subjects: string[];
}

export interface McqsQueryResult {
  mcqs: McqItem[];
  parts: string[];
  stats: McqStats;
}

function toBackendNotesView(view: MindView): string {
  if (view === 'cards' || view === 'mcq') return 'all';
  return view;
}

function filterLocalNotes(
  allNotes: NoteItem[],
  filters: {
    view?: MindView;
    folderId?: string | null;
    search?: string;
    studySubject?: string | null;
  },
): NoteItem[] {
  const view = toBackendNotesView(filters.view ?? 'all');
  const q = (filters.search || '').trim().toLowerCase();
  const folderId = filters.folderId ?? null;
  const subject = (filters.studySubject || '').trim();

  return allNotes
    .filter((n) => {
      if (view === 'trash') return n.isTrashed;
      if (n.isTrashed) return false;
      if (view === 'archived') return n.isArchived;
      if (n.isArchived) return false;

      if (folderId && n.folderId !== folderId) return false;
      if (subject && n.studySubject !== subject) return false;

      if (view === 'notes' && n.noteType === 'study_canvas') return false;
      if (view === 'study' && n.noteType !== 'study_canvas') return false;
      if (view === 'pinned' && !n.isPinned) return false;
      if (view === 'favorites' && !n.isFavorite) return false;
      if (view === 'important' && !n.isImportant) return false;

      if (q) {
        const hay = `${n.title} ${n.content} ${n.studySubject || ''} ${(n.tags || []).join(' ')}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      return true;
    })
    .sort((a, b) => {
      if (a.isPinned !== b.isPinned) return a.isPinned ? -1 : 1;
      return (b.updatedAt || '').localeCompare(a.updatedAt || '');
    });
}

function canAttemptRemote(): boolean {
  return hasAuthToken() && isNetworkOnline();
}

async function getPendingIdsForEntity(
  ownerId: string,
  entity: PendingSyncOp['entity'],
): Promise<Set<string>> {
  const ops = await loadPendingSyncOps(ownerId);
  const ids = new Set<string>();
  for (const op of ops) {
    if (op.entity === entity && op.targetId) ids.add(op.targetId);
  }
  return ids;
}

let isFlushingQueue = false;

/**
 * Replays queued local-first mutations opportunistically when the backend is reachable.
 * Never deletes local data on failure.
 */
export async function flushMindSyncQueue(
  ownerId?: string | null,
): Promise<{ synced: number; remaining: number }> {
  if (isFlushingQueue || !canAttemptRemote()) {
    const owner = ownerId || getActiveMindOwnerId();
    const ops = await loadPendingSyncOps(owner);
    await refreshSyncStatusSnapshot(owner);
    return { synced: 0, remaining: ops.length };
  }

  isFlushingQueue = true;
  const owner = ownerId || getActiveMindOwnerId();
  let synced = 0;

  try {
    const queue = await loadPendingSyncOps(owner);
    if (queue.length === 0) {
      await refreshSyncStatusSnapshot(owner, { lastError: null });
      return { synced: 0, remaining: 0 };
    }

    const remaining: PendingSyncOp[] = [];
    for (let i = 0; i < queue.length; i += 1) {
      const op = queue[i];
      try {
        if (op.entity === 'note') {
          if (op.action === 'create') {
            const res = await api.post<{ note: NoteItem }>(
              '/api/mind/notes',
              op.payload as CreateNoteInput,
            );
            if (res?.note?.id && op.targetId) {
              await remapLocalNoteId(op.targetId, res.note.id, owner);
              // Update remaining queued ops referencing the old temp ID
              for (let j = i + 1; j < queue.length; j += 1) {
                if (queue[j].entity === 'note' && queue[j].targetId === op.targetId) {
                  queue[j] = { ...queue[j], targetId: res.note.id };
                }
              }
            }
          } else if (op.action === 'update' && op.targetId) {
            if (!isLocalOnlyId(op.targetId)) {
              await api.put<{ note: NoteItem }>(
                `/api/mind/notes/${op.targetId}`,
                op.payload as UpdateNoteInput,
              );
            }
          } else if (op.action === 'delete' && op.targetId) {
            if (!isLocalOnlyId(op.targetId)) {
              await api.delete(`/api/mind/notes/${op.targetId}`);
            }
          } else if (op.action === 'batch') {
            await api.post('/api/mind/notes/batch', op.payload);
          } else if (op.action === 'emptyTrash') {
            await api.post('/api/mind/notes/trash/empty', {});
          }
        } else if (op.entity === 'folder') {
          if (op.action === 'create') {
            await api.post('/api/mind/folders', op.payload);
          } else if (op.action === 'update' && op.targetId && !isLocalOnlyId(op.targetId)) {
            await api.put(`/api/mind/folders/${op.targetId}`, op.payload);
          } else if (op.action === 'delete' && op.targetId && !isLocalOnlyId(op.targetId)) {
            await api.delete(`/api/mind/folders/${op.targetId}`);
          }
        } else if (op.entity === 'flashcard') {
          if (op.action === 'create') {
            await api.post('/api/mind/flashcards', op.payload);
          } else if (op.action === 'review' && op.targetId && !isLocalOnlyId(op.targetId)) {
            await api.post(`/api/mind/flashcards/${op.targetId}/review`, op.payload);
          } else if (op.action === 'delete' && op.targetId && !isLocalOnlyId(op.targetId)) {
            await api.delete(`/api/mind/flashcards/${op.targetId}`);
          }
        } else if (op.entity === 'mcq') {
          if (op.action === 'create') {
            await api.post('/api/mind/mcqs', op.payload);
          } else if (op.action === 'update' && op.targetId && !isLocalOnlyId(op.targetId)) {
            await api.put(`/api/mind/mcqs/${op.targetId}`, op.payload);
          } else if (op.action === 'attempt' && op.targetId && !isLocalOnlyId(op.targetId)) {
            await api.post(`/api/mind/mcqs/${op.targetId}/attempt`, op.payload);
          } else if (op.action === 'delete' && op.targetId && !isLocalOnlyId(op.targetId)) {
            await api.delete(`/api/mind/mcqs/${op.targetId}`);
          }
        }
        synced += 1;
      } catch (err) {
        const message = err instanceof Error ? err.message : 'Sync failed';
        remaining.push({
          ...op,
          retries: op.retries + 1,
          lastError: message,
        });
      }
    }

    await savePendingSyncOps(remaining, owner);
    await refreshSyncStatusSnapshot(owner, {
      lastSyncedAt: synced > 0 ? Date.now() : undefined,
      lastError: remaining.length > 0 ? remaining[0].lastError ?? 'Offline' : null,
    });
    return { synced, remaining: remaining.length };
  } finally {
    isFlushingQueue = false;
  }
}

export function useMindSyncStatus(): StudySyncStatusSnapshot & {
  syncNow: () => Promise<void>;
} {
  const queryClient = useQueryClient();
  const [snapshot, setSnapshot] = useState<StudySyncStatusSnapshot>(() =>
    getLatestSyncSnapshot(),
  );

  useEffect(() => {
    void requestPersistentStorage();
    void refreshSyncStatusSnapshot();
    const unsubscribe = subscribeSyncStatus(setSnapshot);

    const handleOnline = () => {
      void flushMindSyncQueue().then((res) => {
        if (res.synced > 0) {
          void queryClient.invalidateQueries({ queryKey: MIND_KEYS.all });
        }
      });
    };
    const handleOffline = () => {
      void refreshSyncStatusSnapshot(undefined, { lastError: 'Device is offline' });
    };

    window.addEventListener('online', handleOnline);
    window.addEventListener('offline', handleOffline);
    return () => {
      unsubscribe();
      window.removeEventListener('online', handleOnline);
      window.removeEventListener('offline', handleOffline);
    };
  }, [queryClient]);

  const syncNow = async () => {
    await flushMindSyncQueue();
    await queryClient.invalidateQueries({ queryKey: MIND_KEYS.all });
  };

  return { ...snapshot, syncNow };
}

export function useMindNotes(filters: {
  view?: MindView;
  folderId?: string | null;
  search?: string;
  studySubject?: string | null;
}) {
  const backendView = toBackendNotesView(filters.view ?? 'all');
  const queryParams = {
    view: backendView,
    folderId: filters.folderId ?? undefined,
    search: filters.search?.trim() || undefined,
    studySubject: filters.studySubject?.trim() || undefined,
  };

  return useQuery<NotesQueryResult>({
    queryKey: MIND_KEYS.notes(queryParams),
    queryFn: async () => {
      const owner = getActiveMindOwnerId();
      const [localNotes, localMcqs, localCards] = await Promise.all([
        loadLocalNotes(owner),
        loadLocalMcqs(owner),
        loadLocalFlashcards(owner),
      ]);

      if (!canAttemptRemote()) {
        await refreshSyncStatusSnapshot(owner);
        return {
          notes: filterLocalNotes(localNotes, filters),
          counts: computeLocalCounts(localNotes, localMcqs, localCards),
          subjects: computeLocalSubjects(localNotes),
        };
      }

      try {
        const sp = new URLSearchParams();
        sp.set('view', backendView);
        sp.set('lite', '1');
        if (filters.folderId) sp.set('folderId', filters.folderId);
        if (filters.search?.trim()) sp.set('search', filters.search.trim());
        if (filters.studySubject?.trim()) {
          sp.set('studySubject', filters.studySubject.trim());
        }
        const res = await api.get<NotesQueryResult>(`/api/mind/notes?${sp.toString()}`);
        const remoteNotes = Array.isArray(res?.notes) ? res.notes : [];
        const pendingIds = await getPendingIdsForEntity(owner, 'note');
        const mergedView = mergeByIdKeepingLocal(
          remoteNotes,
          filterLocalNotes(localNotes, filters),
          pendingIds,
        );

        // Cache unfiltered 'all' snapshot durably to IndexedDB
        if (
          backendView === 'all' &&
          !filters.folderId &&
          !filters.search?.trim() &&
          !filters.studySubject?.trim()
        ) {
          const mergedAll = mergeByIdKeepingLocal(remoteNotes, localNotes, pendingIds);
          await saveLocalNotes(mergedAll, owner);
        }

        await refreshSyncStatusSnapshot(owner, {
          lastSyncedAt: Date.now(),
          lastError: null,
        });

        return {
          notes: mergedView,
          counts: res?.counts ?? computeLocalCounts(localNotes, localMcqs, localCards),
          subjects: Array.isArray(res?.subjects)
            ? res.subjects
            : computeLocalSubjects(localNotes),
        };
      } catch (err) {
        const msg = err instanceof Error ? err.message : 'Remote unreachable';
        await refreshSyncStatusSnapshot(owner, { lastError: msg });
        return {
          notes: filterLocalNotes(localNotes, filters),
          counts: computeLocalCounts(localNotes, localMcqs, localCards),
          subjects: computeLocalSubjects(localNotes),
        };
      }
    },
    staleTime: 20_000,
    retry: false,
  });
}

export async function fetchMindNoteDetail(
  queryClient: ReturnType<typeof useQueryClient>,
  noteId: string,
): Promise<NoteItem | null> {
  const owner = getActiveMindOwnerId();
  const localNotes = await loadLocalNotes(owner);
  const localMatch = localNotes.find((n) => n.id === noteId) ?? null;

  if (!canAttemptRemote() || isLocalOnlyId(noteId)) {
    return localMatch;
  }

  try {
    const remote = await queryClient.fetchQuery({
      queryKey: MIND_KEYS.noteDetail(noteId),
      queryFn: async () => {
        const res = await api.get<{ note: NoteItem }>(`/api/mind/notes/${noteId}`);
        return res.note;
      },
      staleTime: 60_000,
    });
    if (remote?.id) {
      const pendingIds = await getPendingIdsForEntity(owner, 'note');
      if (!pendingIds.has(remote.id)) {
        await upsertLocalNote(remote, owner);
      }
    }
    return remote ?? localMatch;
  } catch {
    return localMatch;
  }
}

export function useMindFolders() {
  return useQuery<NoteFolder[]>({
    queryKey: MIND_KEYS.folders(),
    queryFn: async () => {
      const owner = getActiveMindOwnerId();
      const localFolders = await loadLocalFolders(owner);
      if (!canAttemptRemote()) return localFolders;

      try {
        const res = await api.get<{ folders: NoteFolder[] }>('/api/mind/folders');
        const remote = Array.isArray(res?.folders) ? res.folders : [];
        const pendingIds = await getPendingIdsForEntity(owner, 'folder');
        const merged = mergeByIdKeepingLocal(remote, localFolders, pendingIds);
        await saveLocalFolders(merged, owner);
        return merged;
      } catch {
        return localFolders;
      }
    },
    staleTime: 30_000,
    retry: false,
  });
}

export function useFlashcards(filters?: { dueOnly?: boolean; deckName?: string | null }) {
  const params = {
    dueOnly: filters?.dueOnly ? '1' : undefined,
    deckName: filters?.deckName || undefined,
  };

  return useQuery<FlashcardItem[]>({
    queryKey: MIND_KEYS.flashcards(params),
    queryFn: async () => {
      const owner = getActiveMindOwnerId();
      const localCards = await loadLocalFlashcards(owner);
      const applyFilter = (items: FlashcardItem[]) => {
        const todayIso = new Date().toISOString().slice(0, 10);
        return items.filter((c) => {
          if (filters?.deckName && c.deckName !== filters.deckName) return false;
          if (filters?.dueOnly) {
            return c.isDue || (c.nextReviewDate || '').slice(0, 10) <= todayIso;
          }
          return true;
        });
      };

      if (!canAttemptRemote()) return applyFilter(localCards);

      try {
        const sp = new URLSearchParams();
        if (filters?.dueOnly) sp.set('dueOnly', '1');
        if (filters?.deckName) sp.set('deckName', filters.deckName);
        const qs = sp.toString();
        const res = await api.get<{ flashcards: FlashcardItem[] }>(
          `/api/mind/flashcards${qs ? `?${qs}` : ''}`,
        );
        const remote = Array.isArray(res?.flashcards) ? res.flashcards : [];
        const pendingIds = await getPendingIdsForEntity(owner, 'flashcard');
        if (!filters?.dueOnly && !filters?.deckName) {
          const merged = mergeByIdKeepingLocal(remote, localCards, pendingIds);
          await saveLocalFlashcards(merged, owner);
          return merged;
        }
        return mergeByIdKeepingLocal(remote, applyFilter(localCards), pendingIds);
      } catch {
        return applyFilter(localCards);
      }
    },
    staleTime: 20_000,
    retry: false,
  });
}

export function useMcqs(filters?: {
  partName?: string;
  subject?: string;
  importantOnly?: boolean;
  search?: string;
}) {
  const params = {
    partName: filters?.partName || undefined,
    subject: filters?.subject || undefined,
    importantOnly: filters?.importantOnly ? '1' : undefined,
    search: filters?.search?.trim() || undefined,
  };

  return useQuery<McqsQueryResult>({
    queryKey: MIND_KEYS.mcqs(params),
    queryFn: async () => {
      const owner = getActiveMindOwnerId();
      const localMcqs = await loadLocalMcqs(owner);
      const applyFilter = (items: McqItem[]): McqsQueryResult => {
        const q = (filters?.search || '').trim().toLowerCase();
        const filtered = items.filter((m) => {
          if (filters?.partName && m.partName !== filters.partName) return false;
          if (filters?.subject && m.subject !== filters.subject) return false;
          if (filters?.importantOnly && !m.isImportant) return false;
          if (q) {
            const hay = `${m.question} ${m.subject} ${m.partName} ${m.explanation}`.toLowerCase();
            if (!hay.includes(q)) return false;
          }
          return true;
        });
        const parts = Array.from(
          new Set(items.map((m) => m.partName).filter(Boolean)),
        );
        return {
          mcqs: filtered,
          parts,
          stats: computeLocalMcqStats(filtered),
        };
      };

      if (!canAttemptRemote()) return applyFilter(localMcqs);

      try {
        const sp = new URLSearchParams();
        if (filters?.partName) sp.set('partName', filters.partName);
        if (filters?.subject) sp.set('subject', filters.subject);
        if (filters?.importantOnly) sp.set('importantOnly', '1');
        if (filters?.search?.trim()) sp.set('search', filters.search.trim());
        const qs = sp.toString();
        const res = await api.get<McqsQueryResult>(`/api/mind/mcqs${qs ? `?${qs}` : ''}`);
        const remote = Array.isArray(res?.mcqs) ? res.mcqs : [];
        const pendingIds = await getPendingIdsForEntity(owner, 'mcq');
        if (
          !filters?.partName &&
          !filters?.subject &&
          !filters?.importantOnly &&
          !filters?.search?.trim()
        ) {
          const merged = mergeByIdKeepingLocal(remote, localMcqs, pendingIds);
          await saveLocalMcqs(merged, owner);
          return {
            mcqs: merged,
            parts: Array.isArray(res?.parts)
              ? res.parts
              : Array.from(new Set(merged.map((m) => m.partName).filter(Boolean))),
            stats: res?.stats ?? computeLocalMcqStats(merged),
          };
        }
        const merged = mergeByIdKeepingLocal(remote, applyFilter(localMcqs).mcqs, pendingIds);
        return {
          mcqs: merged,
          parts: Array.isArray(res?.parts)
            ? res.parts
            : Array.from(new Set(merged.map((m) => m.partName).filter(Boolean))),
          stats: res?.stats ?? computeLocalMcqStats(merged),
        };
      } catch {
        return applyFilter(localMcqs);
      }
    },
    staleTime: 20_000,
    retry: false,
  });
}

export interface UploadedStudyFile {
  key: string;
  name: string;
  mimeType: string;
  size: number;
  url: string;
  storage: 'r2' | 'inline-client';
}

export async function uploadStudyFile(
  file: File,
  opts?: { folderId?: string | null; noteId?: string | null },
): Promise<UploadedStudyFile | null> {
  if (!canAttemptRemote()) return null;
  try {
    const token = localStorage.getItem('ls_token');
    const formData = new FormData();
    formData.append('file', file);
    if (opts?.folderId) {
      formData.append('folderId', opts.folderId);
    }
    if (opts?.noteId) {
      formData.append('noteId', opts.noteId);
    }

    const headers = new Headers();
    if (token) {
      headers.set('Authorization', `Bearer ${token}`);
    }

    const res = await fetch('/api/mind/files/upload', {
      method: 'POST',
      headers,
      body: formData,
    });

    if (!res.ok) {
      return null;
    }

    const json = (await res.json().catch(() => null)) as
      | { ok?: boolean; data?: { file?: UploadedStudyFile }; file?: UploadedStudyFile }
      | null;

    const uploaded = json?.data?.file ?? json?.file ?? null;
    return uploaded ?? null;
  } catch {
    return null;
  }
}

export function useMindMutations() {
  const queryClient = useQueryClient();

  const invalidateMind = () => {
    queryClient.invalidateQueries({ queryKey: MIND_KEYS.all });
  };

  const createNote = useMutation({
    mutationFn: async (input: CreateNoteInput): Promise<NoteItem> => {
      const owner = getActiveMindOwnerId();
      const nowIso = new Date().toISOString();
      const localNote: NoteItem = {
        id: generateLocalId('note'),
        folderId: input.folderId ?? null,
        title: input.title ?? '',
        content: input.content ?? '',
        noteType: input.noteType ?? 'note',
        checklist: input.checklist ?? [],
        canvasData: input.canvasData ?? null,
        paperPattern: input.paperPattern ?? 'none',
        paperColor: input.paperColor ?? '#FFFFFF',
        studySubject: input.studySubject ?? null,
        aiSummary: input.aiSummary ?? null,
        markedSnippet: input.markedSnippet ?? null,
        tags: input.tags ?? [],
        isPinned: input.isPinned ?? false,
        isFavorite: input.isFavorite ?? false,
        isImportant: input.isImportant ?? false,
        color: input.color ?? 'default',
        isArchived: false,
        isTrashed: false,
        createdAt: nowIso,
        updatedAt: nowIso,
      };

      // Write durably to local IndexedDB FIRST
      await upsertLocalNote(localNote, owner);

      if (!canAttemptRemote()) {
        await enqueuePendingSyncOp(
          { entity: 'note', action: 'create', targetId: localNote.id, payload: input },
          owner,
        );
        return localNote;
      }

      try {
        const res = await api.post<{ note: NoteItem }>('/api/mind/notes', input);
        if (res?.note?.id) {
          await remapLocalNoteId(localNote.id, res.note.id, owner);
          await upsertLocalNote(res.note, owner);
          await refreshSyncStatusSnapshot(owner, {
            lastSyncedAt: Date.now(),
            lastError: null,
          });
          return res.note;
        }
        return localNote;
      } catch (err) {
        await enqueuePendingSyncOp(
          { entity: 'note', action: 'create', targetId: localNote.id, payload: input },
          owner,
        );
        await refreshSyncStatusSnapshot(owner, {
          lastError: err instanceof Error ? err.message : 'Saved locally (offline)',
        });
        return localNote;
      }
    },
    onSuccess: (created) => {
      if (created?.id) {
        queryClient.setQueryData(MIND_KEYS.noteDetail(created.id), created);
      }
      invalidateMind();
    },
  });

  const updateNote = useMutation({
    mutationFn: async ({
      id,
      data,
    }: {
      id: string;
      data: UpdateNoteInput;
    }): Promise<NoteItem> => {
      const owner = getActiveMindOwnerId();
      const currentNotes = await loadLocalNotes(owner);
      const existing = currentNotes.find((n) => n.id === id);
      const nowIso = new Date().toISOString();
      const mergedLocal: NoteItem = existing
        ? {
            ...existing,
            ...data,
            checklist:
              data.checklist === null
                ? []
                : (data.checklist ?? existing.checklist),
            updatedAt: nowIso,
          }
        : {
            id,
            folderId: data.folderId ?? null,
            title: data.title ?? '',
            content: data.content ?? '',
            noteType: data.noteType ?? 'note',
            checklist: data.checklist ?? [],
            canvasData: data.canvasData ?? null,
            paperPattern: data.paperPattern ?? 'none',
            paperColor: data.paperColor ?? '#FFFFFF',
            studySubject: data.studySubject ?? null,
            aiSummary: data.aiSummary ?? null,
            markedSnippet: data.markedSnippet ?? null,
            tags: data.tags ?? [],
            isPinned: data.isPinned ?? false,
            isFavorite: data.isFavorite ?? false,
            isImportant: data.isImportant ?? false,
            color: data.color ?? 'default',
            isArchived: data.isArchived ?? false,
            isTrashed: data.isTrashed ?? false,
            createdAt: nowIso,
            updatedAt: nowIso,
          };

      // Write durably to local IndexedDB FIRST — never revert on API error
      await upsertLocalNote(mergedLocal, owner);

      if (!canAttemptRemote() || isLocalOnlyId(id)) {
        await enqueuePendingSyncOp(
          { entity: 'note', action: 'update', targetId: id, payload: data },
          owner,
        );
        return mergedLocal;
      }

      try {
        const res = await api.put<{ note: NoteItem }>(`/api/mind/notes/${id}`, data);
        if (res?.note?.id) {
          await upsertLocalNote(res.note, owner);
          await refreshSyncStatusSnapshot(owner, {
            lastSyncedAt: Date.now(),
            lastError: null,
          });
          return res.note;
        }
        return mergedLocal;
      } catch (err) {
        await enqueuePendingSyncOp(
          { entity: 'note', action: 'update', targetId: id, payload: data },
          owner,
        );
        await refreshSyncStatusSnapshot(owner, {
          lastError: err instanceof Error ? err.message : 'Saved locally (offline)',
        });
        return mergedLocal;
      }
    },
    onMutate: async ({ id, data }) => {
      await queryClient.cancelQueries({ queryKey: ['mind', 'notes'] });
      queryClient.setQueriesData<NotesQueryResult>({ queryKey: ['mind', 'notes'] }, (old) => {
        if (!old) return old;
        return {
          ...old,
          notes: old.notes.map((n) =>
            n.id === id
              ? {
                  ...n,
                  ...data,
                  checklist: data.checklist === null ? [] : (data.checklist ?? n.checklist),
                  updatedAt: new Date().toISOString(),
                }
              : n,
          ),
        };
      });
    },
    onSuccess: (updated) => {
      if (updated?.id) {
        queryClient.setQueryData(MIND_KEYS.noteDetail(updated.id), updated);
      }
    },
    onSettled: invalidateMind,
  });

  const deleteNote = useMutation({
    mutationFn: async (id: string) => {
      const owner = getActiveMindOwnerId();
      await deleteLocalNote(id, owner);

      if (!canAttemptRemote() || isLocalOnlyId(id)) {
        if (!isLocalOnlyId(id)) {
          await enqueuePendingSyncOp(
            { entity: 'note', action: 'delete', targetId: id },
            owner,
          );
        }
        return { deleted: true, id };
      }

      try {
        return await api.delete<{ deleted: boolean; id: string }>(`/api/mind/notes/${id}`);
      } catch (err) {
        await enqueuePendingSyncOp(
          { entity: 'note', action: 'delete', targetId: id },
          owner,
        );
        await refreshSyncStatusSnapshot(owner, {
          lastError: err instanceof Error ? err.message : 'Deleted locally (offline)',
        });
        return { deleted: true, id };
      }
    },
    onMutate: async (id) => {
      await queryClient.cancelQueries({ queryKey: ['mind', 'notes'] });
      queryClient.setQueriesData<NotesQueryResult>({ queryKey: ['mind', 'notes'] }, (old) => {
        if (!old) return old;
        return { ...old, notes: old.notes.filter((n) => n.id !== id) };
      });
    },
    onSuccess: (res) => {
      if (res?.id) {
        queryClient.removeQueries({ queryKey: MIND_KEYS.noteDetail(res.id) });
      }
    },
    onSettled: invalidateMind,
  });

  const batchNotes = useMutation({
    mutationFn: async (payload: {
      noteIds: string[];
      action: BatchNoteAction;
      data?: Record<string, unknown>;
    }) => {
      const owner = getActiveMindOwnerId();
      const ids = new Set(payload.noteIds);
      const current = await loadLocalNotes(owner);
      const nowIso = new Date().toISOString();
      const next = current
        .filter((n) => !(payload.action === 'delete' && ids.has(n.id)))
        .map((n) => {
          if (!ids.has(n.id)) return n;
          switch (payload.action) {
            case 'pin':
              return { ...n, isPinned: true, updatedAt: nowIso };
            case 'unpin':
              return { ...n, isPinned: false, updatedAt: nowIso };
            case 'important':
              return { ...n, isImportant: true, updatedAt: nowIso };
            case 'unimportant':
              return { ...n, isImportant: false, updatedAt: nowIso };
            case 'archive':
              return { ...n, isArchived: true, updatedAt: nowIso };
            case 'unarchive':
              return { ...n, isArchived: false, updatedAt: nowIso };
            case 'trash':
              return { ...n, isTrashed: true, updatedAt: nowIso };
            case 'restore':
              return { ...n, isTrashed: false, updatedAt: nowIso };
            case 'move':
              return {
                ...n,
                folderId: (payload.data?.folderId as string | null | undefined) ?? null,
                updatedAt: nowIso,
              };
            case 'color':
              return {
                ...n,
                color: String(payload.data?.color ?? n.color),
                updatedAt: nowIso,
              };
            default:
              return n;
          }
        });
      await saveLocalNotes(next, owner);

      if (!canAttemptRemote()) {
        await enqueuePendingSyncOp(
          { entity: 'note', action: 'batch', payload },
          owner,
        );
        return { updated: payload.noteIds.length };
      }

      try {
        return await api.post<{ updated: number }>('/api/mind/notes/batch', payload);
      } catch {
        await enqueuePendingSyncOp(
          { entity: 'note', action: 'batch', payload },
          owner,
        );
        return { updated: payload.noteIds.length };
      }
    },
    onSuccess: invalidateMind,
  });

  const emptyTrash = useMutation({
    mutationFn: async () => {
      const owner = getActiveMindOwnerId();
      const current = await loadLocalNotes(owner);
      const deletedCount = current.filter((n) => n.isTrashed).length;
      await saveLocalNotes(current.filter((n) => !n.isTrashed), owner);

      if (!canAttemptRemote()) {
        await enqueuePendingSyncOp({ entity: 'note', action: 'emptyTrash' }, owner);
        return { deleted: deletedCount };
      }

      try {
        return await api.post<{ deleted: number }>('/api/mind/notes/trash/empty', {});
      } catch {
        await enqueuePendingSyncOp({ entity: 'note', action: 'emptyTrash' }, owner);
        return { deleted: deletedCount };
      }
    },
    onSuccess: invalidateMind,
  });

  const summarizeNote = useMutation({
    mutationFn: async ({ id, extraText }: { id: string; extraText?: string }) => {
      return api.post<{ summary: string; generatedBy: 'ai' | 'extractive'; note: NoteItem }>(
        `/api/mind/notes/${id}/summarize`,
        extraText ? { extraText } : {},
      );
    },
    onSuccess: invalidateMind,
  });

  const createFolder = useMutation({
    mutationFn: async (input: {
      name: string;
      parentFolderId?: string | null;
      color?: string;
      icon?: string;
    }): Promise<NoteFolder> => {
      const owner = getActiveMindOwnerId();
      const localFolder: NoteFolder = {
        id: generateLocalId('folder'),
        name: input.name,
        parentFolderId: input.parentFolderId ?? null,
        color: input.color ?? '#8b5cf6',
        icon: input.icon ?? 'folder',
        orderIndex: 0,
        isCollapsed: false,
        noteCount: 0,
        createdAt: new Date().toISOString(),
      };
      await upsertLocalFolder(localFolder, owner);

      if (!canAttemptRemote()) {
        await enqueuePendingSyncOp(
          { entity: 'folder', action: 'create', targetId: localFolder.id, payload: input },
          owner,
        );
        return localFolder;
      }

      try {
        const res = await api.post<{ folder: NoteFolder }>('/api/mind/folders', input);
        if (res?.folder?.id) {
          const all = await loadLocalFolders(owner);
          await saveLocalFolders(
            all.map((f) => (f.id === localFolder.id ? res.folder : f)),
            owner,
          );
          return res.folder;
        }
        return localFolder;
      } catch {
        await enqueuePendingSyncOp(
          { entity: 'folder', action: 'create', targetId: localFolder.id, payload: input },
          owner,
        );
        return localFolder;
      }
    },
    onSuccess: invalidateMind,
  });

  const updateFolder = useMutation({
    mutationFn: async ({
      id,
      data,
    }: {
      id: string;
      data: Partial<Pick<NoteFolder, 'name' | 'parentFolderId' | 'color' | 'icon' | 'isCollapsed'>>;
    }): Promise<NoteFolder> => {
      const owner = getActiveMindOwnerId();
      const current = await loadLocalFolders(owner);
      const existing = current.find((f) => f.id === id);
      const updatedLocal: NoteFolder = existing
        ? { ...existing, ...data }
        : {
            id,
            name: data.name ?? 'Folder',
            parentFolderId: data.parentFolderId ?? null,
            color: data.color ?? '#8b5cf6',
            icon: data.icon ?? 'folder',
            orderIndex: 0,
            isCollapsed: data.isCollapsed ?? false,
            createdAt: new Date().toISOString(),
          };
      await upsertLocalFolder(updatedLocal, owner);

      if (!canAttemptRemote() || isLocalOnlyId(id)) {
        await enqueuePendingSyncOp(
          { entity: 'folder', action: 'update', targetId: id, payload: data },
          owner,
        );
        return updatedLocal;
      }

      try {
        const res = await api.put<{ folder: NoteFolder }>(`/api/mind/folders/${id}`, data);
        if (res?.folder?.id) {
          await upsertLocalFolder(res.folder, owner);
          return res.folder;
        }
        return updatedLocal;
      } catch {
        await enqueuePendingSyncOp(
          { entity: 'folder', action: 'update', targetId: id, payload: data },
          owner,
        );
        return updatedLocal;
      }
    },
    onMutate: async ({ id, data }) => {
      await queryClient.cancelQueries({ queryKey: MIND_KEYS.folders() });
      const prev = queryClient.getQueryData<NoteFolder[]>(MIND_KEYS.folders());
      if (prev) {
        queryClient.setQueryData<NoteFolder[]>(
          MIND_KEYS.folders(),
          prev.map((f) => (f.id === id ? { ...f, ...data } : f)),
        );
      }
    },
    onSettled: invalidateMind,
  });

  const deleteFolder = useMutation({
    mutationFn: async (id: string) => {
      const owner = getActiveMindOwnerId();
      const current = await loadLocalFolders(owner);
      await saveLocalFolders(current.filter((f) => f.id !== id), owner);

      if (!canAttemptRemote() || isLocalOnlyId(id)) {
        if (!isLocalOnlyId(id)) {
          await enqueuePendingSyncOp(
            { entity: 'folder', action: 'delete', targetId: id },
            owner,
          );
        }
        return { deleted: true, id };
      }

      try {
        return await api.delete<{ deleted: boolean; id: string }>(`/api/mind/folders/${id}`);
      } catch {
        await enqueuePendingSyncOp(
          { entity: 'folder', action: 'delete', targetId: id },
          owner,
        );
        return { deleted: true, id };
      }
    },
    onSuccess: invalidateMind,
  });

  const createFlashcard = useMutation({
    mutationFn: async (input: {
      front: string;
      back: string;
      deckName?: string;
      noteId?: string | null;
    }): Promise<FlashcardItem> => {
      const owner = getActiveMindOwnerId();
      const localCard: FlashcardItem = {
        id: generateLocalId('card'),
        front: input.front,
        back: input.back,
        deckName: input.deckName ?? 'General',
        repetitions: 0,
        interval: 1,
        easeFactor: 2.5,
        nextReviewDate: new Date().toISOString().slice(0, 10),
        noteId: input.noteId ?? null,
        isDue: true,
        createdAt: new Date().toISOString(),
      };
      const cur = await loadLocalFlashcards(owner);
      await saveLocalFlashcards([localCard, ...cur], owner);

      if (!canAttemptRemote()) {
        await enqueuePendingSyncOp(
          { entity: 'flashcard', action: 'create', targetId: localCard.id, payload: input },
          owner,
        );
        return localCard;
      }

      try {
        const res = await api.post<{ flashcard: FlashcardItem }>('/api/mind/flashcards', input);
        if (res?.flashcard?.id) {
          const all = await loadLocalFlashcards(owner);
          await saveLocalFlashcards(
            all.map((c) => (c.id === localCard.id ? res.flashcard : c)),
            owner,
          );
          return res.flashcard;
        }
        return localCard;
      } catch {
        await enqueuePendingSyncOp(
          { entity: 'flashcard', action: 'create', targetId: localCard.id, payload: input },
          owner,
        );
        return localCard;
      }
    },
    onSuccess: invalidateMind,
  });

  const reviewFlashcard = useMutation({
    mutationFn: async ({ id, quality }: { id: string; quality: number }): Promise<FlashcardItem> => {
      const owner = getActiveMindOwnerId();
      const cur = await loadLocalFlashcards(owner);
      const existing = cur.find((c) => c.id === id);
      const nextDays = quality < 3 ? 1 : existing ? Math.max(1, Math.round(existing.interval * (existing.easeFactor || 2.5))) : 1;
      const nextDate = new Date(Date.now() + nextDays * 86_400_000).toISOString().slice(0, 10);
      const localUpdated: FlashcardItem = existing
        ? {
            ...existing,
            repetitions: quality < 3 ? 0 : existing.repetitions + 1,
            interval: nextDays,
            nextReviewDate: nextDate,
            isDue: quality < 3,
          }
        : {
            id,
            front: '',
            back: '',
            deckName: 'General',
            repetitions: 1,
            interval: nextDays,
            easeFactor: 2.5,
            nextReviewDate: nextDate,
            noteId: null,
            isDue: false,
            createdAt: new Date().toISOString(),
          };
      await saveLocalFlashcards(
        cur.map((c) => (c.id === id ? localUpdated : c)),
        owner,
      );

      if (!canAttemptRemote() || isLocalOnlyId(id)) {
        await enqueuePendingSyncOp(
          { entity: 'flashcard', action: 'review', targetId: id, payload: { quality } },
          owner,
        );
        return localUpdated;
      }

      try {
        const res = await api.post<{ flashcard: FlashcardItem }>(
          `/api/mind/flashcards/${id}/review`,
          { quality },
        );
        if (res?.flashcard?.id) {
          const all = await loadLocalFlashcards(owner);
          await saveLocalFlashcards(
            all.map((c) => (c.id === id ? res.flashcard : c)),
            owner,
          );
          return res.flashcard;
        }
        return localUpdated;
      } catch {
        await enqueuePendingSyncOp(
          { entity: 'flashcard', action: 'review', targetId: id, payload: { quality } },
          owner,
        );
        return localUpdated;
      }
    },
    onSuccess: invalidateMind,
  });

  const deleteFlashcard = useMutation({
    mutationFn: async (id: string) => {
      const owner = getActiveMindOwnerId();
      const cur = await loadLocalFlashcards(owner);
      await saveLocalFlashcards(cur.filter((c) => c.id !== id), owner);

      if (!canAttemptRemote() || isLocalOnlyId(id)) {
        if (!isLocalOnlyId(id)) {
          await enqueuePendingSyncOp(
            { entity: 'flashcard', action: 'delete', targetId: id },
            owner,
          );
        }
        return { deleted: true, id };
      }

      try {
        return await api.delete<{ deleted: boolean; id: string }>(`/api/mind/flashcards/${id}`);
      } catch {
        await enqueuePendingSyncOp(
          { entity: 'flashcard', action: 'delete', targetId: id },
          owner,
        );
        return { deleted: true, id };
      }
    },
    onSuccess: invalidateMind,
  });

  const createMcq = useMutation({
    mutationFn: async (input: {
      id?: string;
      partName: string;
      subject: string;
      question: string;
      options: string[];
      correctIndex: number;
      explanation?: string;
      isImportant?: boolean;
      noteId?: string | null;
    }): Promise<McqItem> => {
      const owner = getActiveMindOwnerId();
      const nowIso = new Date().toISOString();
      const localMcq: McqItem = {
        id: input.id || generateLocalId('mcq'),
        partName: input.partName,
        subject: input.subject,
        question: input.question,
        options: input.options,
        correctIndex: input.correctIndex,
        explanation: input.explanation ?? '',
        isImportant: input.isImportant ?? false,
        attemptsCount: 0,
        correctCount: 0,
        lastResult: null,
        noteId: input.noteId ?? null,
        createdAt: nowIso,
        updatedAt: nowIso,
      };
      const cur = await loadLocalMcqs(owner);
      await saveLocalMcqs([localMcq, ...cur], owner);

      if (!canAttemptRemote()) {
        await enqueuePendingSyncOp(
          { entity: 'mcq', action: 'create', targetId: localMcq.id, payload: input },
          owner,
        );
        return localMcq;
      }

      try {
        const res = await api.post<{ mcq: McqItem }>('/api/mind/mcqs', input);
        if (res?.mcq?.id) {
          const all = await loadLocalMcqs(owner);
          await saveLocalMcqs(
            all.map((m) => (m.id === localMcq.id ? res.mcq : m)),
            owner,
          );
          return res.mcq;
        }
        return localMcq;
      } catch {
        await enqueuePendingSyncOp(
          { entity: 'mcq', action: 'create', targetId: localMcq.id, payload: input },
          owner,
        );
        return localMcq;
      }
    },
    onSuccess: invalidateMind,
  });

  const importMcqs = useMutation({
    mutationFn: async (payload: unknown) => {
      return api.post<{ imported: number; mcqs: McqItem[] }>('/api/mind/mcqs/import', payload);
    },
    onSuccess: invalidateMind,
  });

  const updateMcq = useMutation({
    mutationFn: async ({
      id,
      data,
    }: {
      id: string;
      data: Partial<
        Pick<
          McqItem,
          'partName' | 'subject' | 'question' | 'options' | 'correctIndex' | 'explanation' | 'isImportant'
        >
      >;
    }): Promise<McqItem> => {
      const owner = getActiveMindOwnerId();
      const cur = await loadLocalMcqs(owner);
      const existing = cur.find((m) => m.id === id);
      const nowIso = new Date().toISOString();
      const localUpdated: McqItem = existing
        ? { ...existing, ...data, updatedAt: nowIso }
        : {
            id,
            partName: data.partName ?? 'Part 1',
            subject: data.subject ?? 'General',
            question: data.question ?? '',
            options: data.options ?? [],
            correctIndex: data.correctIndex ?? 0,
            explanation: data.explanation ?? '',
            isImportant: data.isImportant ?? false,
            attemptsCount: 0,
            correctCount: 0,
            lastResult: null,
            noteId: null,
            createdAt: nowIso,
            updatedAt: nowIso,
          };
      await saveLocalMcqs(
        cur.map((m) => (m.id === id ? localUpdated : m)),
        owner,
      );

      if (!canAttemptRemote() || isLocalOnlyId(id)) {
        await enqueuePendingSyncOp(
          { entity: 'mcq', action: 'update', targetId: id, payload: data },
          owner,
        );
        return localUpdated;
      }

      try {
        const res = await api.put<{ mcq: McqItem }>(`/api/mind/mcqs/${id}`, data);
        if (res?.mcq?.id) {
          const all = await loadLocalMcqs(owner);
          await saveLocalMcqs(
            all.map((m) => (m.id === id ? res.mcq : m)),
            owner,
          );
          return res.mcq;
        }
        return localUpdated;
      } catch {
        await enqueuePendingSyncOp(
          { entity: 'mcq', action: 'update', targetId: id, payload: data },
          owner,
        );
        return localUpdated;
      }
    },
    onMutate: async ({ id, data }) => {
      await queryClient.cancelQueries({ queryKey: ['mind', 'mcqs'] });
      queryClient.setQueriesData<McqsQueryResult>({ queryKey: ['mind', 'mcqs'] }, (old) => {
        if (!old) return old;
        const mcqs = old.mcqs.map((m) => (m.id === id ? { ...m, ...data } : m));
        return {
          ...old,
          mcqs,
          stats: { ...old.stats, important: mcqs.filter((m) => m.isImportant).length },
        };
      });
    },
    onSettled: invalidateMind,
  });

  const attemptMcq = useMutation({
    mutationFn: async ({ id, selectedIndex }: { id: string; selectedIndex: number }) => {
      const owner = getActiveMindOwnerId();
      const cur = await loadLocalMcqs(owner);
      const existing = cur.find((m) => m.id === id);
      const isCorrect = existing ? existing.correctIndex === selectedIndex : false;
      const localUpdated: McqItem = existing
        ? {
            ...existing,
            attemptsCount: existing.attemptsCount + 1,
            correctCount: existing.correctCount + (isCorrect ? 1 : 0),
            lastResult: isCorrect ? 'correct' : 'wrong',
            updatedAt: new Date().toISOString(),
          }
        : {
            id,
            partName: 'Part 1',
            subject: 'General',
            question: '',
            options: [],
            correctIndex: 0,
            explanation: '',
            isImportant: false,
            attemptsCount: 1,
            correctCount: isCorrect ? 1 : 0,
            lastResult: isCorrect ? 'correct' : 'wrong',
            noteId: null,
            createdAt: new Date().toISOString(),
            updatedAt: new Date().toISOString(),
          };
      await saveLocalMcqs(
        cur.map((m) => (m.id === id ? localUpdated : m)),
        owner,
      );

      if (!canAttemptRemote() || isLocalOnlyId(id)) {
        await enqueuePendingSyncOp(
          { entity: 'mcq', action: 'attempt', targetId: id, payload: { selectedIndex } },
          owner,
        );
        return { isCorrect, mcq: localUpdated };
      }

      try {
        const res = await api.post<{ isCorrect: boolean; mcq: McqItem }>(
          `/api/mind/mcqs/${id}/attempt`,
          { selectedIndex },
        );
        if (res?.mcq?.id) {
          const all = await loadLocalMcqs(owner);
          await saveLocalMcqs(
            all.map((m) => (m.id === id ? res.mcq : m)),
            owner,
          );
        }
        return res;
      } catch {
        await enqueuePendingSyncOp(
          { entity: 'mcq', action: 'attempt', targetId: id, payload: { selectedIndex } },
          owner,
        );
        return { isCorrect, mcq: localUpdated };
      }
    },
    onSuccess: invalidateMind,
  });

  const deleteMcq = useMutation({
    mutationFn: async (id: string) => {
      const owner = getActiveMindOwnerId();
      const cur = await loadLocalMcqs(owner);
      await saveLocalMcqs(cur.filter((m) => m.id !== id), owner);

      if (!canAttemptRemote() || isLocalOnlyId(id)) {
        if (!isLocalOnlyId(id)) {
          await enqueuePendingSyncOp(
            { entity: 'mcq', action: 'delete', targetId: id },
            owner,
          );
        }
        return { deleted: true, id };
      }

      try {
        return await api.delete<{ deleted: boolean; id: string }>(`/api/mind/mcqs/${id}`);
      } catch {
        await enqueuePendingSyncOp(
          { entity: 'mcq', action: 'delete', targetId: id },
          owner,
        );
        return { deleted: true, id };
      }
    },
    onSuccess: invalidateMind,
  });

  return {
    createNote,
    updateNote,
    deleteNote,
    batchNotes,
    emptyTrash,
    summarizeNote,
    createFolder,
    updateFolder,
    deleteFolder,
    createFlashcard,
    reviewFlashcard,
    deleteFlashcard,
    createMcq,
    importMcqs,
    updateMcq,
    attemptMcq,
    deleteMcq,
    uploadStudyFile,
  };
}

export function useMind() {
  const [activeView, setActiveView] = useState<MindView>('all');
  const [activeFolderId, setActiveFolderId] = useState<string | null>(null);
  const [activeSubject, setActiveSubject] = useState<string | null>(null);
  const [searchQuery, setSearchQuery] = useState('');
  const [debouncedSearch, setDebouncedSearch] = useState('');

  useEffect(() => {
    const timer = window.setTimeout(() => setDebouncedSearch(searchQuery), 220);
    return () => window.clearTimeout(timer);
  }, [searchQuery]);

  const notesQuery = useMindNotes({
    view: activeView,
    folderId: activeFolderId,
    search: debouncedSearch,
    studySubject: activeSubject,
  });

  // Always keep full active-tree notes available for the File Explorer sidebar
  const allNotesQuery = useMindNotes({ view: 'all' });

  const foldersQuery = useMindFolders();
  const flashcardsQuery = useFlashcards();
  const mcqsQuery = useMcqs();
  const mutations = useMindMutations();
  const syncStatus = useMindSyncStatus();

  return {
    activeView,
    setActiveView,
    activeFolderId,
    setActiveFolderId,
    activeSubject,
    setActiveSubject,
    searchQuery,
    setSearchQuery,
    debouncedSearch,
    notes: notesQuery.data?.notes ?? [],
    allNotes: allNotesQuery.data?.notes ?? notesQuery.data?.notes ?? [],
    counts: notesQuery.data?.counts ?? EMPTY_COUNTS,
    subjects: notesQuery.data?.subjects ?? [],
    folders: foldersQuery.data ?? [],
    flashcards: flashcardsQuery.data ?? [],
    mcqs: mcqsQuery.data?.mcqs ?? [],
    mcqParts: mcqsQuery.data?.parts ?? [],
    mcqStats: mcqsQuery.data?.stats ?? { total: 0, important: 0, accuracyPct: 0 },
    isLoadingNotes: notesQuery.isLoading,
    isLoadingFolders: foldersQuery.isLoading,
    isLoadingFlashcards: flashcardsQuery.isLoading,
    isLoadingMcqs: mcqsQuery.isLoading,
    syncStatus,
    ...mutations,
  };
}
