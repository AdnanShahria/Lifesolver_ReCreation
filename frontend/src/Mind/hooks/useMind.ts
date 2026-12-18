import { useEffect, useState } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api } from '../../_core/api';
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
      const sp = new URLSearchParams();
      sp.set('view', backendView);
      sp.set('lite', '1');
      if (filters.folderId) sp.set('folderId', filters.folderId);
      if (filters.search?.trim()) sp.set('search', filters.search.trim());
      if (filters.studySubject?.trim()) sp.set('studySubject', filters.studySubject.trim());
      const res = await api.get<NotesQueryResult>(`/api/mind/notes?${sp.toString()}`);
      return {
        notes: Array.isArray(res?.notes) ? res.notes : [],
        counts: res?.counts ?? EMPTY_COUNTS,
        subjects: Array.isArray(res?.subjects) ? res.subjects : [],
      };
    },
    staleTime: 20_000,
  });
}

export async function fetchMindNoteDetail(
  queryClient: ReturnType<typeof useQueryClient>,
  noteId: string,
): Promise<NoteItem | null> {
  try {
    return await queryClient.fetchQuery({
      queryKey: MIND_KEYS.noteDetail(noteId),
      queryFn: async () => {
        const res = await api.get<{ note: NoteItem }>(`/api/mind/notes/${noteId}`);
        return res.note;
      },
      staleTime: 60_000,
    });
  } catch {
    return null;
  }
}

export function useMindFolders() {
  return useQuery<NoteFolder[]>({
    queryKey: MIND_KEYS.folders(),
    queryFn: async () => {
      const res = await api.get<{ folders: NoteFolder[] }>('/api/mind/folders');
      return Array.isArray(res?.folders) ? res.folders : [];
    },
    staleTime: 30_000,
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
      const sp = new URLSearchParams();
      if (filters?.dueOnly) sp.set('dueOnly', '1');
      if (filters?.deckName) sp.set('deckName', filters.deckName);
      const qs = sp.toString();
      const res = await api.get<{ flashcards: FlashcardItem[] }>(
        `/api/mind/flashcards${qs ? `?${qs}` : ''}`,
      );
      return Array.isArray(res?.flashcards) ? res.flashcards : [];
    },
    staleTime: 20_000,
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
      const sp = new URLSearchParams();
      if (filters?.partName) sp.set('partName', filters.partName);
      if (filters?.subject) sp.set('subject', filters.subject);
      if (filters?.importantOnly) sp.set('importantOnly', '1');
      if (filters?.search?.trim()) sp.set('search', filters.search.trim());
      const qs = sp.toString();
      const res = await api.get<McqsQueryResult>(`/api/mind/mcqs${qs ? `?${qs}` : ''}`);
      return {
        mcqs: Array.isArray(res?.mcqs) ? res.mcqs : [],
        parts: Array.isArray(res?.parts) ? res.parts : [],
        stats: res?.stats ?? { total: 0, important: 0, accuracyPct: 0 },
      };
    },
    staleTime: 20_000,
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
    mutationFn: async (input: CreateNoteInput) => {
      const res = await api.post<{ note: NoteItem }>('/api/mind/notes', input);
      return res.note;
    },
    onSuccess: (created) => {
      if (created?.id) {
        queryClient.setQueryData(MIND_KEYS.noteDetail(created.id), created);
      }
      invalidateMind();
    },
  });

  const updateNote = useMutation({
    mutationFn: async ({ id, data }: { id: string; data: UpdateNoteInput }) => {
      const res = await api.put<{ note: NoteItem }>(`/api/mind/notes/${id}`, data);
      return res.note;
    },
    onMutate: async ({ id, data }) => {
      await queryClient.cancelQueries({ queryKey: ['mind', 'notes'] });
      const previous = queryClient.getQueriesData<NotesQueryResult>({
        queryKey: ['mind', 'notes'],
      });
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
      return { previous };
    },
    onError: (_err, _vars, ctx) => {
      ctx?.previous?.forEach(([key, val]) => {
        queryClient.setQueryData(key, val);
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
      return api.delete<{ deleted: boolean; id: string }>(`/api/mind/notes/${id}`);
    },
    onMutate: async (id) => {
      await queryClient.cancelQueries({ queryKey: ['mind', 'notes'] });
      const previous = queryClient.getQueriesData<NotesQueryResult>({
        queryKey: ['mind', 'notes'],
      });
      queryClient.setQueriesData<NotesQueryResult>({ queryKey: ['mind', 'notes'] }, (old) => {
        if (!old) return old;
        return { ...old, notes: old.notes.filter((n) => n.id !== id) };
      });
      return { previous };
    },
    onError: (_err, _vars, ctx) => {
      ctx?.previous?.forEach(([key, val]) => {
        queryClient.setQueryData(key, val);
      });
    },
    onSuccess: (updated) => {
      if (updated?.id) {
        queryClient.setQueryData(MIND_KEYS.noteDetail(updated.id), updated);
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
      return api.post<{ updated: number }>('/api/mind/notes/batch', payload);
    },
    onSuccess: invalidateMind,
  });

  const emptyTrash = useMutation({
    mutationFn: async () => {
      return api.post<{ deleted: number }>('/api/mind/notes/trash/empty', {});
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
    }) => {
      const res = await api.post<{ folder: NoteFolder }>('/api/mind/folders', input);
      return res.folder;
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
    }) => {
      const res = await api.put<{ folder: NoteFolder }>(`/api/mind/folders/${id}`, data);
      return res.folder;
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
      return { prev };
    },
    onError: (_err, _vars, ctx) => {
      if (ctx?.prev) queryClient.setQueryData(MIND_KEYS.folders(), ctx.prev);
    },
    onSettled: invalidateMind,
  });

  const deleteFolder = useMutation({
    mutationFn: async (id: string) => {
      return api.delete<{ deleted: boolean; id: string }>(`/api/mind/folders/${id}`);
    },
    onSuccess: invalidateMind,
  });

  const createFlashcard = useMutation({
    mutationFn: async (input: {
      front: string;
      back: string;
      deckName?: string;
      noteId?: string | null;
    }) => {
      const res = await api.post<{ flashcard: FlashcardItem }>('/api/mind/flashcards', input);
      return res.flashcard;
    },
    onSuccess: invalidateMind,
  });

  const reviewFlashcard = useMutation({
    mutationFn: async ({ id, quality }: { id: string; quality: number }) => {
      const res = await api.post<{ flashcard: FlashcardItem }>(
        `/api/mind/flashcards/${id}/review`,
        { quality },
      );
      return res.flashcard;
    },
    onSuccess: invalidateMind,
  });

  const deleteFlashcard = useMutation({
    mutationFn: async (id: string) => {
      return api.delete<{ deleted: boolean; id: string }>(`/api/mind/flashcards/${id}`);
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
    }) => {
      const res = await api.post<{ mcq: McqItem }>('/api/mind/mcqs', input);
      return res.mcq;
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
    }) => {
      const res = await api.put<{ mcq: McqItem }>(`/api/mind/mcqs/${id}`, data);
      return res.mcq;
    },
    onMutate: async ({ id, data }) => {
      await queryClient.cancelQueries({ queryKey: ['mind', 'mcqs'] });
      const previous = queryClient.getQueriesData<McqsQueryResult>({
        queryKey: ['mind', 'mcqs'],
      });
      queryClient.setQueriesData<McqsQueryResult>({ queryKey: ['mind', 'mcqs'] }, (old) => {
        if (!old) return old;
        const mcqs = old.mcqs.map((m) => (m.id === id ? { ...m, ...data } : m));
        return {
          ...old,
          mcqs,
          stats: { ...old.stats, important: mcqs.filter((m) => m.isImportant).length },
        };
      });
      return { previous };
    },
    onError: (_err, _vars, ctx) => {
      ctx?.previous?.forEach(([key, val]) => {
        queryClient.setQueryData(key, val);
      });
    },
    onSuccess: (updated) => {
      if (updated?.id) {
        queryClient.setQueryData(MIND_KEYS.noteDetail(updated.id), updated);
      }
    },
    onSettled: invalidateMind,
  });

  const attemptMcq = useMutation({
    mutationFn: async ({ id, selectedIndex }: { id: string; selectedIndex: number }) => {
      return api.post<{ isCorrect: boolean; mcq: McqItem }>(`/api/mind/mcqs/${id}/attempt`, {
        selectedIndex,
      });
    },
    onSuccess: invalidateMind,
  });

  const deleteMcq = useMutation({
    mutationFn: async (id: string) => {
      return api.delete<{ deleted: boolean; id: string }>(`/api/mind/mcqs/${id}`);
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
    ...mutations,
  };
}
