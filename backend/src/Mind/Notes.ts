import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, or, desc, asc, sql, inArray } from 'drizzle-orm';
import { getDb } from '../_core/db';
import {
  notesTable,
  noteFoldersTable,
  flashcardsTable,
  mcqsTable,
  mindFilesTable,
  noteShareLinksTable,
  type Note
} from '@lifesolver/database';
import { callAi } from '../_routers/AiRouter';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import type { Env, AppVariables } from '../types';

export const mindNotesRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

mindNotesRoute.use('*', authMiddleware);

const NOTE_TYPES = ['note', 'checklist', 'study_canvas'] as const;
const PAPER_PATTERNS = ['none', 'lined', 'college', 'grid', 'dots', 'cornell', 'staffs'] as const;
const MAX_CANVAS_JSON_BYTES = 1_800_000;

const checklistItemSchema = z.object({
  id: z.string().min(1).max(120),
  text: z.string().max(2_000),
  checked: z.boolean().default(false)
});

const createNoteSchema = z.object({
  title: z.string().trim().max(240).optional().default(''),
  content: z.string().max(200_000).optional().default(''),
  noteType: z.enum(NOTE_TYPES).default('note'),
  folderId: z.string().max(120).optional().nullable(),
  checklist: z.array(checklistItemSchema).max(500).optional(),
  canvasData: z.unknown().optional().nullable(),
  paperPattern: z.enum(PAPER_PATTERNS).default('none'),
  paperColor: z.string().trim().max(32).default('#FFFFFF'),
  studySubject: z.string().trim().max(120).optional().nullable(),
  aiSummary: z.string().max(50_000).optional().nullable(),
  markedSnippet: z.string().max(10_000).optional().nullable(),
  tags: z.array(z.string().trim().max(50)).max(30).optional().default([]),
  color: z.string().trim().max(32).default('default'),
  isPinned: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional().default(false),
  isFavorite: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional().default(false),
  isImportant: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional().default(false)
});

const updateNoteSchema = z.object({
  title: z.string().trim().max(240).optional(),
  content: z.string().max(200_000).optional(),
  noteType: z.enum(NOTE_TYPES).optional(),
  folderId: z.string().max(120).optional().nullable(),
  checklist: z.array(checklistItemSchema).max(500).optional().nullable(),
  canvasData: z.unknown().optional().nullable(),
  paperPattern: z.enum(PAPER_PATTERNS).optional(),
  paperColor: z.string().trim().max(32).optional(),
  studySubject: z.string().trim().max(120).optional().nullable(),
  aiSummary: z.string().max(50_000).optional().nullable(),
  markedSnippet: z.string().max(10_000).optional().nullable(),
  tags: z.array(z.string().trim().max(50)).max(30).optional(),
  color: z.string().trim().max(32).optional(),
  isPinned: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional(),
  isFavorite: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional(),
  isImportant: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional(),
  isArchived: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional(),
  isTrashed: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional(),
  touchLastOpened: z.boolean().optional()
});

const batchSchema = z.object({
  noteIds: z.array(z.string().min(1).max(120)).min(1).max(100),
  action: z.enum(['pin', 'unpin', 'important', 'unimportant', 'archive', 'unarchive', 'trash', 'restore', 'delete', 'move', 'color']),
  data: z.record(z.string(), z.unknown()).optional()
});

function toBoolInt(val: boolean | number | undefined): number | undefined {
  if (val === undefined) return undefined;
  return val === true || val === 1 ? 1 : 0;
}

function parseJsonSafe<T>(raw: string | null | undefined, fallback: T): T {
  if (!raw) return fallback;
  try {
    return JSON.parse(raw) as T;
  } catch {
    return fallback;
  }
}

function projectCanvasData(
  raw: string | null | undefined,
  lite: boolean
): Record<string, unknown> | null {
  const parsed = parseJsonSafe<Record<string, unknown> | null>(raw, null);
  if (!parsed || !lite) return parsed;
  const pages = Array.isArray(parsed.pages) ? parsed.pages : [];
  let thumbnailUrl: string | null = null;
  if (typeof parsed.thumbnailUrl === 'string' && parsed.thumbnailUrl.trim().length > 0) {
    thumbnailUrl = parsed.thumbnailUrl.trim();
  } else {
    const firstPage = pages[0];
    if (firstPage && typeof firstPage === 'object') {
      const images = Array.isArray((firstPage as Record<string, unknown>).images)
        ? ((firstPage as Record<string, unknown>).images as unknown[])
        : [];
      const firstImg = images[0];
      if (firstImg && typeof firstImg === 'object') {
        const imgObj = firstImg as Record<string, unknown>;
        const candidate: string =
          (typeof imgObj.src === 'string' && imgObj.src.trim()) ||
          (typeof imgObj.dataUrl === 'string' && imgObj.dataUrl.trim()) ||
          '';
        if (
          candidate.length > 0 &&
          (candidate.startsWith('https://') ||
            candidate.startsWith('http://') ||
            candidate.startsWith('/cdn/') ||
            (candidate.startsWith('data:') && candidate.length <= 180_000))
        ) {
          thumbnailUrl = candidate;
        }
      }
    }
  }
  const hasPdf = Boolean(
    (typeof parsed.sourcePdfUrl === 'string' && parsed.sourcePdfUrl.trim().length > 0) ||
      (typeof parsed.sourcePdfName === 'string' && parsed.sourcePdfName.trim().length > 0) ||
      parsed.sourcePdfPageCount
  );
  return {
    version: parsed.version ?? 1,
    activePageIndex: parsed.activePageIndex ?? 0,
    darkPaper: Boolean(parsed.darkPaper),
    darkBackdrop: parsed.darkBackdrop ?? true,
    sourcePdfName: parsed.sourcePdfName,
    sourcePdfUrl: parsed.sourcePdfUrl,
    sourcePdfPageCount: parsed.sourcePdfPageCount,
    hasPdf,
    thumbnailUrl,
    pageCount: pages.length,
    deferred: true,
    pages: []
  };
}

function isRemoteFileUrl(val: unknown): val is string {
  if (typeof val !== 'string') return false;
  const s = val.trim();
  return s.startsWith('https://') || s.startsWith('http://') || s.startsWith('/cdn/');
}

function extractCanvasFileUrls(canvasData: unknown): string[] {
  if (!canvasData || typeof canvasData !== 'object') return [];
  const doc = canvasData as Record<string, unknown>;
  const urls = new Set<string>();
  if (isRemoteFileUrl(doc.sourcePdfUrl)) {
    urls.add(doc.sourcePdfUrl.trim());
  }
  if (isRemoteFileUrl(doc.thumbnailUrl)) {
    urls.add(doc.thumbnailUrl.trim());
  }
  const pages = Array.isArray(doc.pages) ? doc.pages : [];
  for (const rawPage of pages) {
    if (!rawPage || typeof rawPage !== 'object') continue;
    const images = Array.isArray((rawPage as Record<string, unknown>).images)
      ? ((rawPage as Record<string, unknown>).images as unknown[])
      : [];
    for (const rawImg of images) {
      if (!rawImg || typeof rawImg !== 'object') continue;
      const img = rawImg as Record<string, unknown>;
      if (isRemoteFileUrl(img.src)) urls.add(img.src.trim());
      if (isRemoteFileUrl(img.dataUrl)) urls.add(img.dataUrl.trim());
    }
  }
  return Array.from(urls).slice(0, 50);
}

async function linkMindFilesForNote(
  db: ReturnType<typeof getDb>,
  userId: string,
  noteId: string,
  folderId: string | null | undefined,
  canvasData: unknown
): Promise<void> {
  try {
    const urls = extractCanvasFileUrls(canvasData);
    if (urls.length > 0) {
      await db
        .update(mindFilesTable)
        .set({
          noteId,
          ...(folderId !== undefined ? { folderId } : {})
        })
        .where(and(eq(mindFilesTable.userId, userId), inArray(mindFilesTable.url, urls)));
    } else if (folderId !== undefined) {
      await db
        .update(mindFilesTable)
        .set({ folderId })
        .where(and(eq(mindFilesTable.userId, userId), eq(mindFilesTable.noteId, noteId)));
    }
  } catch (err) {
    console.warn('linkMindFilesForNote warning:', err);
  }
}

async function collectDescendantFolderIds(
  db: ReturnType<typeof getDb>,
  userId: string,
  rootFolderId: string
): Promise<string[]> {
  const userFolders = await db
    .select({
      id: noteFoldersTable.id,
      parentFolderId: noteFoldersTable.parentFolderId
    })
    .from(noteFoldersTable)
    .where(eq(noteFoldersTable.userId, userId))
    .all();

  const childrenMap = new Map<string, string[]>();
  for (const f of userFolders) {
    if (!f.parentFolderId) continue;
    const list = childrenMap.get(f.parentFolderId) ?? [];
    list.push(f.id);
    childrenMap.set(f.parentFolderId, list);
  }

  const visited = new Set<string>();
  const queue = [rootFolderId];
  while (queue.length > 0) {
    const curr = queue.shift()!;
    if (visited.has(curr)) continue;
    visited.add(curr);
    for (const childId of childrenMap.get(curr) ?? []) {
      if (!visited.has(childId)) {
        queue.push(childId);
      }
    }
  }
  return Array.from(visited);
}

export function formatNoteResponse(row: Note, opts?: { lite?: boolean }) {
  return {
    id: row.id,
    folderId: row.folderId ?? null,
    title: row.title,
    content: row.content ?? '',
    noteType: row.noteType || 'note',
    checklist: parseJsonSafe<Array<{ id: string; text: string; checked: boolean }>>(row.checklistJson, []),
    canvasData: projectCanvasData(row.canvasJson, Boolean(opts?.lite)),
    paperPattern: row.paperPattern || 'none',
    paperColor: row.paperColor || '#FFFFFF',
    studySubject: row.studySubject ?? null,
    aiSummary: row.aiSummary ?? null,
    markedSnippet: row.markedSnippet ?? null,
    tags: parseJsonSafe<string[]>(row.tags, []),
    isPinned: Boolean(row.isPinned),
    isFavorite: Boolean(row.isFavorite),
    isImportant: Boolean(row.isImportant),
    color: row.color || 'default',
    isArchived: Boolean(row.isArchived),
    isTrashed: Boolean(row.isTrashed),
    serialNumber: row.serialNumber ?? 0,
    openCount: Number(row.openCount ?? 0),
    lastOpenedAt: row.lastOpenedAt ?? null,
    updatedAt: row.updatedAt ?? row.createdAt ?? new Date().toISOString(),
    createdAt: row.createdAt ?? new Date().toISOString()
  };
}

async function ensureStarterNotes(db: ReturnType<typeof getDb>, userId: string) {
  const existing = await db
    .select({ id: notesTable.id })
    .from(notesTable)
    .where(eq(notesTable.userId, userId))
    .limit(1)
    .get();
  if (existing) return;

  const existingFolder = await db
    .select({ id: noteFoldersTable.id })
    .from(noteFoldersTable)
    .where(eq(noteFoldersTable.userId, userId))
    .limit(1)
    .get();

  const now = new Date().toISOString();
  let studyFolderId = existingFolder?.id ?? null;

  if (!studyFolderId) {
    studyFolderId = crypto.randomUUID();
    await db.insert(noteFoldersTable).values({
      id: studyFolderId,
      userId,
      name: 'Study Notebooks',
      parentFolderId: null,
      color: '#8b5cf6',
      icon: 'book-open',
      orderIndex: 0,
      isCollapsed: 0,
      createdAt: now
    });
  }

  const starterCanvas = {
    version: 1,
    activePageIndex: 0,
    pages: [
      {
        id: crypto.randomUUID(),
        width: 1000,
        height: 1414,
        paperPattern: 'cornell',
        paperColor: '#FFFFFF',
        strokes: [],
        images: [],
        textBoxes: [
          {
            id: crypto.randomUUID(),
            x: 48,
            y: 44,
            width: 390,
            text: 'Topic: Active Recall & Cornell Method',
            fontSize: 18,
            color: 0xFF0F172A,
            isBold: true
          },
          {
            id: crypto.randomUUID(),
            x: 54,
            y: 170,
            width: 260,
            text: 'Key Cues:\n• Why Cornell?\n• Smart Highlighter\n• Dark Paper Mode',
            fontSize: 14,
            color: 0xFF4F46E5,
            isBold: false
          },
          {
            id: crypto.randomUUID(),
            x: 380,
            y: 170,
            width: 560,
            text: 'Use the left column for cues & exam questions, the main area for equations, diagrams & ink strokes, and the bottom band for your 2-sentence summary.',
            fontSize: 15,
            color: 0xFF1E293B,
            isBold: false
          }
        ]
      }
    ]
  };

  await db.insert(notesTable).values([
    {
      id: crypto.randomUUID(),
      userId,
      folderId: studyFolderId,
      title: 'Cornell Study Notebook',
      content: 'Summary: Draw freely with Fountain Pen, Smart Highlighter, Shape Snap, and toggle Smart Dark Paper inversion anytime.',
      noteType: 'study_canvas',
      checklistJson: null,
      canvasJson: JSON.stringify(starterCanvas),
      paperPattern: 'cornell',
      paperColor: '#FFFFFF',
      studySubject: 'Study System',
      tags: JSON.stringify(['study', 'cornell']),
      isPinned: 1,
      isFavorite: 1,
      color: 'violet',
      isArchived: 0,
      isTrashed: 0,
      serialNumber: 1,
      lastOpenedAt: now,
      createdAt: now,
      updatedAt: now
    },
    {
      id: crypto.randomUUID(),
      userId,
      folderId: null,
      title: 'Quick Study Checklist',
      content: 'Capture quick ideas, lecture reminders, and active recall items just like Google Keep.',
      noteType: 'checklist',
      checklistJson: JSON.stringify([
        { id: crypto.randomUUID(), text: 'Review today’s flashcards (SM-2)', checked: false },
        { id: crypto.randomUUID(), text: 'Try Shape Pen & Smart Highlighter in Study Canvas', checked: false },
        { id: crypto.randomUUID(), text: 'Organize subjects in nested Study Folders', checked: true }
      ]),
      canvasJson: null,
      paperPattern: 'none',
      paperColor: '#FFFFFF',
      studySubject: 'General',
      tags: JSON.stringify(['quick', 'checklist']),
      isPinned: 0,
      isFavorite: 0,
      color: 'cyan',
      isArchived: 0,
      isTrashed: 0,
      serialNumber: 2,
      lastOpenedAt: now,
      createdAt: now,
      updatedAt: now
    }
  ]);
}

async function computeCounts(db: ReturnType<typeof getDb>, userId: string) {
  const todayIso = new Date().toISOString().slice(0, 10);
  const [noteRow, dueRow, mcqRow] = await Promise.all([
    db
      .select({
        all: sql<number>`COALESCE(SUM(CASE WHEN ${notesTable.isTrashed} = 0 AND ${notesTable.isArchived} = 0 THEN 1 ELSE 0 END), 0)`,
        notes: sql<number>`COALESCE(SUM(CASE WHEN ${notesTable.isTrashed} = 0 AND ${notesTable.isArchived} = 0 AND ${notesTable.noteType} != 'study_canvas' THEN 1 ELSE 0 END), 0)`,
        study: sql<number>`COALESCE(SUM(CASE WHEN ${notesTable.isTrashed} = 0 AND ${notesTable.isArchived} = 0 AND ${notesTable.noteType} = 'study_canvas' THEN 1 ELSE 0 END), 0)`,
        pinned: sql<number>`COALESCE(SUM(CASE WHEN ${notesTable.isTrashed} = 0 AND ${notesTable.isArchived} = 0 AND ${notesTable.isPinned} = 1 THEN 1 ELSE 0 END), 0)`,
        favorites: sql<number>`COALESCE(SUM(CASE WHEN ${notesTable.isTrashed} = 0 AND ${notesTable.isArchived} = 0 AND ${notesTable.isFavorite} = 1 THEN 1 ELSE 0 END), 0)`,
        important: sql<number>`COALESCE(SUM(CASE WHEN ${notesTable.isTrashed} = 0 AND ${notesTable.isArchived} = 0 AND (${notesTable.isImportant} = 1 OR (${notesTable.noteType} = 'study_canvas' AND (TRIM(COALESCE(${notesTable.markedSnippet}, '')) != '' OR TRIM(COALESCE(${notesTable.aiSummary}, '')) != ''))) THEN 1 ELSE 0 END), 0)`,
        archived: sql<number>`COALESCE(SUM(CASE WHEN ${notesTable.isTrashed} = 0 AND ${notesTable.isArchived} = 1 THEN 1 ELSE 0 END), 0)`,
        trash: sql<number>`COALESCE(SUM(CASE WHEN ${notesTable.isTrashed} = 1 THEN 1 ELSE 0 END), 0)`
      })
      .from(notesTable)
      .where(eq(notesTable.userId, userId))
      .get(),
    db
      .select({
        dueFlashcards: sql<number>`COALESCE(SUM(CASE WHEN substr(${flashcardsTable.nextReviewDate}, 1, 10) <= ${todayIso} THEN 1 ELSE 0 END), 0)`
      })
      .from(flashcardsTable)
      .where(eq(flashcardsTable.userId, userId))
      .get(),
    db
      .select({
        totalMcqs: sql<number>`COUNT(*)`,
        importantMcqs: sql<number>`COALESCE(SUM(CASE WHEN ${mcqsTable.isImportant} = 1 THEN 1 ELSE 0 END), 0)`
      })
      .from(mcqsTable)
      .where(eq(mcqsTable.userId, userId))
      .get()
  ]);

  const importantNotes = Number(noteRow?.important ?? 0);
  const importantMcqs = Number(mcqRow?.importantMcqs ?? 0);

  return {
    all: Number(noteRow?.all ?? 0),
    notes: Number(noteRow?.notes ?? 0),
    study: Number(noteRow?.study ?? 0),
    pinned: Number(noteRow?.pinned ?? 0),
    favorites: Number(noteRow?.favorites ?? 0),
    important: importantNotes + importantMcqs,
    importantNotes,
    importantMcqs,
    mcqs: Number(mcqRow?.totalMcqs ?? 0),
    archived: Number(noteRow?.archived ?? 0),
    trash: Number(noteRow?.trash ?? 0),
    dueFlashcards: Number(dueRow?.dueFlashcards ?? 0)
  };
}

// ── GET /api/mind/notes ─────────────────────────────
mindNotesRoute.get('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);

    const view = (c.req.query('view') || 'all').toLowerCase();
    const folderId = c.req.query('folderId');
    const search = (c.req.query('search') || '').trim().toLowerCase();
    const tag = (c.req.query('tag') || '').trim().toLowerCase();
    const studySubject = (c.req.query('studySubject') || '').trim().toLowerCase();
    const lite = c.req.query('lite') === '1' || c.req.query('lite') === 'true';
    const limit = Math.min(Math.max(Number(c.req.query('limit') || 200), 1), 500);

    const conditions = [eq(notesTable.userId, userId)];

    if (folderId) {
      const directOnly = c.req.query('directOnly') === '1';
      if (directOnly) {
        conditions.push(eq(notesTable.folderId, folderId));
      } else {
        const folderIds = await collectDescendantFolderIds(db, userId, folderId);
        conditions.push(inArray(notesTable.folderId, folderIds));
      }
      conditions.push(eq(notesTable.isTrashed, 0));
    } else {
      switch (view) {
        case 'trash':
          conditions.push(eq(notesTable.isTrashed, 1));
          break;
        case 'archived':
          conditions.push(eq(notesTable.isTrashed, 0));
          conditions.push(eq(notesTable.isArchived, 1));
          break;
        case 'pinned':
          conditions.push(eq(notesTable.isTrashed, 0));
          conditions.push(eq(notesTable.isArchived, 0));
          conditions.push(eq(notesTable.isPinned, 1));
          break;
        case 'favorites':
          conditions.push(eq(notesTable.isTrashed, 0));
          conditions.push(eq(notesTable.isArchived, 0));
          conditions.push(eq(notesTable.isFavorite, 1));
          break;
        case 'important':
          conditions.push(eq(notesTable.isTrashed, 0));
          conditions.push(eq(notesTable.isArchived, 0));
          conditions.push(
            or(
              eq(notesTable.isImportant, 1),
              and(
                eq(notesTable.noteType, 'study_canvas'),
                sql`(TRIM(COALESCE(${notesTable.markedSnippet}, '')) != '' OR TRIM(COALESCE(${notesTable.aiSummary}, '')) != '')`
              )
            )!
          );
          break;
        case 'study':
          conditions.push(eq(notesTable.isTrashed, 0));
          conditions.push(eq(notesTable.isArchived, 0));
          conditions.push(eq(notesTable.noteType, 'study_canvas'));
          break;
        case 'notes':
          conditions.push(eq(notesTable.isTrashed, 0));
          conditions.push(eq(notesTable.isArchived, 0));
          break;
        default:
          conditions.push(eq(notesTable.isTrashed, 0));
          conditions.push(eq(notesTable.isArchived, 0));
          break;
      }
    }

    const loadNotesAndCounts = () =>
      Promise.all([
        db
          .select()
          .from(notesTable)
          .where(and(...conditions))
          .orderBy(desc(notesTable.isPinned), desc(notesTable.updatedAt), desc(notesTable.createdAt))
          .limit(limit)
          .all(),
        computeCounts(db, userId)
      ]);

    let [rows, counts] = await loadNotesAndCounts();

    // Only seed starter notes when user has zero notes across all states (saves 1 D1 query on every GET)
    if (counts.all === 0 && counts.archived === 0 && counts.trash === 0) {
      await ensureStarterNotes(db, userId);
      [rows, counts] = await loadNotesAndCounts();
    }

    let formatted = rows.map((row) => formatNoteResponse(row, { lite }));
    const subjects = Array.from(
      new Set(
        formatted
          .map((n) => (n.studySubject || '').trim())
          .filter((s) => s.length > 0)
      )
    );

    if (!folderId && view === 'notes') {
      formatted = formatted.filter((n) => n.noteType !== 'study_canvas');
    }
    if (studySubject && studySubject !== 'all') {
      formatted = formatted.filter(
        (n) => (n.studySubject || '').trim().toLowerCase() === studySubject
      );
    }
    if (tag) {
      formatted = formatted.filter((n) =>
        n.tags.some((t) => t.toLowerCase() === tag)
      );
    }
    if (search) {
      formatted = formatted.filter((n) => {
        if (n.title.toLowerCase().includes(search)) return true;
        if (n.content.toLowerCase().includes(search)) return true;
        if ((n.studySubject || '').toLowerCase().includes(search)) return true;
        if ((n.aiSummary || '').toLowerCase().includes(search)) return true;
        if ((n.markedSnippet || '').toLowerCase().includes(search)) return true;
        if (n.tags.some((t) => t.toLowerCase().includes(search))) return true;
        if (n.checklist.some((item) => item.text.toLowerCase().includes(search))) return true;
        return false;
      });
    }

    return jsonOk(c, { notes: formatted, counts, subjects });
  } catch (err) {
    console.error('GET /api/mind/notes error:', err);
    return jsonError(c, 'Failed to load notes', 'NOTES_LOAD_ERROR', 500);
  }
});

// ── GET /api/mind/notes/:id ─────────────────────────
mindNotesRoute.get('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const row = await db
      .select()
      .from(notesTable)
      .where(and(eq(notesTable.id, id), eq(notesTable.userId, userId)))
      .get();

    if (!row) {
      return jsonError(c, 'Note not found', 'NOT_FOUND', 404);
    }

    return jsonOk(c, { note: formatNoteResponse(row) });
  } catch (err) {
    console.error('GET /api/mind/notes/:id error:', err);
    return jsonError(c, 'Failed to load note', 'NOTE_LOAD_ERROR', 500);
  }
});

// ── POST /api/mind/notes ────────────────────────────
mindNotesRoute.post('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createNoteSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid note payload', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const data = parsed.data;
    const now = new Date().toISOString();
    const id = crypto.randomUUID();

    if (data.folderId) {
      const folder = await db
        .select({ id: noteFoldersTable.id })
        .from(noteFoldersTable)
        .where(and(eq(noteFoldersTable.id, data.folderId), eq(noteFoldersTable.userId, userId)))
        .get();
      if (!folder) {
        return jsonError(c, 'Folder not found', 'FOLDER_NOT_FOUND', 404);
      }
    }

    const title = data.title.trim() || (data.noteType === 'study_canvas' ? 'Untitled Study Notebook' : 'Untitled Note');

    const defaultCanvas = data.noteType === 'study_canvas' && !data.canvasData
      ? {
          version: 1,
          activePageIndex: 0,
          pages: [
            {
              id: crypto.randomUUID(),
              width: 1000,
              height: 1414,
              paperPattern: data.paperPattern === 'none' ? 'lined' : data.paperPattern,
              paperColor: data.paperColor || '#FFFFFF',
              strokes: [],
              images: [],
              textBoxes: []
            }
          ]
        }
      : data.canvasData;

    const canvasJson = defaultCanvas ? JSON.stringify(defaultCanvas) : null;
    if (canvasJson && new TextEncoder().encode(canvasJson).byteLength > MAX_CANVAS_JSON_BYTES) {
      return jsonError(c, 'Canvas payload exceeds maximum allowed size', 'PAYLOAD_TOO_LARGE', 400);
    }

    const created = await db
      .insert(notesTable)
      .values({
        id,
        userId,
        folderId: data.folderId ?? null,
        title,
        content: data.content,
        noteType: data.noteType,
        checklistJson: data.checklist ? JSON.stringify(data.checklist) : null,
        canvasJson,
        paperPattern: data.paperPattern,
        paperColor: data.paperColor,
        studySubject: data.studySubject ?? null,
        aiSummary: data.aiSummary ?? null,
        markedSnippet: data.markedSnippet ?? null,
        tags: JSON.stringify(data.tags),
        isPinned: toBoolInt(data.isPinned) ?? 0,
        isFavorite: toBoolInt(data.isFavorite) ?? 0,
        isImportant: toBoolInt(data.isImportant) ?? 0,
        color: data.color,
        isArchived: 0,
        isTrashed: 0,
        serialNumber: 0,
        lastOpenedAt: now,
        createdAt: now,
        updatedAt: now
      })
      .returning()
      .get();

    if (defaultCanvas) {
      await linkMindFilesForNote(db, userId, id, data.folderId ?? null, defaultCanvas);
    }

    return jsonOk(c, { note: formatNoteResponse(created!) }, 201);
  } catch (err) {
    console.error('POST /api/mind/notes error:', err);
    return jsonError(c, 'Failed to create note', 'NOTE_CREATE_ERROR', 500);
  }
});

// ── PUT /api/mind/notes/:id ─────────────────────────
mindNotesRoute.put('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateNoteSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid update payload', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const data = parsed.data;
    const now = new Date().toISOString();
    const definedKeys = Object.entries(data)
      .filter(([, v]) => v !== undefined)
      .map(([k]) => k);
    const isOnlyOpenTouch =
      Boolean(data.touchLastOpened) && definedKeys.length === 1 && definedKeys[0] === 'touchLastOpened';
    const updates: Record<string, unknown> = isOnlyOpenTouch ? {} : { updatedAt: now };

    if (data.title !== undefined) updates.title = data.title || 'Untitled Note';
    if (data.content !== undefined) updates.content = data.content;
    if (data.noteType !== undefined) updates.noteType = data.noteType;
    if (data.folderId !== undefined) {
      if (data.folderId) {
        const folder = await db
          .select({ id: noteFoldersTable.id })
          .from(noteFoldersTable)
          .where(and(eq(noteFoldersTable.id, data.folderId), eq(noteFoldersTable.userId, userId)))
          .get();
        if (!folder) {
          return jsonError(c, 'Folder not found', 'FOLDER_NOT_FOUND', 404);
        }
      }
      updates.folderId = data.folderId;
    }
    if (data.checklist !== undefined) {
      updates.checklistJson = data.checklist ? JSON.stringify(data.checklist) : null;
    }
    if (data.canvasData !== undefined) {
      const nextCanvasJson = data.canvasData ? JSON.stringify(data.canvasData) : null;
      if (nextCanvasJson && new TextEncoder().encode(nextCanvasJson).byteLength > MAX_CANVAS_JSON_BYTES) {
        return jsonError(c, 'Canvas payload exceeds maximum allowed size', 'PAYLOAD_TOO_LARGE', 400);
      }
      updates.canvasJson = nextCanvasJson;
    }
    if (data.paperPattern !== undefined) updates.paperPattern = data.paperPattern;
    if (data.paperColor !== undefined) updates.paperColor = data.paperColor;
    if (data.studySubject !== undefined) updates.studySubject = data.studySubject;
    if (data.aiSummary !== undefined) updates.aiSummary = data.aiSummary;
    if (data.markedSnippet !== undefined) updates.markedSnippet = data.markedSnippet;
    if (data.tags !== undefined) updates.tags = JSON.stringify(data.tags);
    if (data.color !== undefined) updates.color = data.color;
    if (data.isPinned !== undefined) updates.isPinned = toBoolInt(data.isPinned);
    if (data.isFavorite !== undefined) updates.isFavorite = toBoolInt(data.isFavorite);
    if (data.isImportant !== undefined) updates.isImportant = toBoolInt(data.isImportant);
    if (data.isArchived !== undefined) updates.isArchived = toBoolInt(data.isArchived);
    if (data.isTrashed !== undefined) updates.isTrashed = toBoolInt(data.isTrashed);
    if (data.touchLastOpened) {
      updates.lastOpenedAt = now;
      updates.openCount = sql`COALESCE(${notesTable.openCount}, 0) + 1`;
    }

    const updated = await db
      .update(notesTable)
      .set(updates as Partial<typeof notesTable.$inferInsert>)
      .where(and(eq(notesTable.id, id), eq(notesTable.userId, userId)))
      .returning()
      .get();

    if (!updated) {
      return jsonError(c, 'Note not found', 'NOT_FOUND', 404);
    }

    if (data.canvasData !== undefined || data.folderId !== undefined) {
      await linkMindFilesForNote(
        db,
        userId,
        id,
        data.folderId !== undefined ? data.folderId : updated.folderId ?? null,
        data.canvasData
      );
    }

    return jsonOk(c, { note: formatNoteResponse(updated) });
  } catch (err) {
    console.error('PUT /api/mind/notes/:id error:', err);
    return jsonError(c, 'Failed to update note', 'NOTE_UPDATE_ERROR', 500);
  }
});

// ── POST /api/mind/notes/batch ──────────────────────
mindNotesRoute.post('/batch', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = batchSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, 'Invalid batch payload', 'VALIDATION_ERROR', 400);
    }

    const { noteIds, action, data } = parsed.data;
    const db = getDb(c.env);
    const now = new Date().toISOString();

    if (action === 'delete') {
      await db
        .delete(notesTable)
        .where(and(eq(notesTable.userId, userId), inArray(notesTable.id, noteIds)));
      return jsonOk(c, { updated: noteIds.length });
    }

    const updates: Partial<typeof notesTable.$inferInsert> = { updatedAt: now };
    switch (action) {
      case 'pin':
        updates.isPinned = 1;
        break;
      case 'unpin':
        updates.isPinned = 0;
        break;
      case 'important':
        updates.isImportant = 1;
        break;
      case 'unimportant':
        updates.isImportant = 0;
        break;
      case 'archive':
        updates.isArchived = 1;
        updates.isPinned = 0;
        break;
      case 'unarchive':
        updates.isArchived = 0;
        break;
      case 'trash':
        updates.isTrashed = 1;
        updates.isPinned = 0;
        break;
      case 'restore':
        updates.isTrashed = 0;
        updates.isArchived = 0;
        break;
      case 'move': {
        const targetFolderId =
          typeof data?.folderId === 'string' && data.folderId.length > 0
            ? data.folderId
            : null;
        if (targetFolderId) {
          const folder = await db
            .select({ id: noteFoldersTable.id })
            .from(noteFoldersTable)
            .where(and(eq(noteFoldersTable.id, targetFolderId), eq(noteFoldersTable.userId, userId)))
            .get();
          if (!folder) {
            return jsonError(c, 'Folder not found', 'FOLDER_NOT_FOUND', 404);
          }
        }
        updates.folderId = targetFolderId;
        break;
      }
      case 'color':
        updates.color = typeof data?.color === 'string' ? data.color : 'default';
        break;
    }

    await db
      .update(notesTable)
      .set(updates)
      .where(and(eq(notesTable.userId, userId), inArray(notesTable.id, noteIds)));

    return jsonOk(c, { updated: noteIds.length });
  } catch (err) {
    console.error('POST /api/mind/notes/batch error:', err);
    return jsonError(c, 'Batch action failed', 'NOTE_BATCH_ERROR', 500);
  }
});

// ── POST /api/mind/notes/trash/empty ────────────────
mindNotesRoute.post('/trash/empty', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);

    const trashed = await db
      .select({ id: notesTable.id })
      .from(notesTable)
      .where(and(eq(notesTable.userId, userId), eq(notesTable.isTrashed, 1)))
      .all();

    if (trashed.length > 0) {
      await db
        .delete(notesTable)
        .where(and(eq(notesTable.userId, userId), eq(notesTable.isTrashed, 1)));
    }

    return jsonOk(c, { deleted: trashed.length });
  } catch (err) {
    console.error('POST /api/mind/notes/trash/empty error:', err);
    return jsonError(c, 'Failed to empty trash', 'TRASH_EMPTY_ERROR', 500);
  }
});

// ── POST /api/mind/notes/:id/summarize ──────────────
mindNotesRoute.post('/:id/summarize', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(notesTable)
      .where(and(eq(notesTable.id, id), eq(notesTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Note not found', 'NOT_FOUND', 404);
    }

    let extraPrompt = '';
    try {
      const body = await c.req.json();
      if (typeof body?.extraText === 'string') {
        extraPrompt = body.extraText.trim();
      }
    } catch {
      // Optional JSON body
    }

    const formatted = formatNoteResponse(existing);
    const canvasPages = Array.isArray((formatted.canvasData as { pages?: unknown[] } | null)?.pages)
      ? ((formatted.canvasData as { pages: Array<{ textBoxes?: Array<{ text?: string }>; strokes?: unknown[]; images?: unknown[] }> }).pages)
      : [];

    const canvasTexts = canvasPages
      .flatMap((p) => (p.textBoxes ?? []).map((tb) => (tb.text ?? '').trim()))
      .filter((t) => t.length > 0);
    const totalStrokes = canvasPages.reduce((sum, p) => sum + (p.strokes?.length ?? 0), 0);
    const totalImages = canvasPages.reduce((sum, p) => sum + (p.images?.length ?? 0), 0);

    const checklistLines = formatted.checklist.map(
      (item) => `- [${item.checked ? 'x' : ' '}] ${item.text}`
    );

    const sourceSections = [
      `Title: ${formatted.title}`,
      formatted.studySubject ? `Subject: ${formatted.studySubject}` : '',
      formatted.content ? `Notes:\n${formatted.content}` : '',
      formatted.markedSnippet ? `Highlighted/Marked Snippet:\n${formatted.markedSnippet}` : '',
      checklistLines.length > 0 ? `Checklist:\n${checklistLines.join('\n')}` : '',
      canvasTexts.length > 0 ? `Study Canvas Annotations:\n${canvasTexts.join('\n---\n')}` : '',
      totalStrokes > 0 || totalImages > 0
        ? `Handwritten strokes: ${totalStrokes}, Uploaded diagrams/slides: ${totalImages} across ${canvasPages.length || 1} page(s).`
        : '',
      extraPrompt ? `Additional Highlighted Text:\n${extraPrompt}` : ''
    ]
      .filter(Boolean)
      .join('\n\n');

    let summary = '';
    let generatedBy: 'ai' | 'extractive' = 'ai';

    try {
      const aiResult = await callAi(
        {
          stream: false,
          maxTokens: 650,
          messages: [
            {
              role: 'system',
              content:
                'You are LifeSolver Study Coach. Summarize student notes cleanly into: 1) Core Idea (1-2 sentences), 2) Key Points & Formulas (3-5 crisp bullets), and 3) Quick Self-Test Cues (2 active-recall questions). Keep it concise and scannable.'
            },
            {
              role: 'user',
              content: sourceSections
            }
          ]
        },
        c.env
      );

      if (aiResult instanceof Response) {
        if (aiResult.ok) {
          const json = (await aiResult.json()) as {
            choices?: Array<{ message?: { content?: string } }>;
            response?: string;
          };
          summary = (json.choices?.[0]?.message?.content ?? json.response ?? '').trim();
        }
      } else if (aiResult && typeof aiResult === 'object') {
        const obj = aiResult as { response?: string; result?: { response?: string } };
        summary = (obj.response ?? obj.result?.response ?? '').trim();
      }
    } catch (aiErr) {
      console.warn('Note AI summarize fallback:', aiErr);
    }

    if (!summary) {
      generatedBy = 'extractive';
      const rawPoints = [
        ...canvasTexts,
        ...formatted.content.split(/\r?\n/).map((l) => l.trim()).filter(Boolean),
        ...formatted.checklist.map((i) => i.text.trim()).filter(Boolean)
      ];
      const uniquePoints = Array.from(new Set(rawPoints)).slice(0, 5);
      summary = [
        `Core Idea: ${formatted.title}${formatted.studySubject ? ` (${formatted.studySubject})` : ''}.`,
        formatted.markedSnippet ? `Key Highlight: ${formatted.markedSnippet}` : '',
        uniquePoints.length > 0
          ? `Key Points:\n${uniquePoints.map((p) => `• ${p}`).join('\n')}`
          : '• Annotated study sheet ready for active recall review.',
        totalStrokes > 0
          ? `Canvas Activity: ${totalStrokes} ink strokes across ${canvasPages.length || 1} page(s).`
          : ''
      ]
        .filter(Boolean)
        .join('\n\n');
    }

    const now = new Date().toISOString();
    await db
      .update(notesTable)
      .set({ aiSummary: summary, updatedAt: now })
      .where(and(eq(notesTable.id, id), eq(notesTable.userId, userId)));

    const updated = await db
      .select()
      .from(notesTable)
      .where(and(eq(notesTable.id, id), eq(notesTable.userId, userId)))
      .get();

    return jsonOk(c, {
      summary,
      generatedBy,
      note: formatNoteResponse(updated!)
    });
  } catch (err) {
    console.error('POST /api/mind/notes/:id/summarize error:', err);
    return jsonError(c, 'Failed to summarize note', 'NOTE_SUMMARIZE_ERROR', 500);
  }
});

// ── POST /api/mind/notes/:id/share ──────────────────
mindNotesRoute.post('/:id/share', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    let body: { expiresInDays?: number } = {};
    try {
      body = await c.req.json();
    } catch {
      // optional body
    }

    const existing = await db
      .select({ id: notesTable.id, title: notesTable.title })
      .from(notesTable)
      .where(and(eq(notesTable.id, id), eq(notesTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Note not found', 'NOT_FOUND', 404);
    }

    const rawDays = Number(body?.expiresInDays ?? 7);
    const expiresInDays = Number.isFinite(rawDays)
      ? Math.min(Math.max(Math.round(rawDays), 1), 90)
      : 7;

    const bytes = new Uint8Array(18);
    crypto.getRandomValues(bytes);
    const token = Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');

    const now = new Date();
    const expiresAtDate = new Date(now.getTime() + expiresInDays * 24 * 60 * 60 * 1000);
    const expiresAt = expiresAtDate.toISOString();
    const shareId = crypto.randomUUID();

    await db.insert(noteShareLinksTable).values({
      id: shareId,
      noteId: existing.id,
      userId,
      token,
      permission: 'view',
      expiresAt,
      createdAt: now.toISOString()
    });

    const origin = c.env.FRONTEND_URL || new URL(c.req.url).origin;
    const shareUrl = `${origin.replace(/\/$/, '')}/mind/shared/${token}`;

    return jsonOk(
      c,
      {
        id: shareId,
        noteId: existing.id,
        token,
        permission: 'view',
        expiresAt,
        shareUrl
      },
      201
    );
  } catch (err) {
    console.error('POST /api/mind/notes/:id/share error:', err);
    return jsonError(c, 'Failed to create share link', 'NOTE_SHARE_ERROR', 500);
  }
});

// ── DELETE /api/mind/notes/:id ──────────────────────
mindNotesRoute.delete('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select({ id: notesTable.id })
      .from(notesTable)
      .where(and(eq(notesTable.id, id), eq(notesTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Note not found', 'NOT_FOUND', 404);
    }

    await db
      .delete(notesTable)
      .where(and(eq(notesTable.id, id), eq(notesTable.userId, userId)));

    return jsonOk(c, { deleted: true, id });
  } catch (err) {
    console.error('DELETE /api/mind/notes/:id error:', err);
    return jsonError(c, 'Failed to delete note', 'NOTE_DELETE_ERROR', 500);
  }
});
