import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, asc, desc, inArray } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { mcqsTable, notesTable, noteFoldersTable, type McqItem } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { assertOwnedNote, assertOwnedNoteFolder } from '../_core/ownership';
import type { Env, AppVariables } from '../types';

export const mindMcqsRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

mindMcqsRoute.use('*', authMiddleware);

const DIFFICULTIES = ['easy', 'medium', 'hard'] as const;
type McqDifficulty = (typeof DIFFICULTIES)[number];

function parseOptions(raw: string): string[] {
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed.map((x) => String(x)) : [];
  } catch {
    return [];
  }
}

function normalizeTags(raw: unknown): string[] {
  if (!raw) return [];
  let arr: unknown[] = [];
  if (Array.isArray(raw)) {
    arr = raw;
  } else if (typeof raw === 'string') {
    const trimmed = raw.trim();
    if (!trimmed) return [];
    if (trimmed.startsWith('[')) {
      try {
        const parsed = JSON.parse(trimmed);
        if (Array.isArray(parsed)) arr = parsed;
      } catch {
        arr = trimmed.split(',');
      }
    } else {
      arr = trimmed.split(',');
    }
  }
  const seen = new Set<string>();
  const out: string[] = [];
  for (const entry of arr) {
    const tag = String(entry ?? '')
      .trim()
      .replace(/^#+/, '')
      .slice(0, 40);
    if (!tag) continue;
    const key = tag.toLowerCase();
    if (seen.has(key)) continue;
    seen.add(key);
    out.push(tag);
    if (out.length >= 20) break;
  }
  return out;
}

function normalizeDifficulty(raw: unknown): McqDifficulty {
  const val = String(raw ?? 'medium').trim().toLowerCase();
  if (val === 'easy' || val === 'hard' || val === 'medium') return val;
  return 'medium';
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
      if (!visited.has(childId)) queue.push(childId);
    }
  }
  return Array.from(visited);
}

export function formatMcqResponse(row: McqItem) {
  return {
    id: row.id,
    partName: row.partName || 'Part 1',
    subject: row.subject || 'General',
    question: row.question,
    options: parseOptions(row.optionsJson),
    correctIndex: row.correctIndex ?? 0,
    explanation: row.explanation ?? '',
    isImportant: Boolean(row.isImportant),
    attemptsCount: row.attemptsCount ?? 0,
    correctCount: row.correctCount ?? 0,
    lastResult: row.lastResult ?? null,
    noteId: row.noteId ?? null,
    folderId: row.folderId ?? null,
    tags: normalizeTags(row.tags),
    difficulty: normalizeDifficulty(row.difficulty),
    lastReviewedAt: row.lastReviewedAt ?? null,
    createdAt: row.createdAt ?? new Date().toISOString(),
    updatedAt: row.updatedAt ?? row.createdAt ?? new Date().toISOString()
  };
}

function normalizeMcqItem(
  raw: Record<string, unknown>,
  defaultPart: string,
  defaultSubject: string,
  defaultFolderId: string | null,
  defaultTags: string[],
  defaultDifficulty: McqDifficulty
) {
  const rawId = typeof raw.id === 'string' && raw.id.trim().length > 0 ? raw.id.trim() : crypto.randomUUID();
  const partName = String(raw.partName ?? raw.part ?? raw.partId ?? defaultPart).trim() || 'Part 1';
  const subject = String(raw.subject ?? raw.topic ?? defaultSubject).trim() || 'General';
  const question = String(raw.question ?? raw.q ?? raw.prompt ?? '').trim();
  const rawOptions = Array.isArray(raw.options)
    ? raw.options
    : Array.isArray(raw.choices)
      ? raw.choices
      : [];
  const options = rawOptions.map((o) => String(o).trim()).filter(Boolean);

  let correctIndex = 0;
  if (typeof raw.correctIndex === 'number') {
    correctIndex = raw.correctIndex;
  } else if (typeof raw.answerIndex === 'number') {
    correctIndex = raw.answerIndex;
  } else if (typeof raw.correct === 'number') {
    correctIndex = raw.correct;
  } else if (typeof raw.answer === 'number') {
    correctIndex = raw.answer;
  } else if (typeof raw.answer === 'string' && options.length > 0) {
    const idx = options.findIndex(
      (o) => o.toLowerCase() === String(raw.answer).trim().toLowerCase()
    );
    if (idx >= 0) {
      correctIndex = idx;
    } else {
      const letterIdx = 'abcd'.indexOf(String(raw.answer).trim().toLowerCase());
      if (letterIdx >= 0 && letterIdx < options.length) correctIndex = letterIdx;
    }
  }

  if (options.length > 0) {
    correctIndex = Math.max(0, Math.min(options.length - 1, Math.trunc(correctIndex)));
  } else {
    correctIndex = 0;
  }

  const explanation = String(raw.explanation ?? raw.note ?? raw.reason ?? '').trim();
  const isImportant = raw.isImportant === true || raw.isImportant === 1 || raw.important === true ? 1 : 0;
  const noteId = typeof raw.noteId === 'string' && raw.noteId.trim() ? raw.noteId.trim() : null;
  const folderId =
    raw.folderId === null
      ? null
      : typeof raw.folderId === 'string' && raw.folderId.trim()
        ? raw.folderId.trim()
        : defaultFolderId;
  const itemTags = raw.tags !== undefined ? normalizeTags(raw.tags) : [];
  const tags = normalizeTags([...defaultTags, ...itemTags]);
  const difficulty = raw.difficulty !== undefined ? normalizeDifficulty(raw.difficulty) : defaultDifficulty;

  return {
    id: rawId,
    partName,
    subject,
    question,
    options,
    correctIndex,
    explanation,
    isImportant,
    noteId,
    folderId,
    tags,
    difficulty
  };
}

const createMcqSchema = z.object({
  id: z.string().trim().optional(),
  partName: z.string().trim().min(1).default('Part 1'),
  subject: z.string().trim().min(1).default('General'),
  question: z.string().trim().min(1, 'Question is required'),
  options: z.array(z.string().trim().min(1)).min(2, 'At least 2 options required'),
  correctIndex: z.number().int().min(0).default(0),
  explanation: z.string().optional().default(''),
  isImportant: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional().default(false),
  noteId: z.string().optional().nullable(),
  folderId: z.string().optional().nullable(),
  tags: z.array(z.string().trim().max(40)).max(20).optional().default([]),
  difficulty: z.enum(DIFFICULTIES).optional().default('medium')
});

const updateMcqSchema = z.object({
  partName: z.string().trim().min(1).optional(),
  subject: z.string().trim().min(1).optional(),
  question: z.string().trim().min(1).optional(),
  options: z.array(z.string().trim().min(1)).min(2).optional(),
  correctIndex: z.number().int().min(0).optional(),
  explanation: z.string().optional(),
  isImportant: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional(),
  noteId: z.string().optional().nullable(),
  folderId: z.string().optional().nullable(),
  tags: z.array(z.string().trim().max(40)).max(20).optional(),
  difficulty: z.enum(DIFFICULTIES).optional()
});

// ── GET /api/mind/mcqs ──────────────────────────────
mindMcqsRoute.get('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const partName = (c.req.query('partName') || '').trim();
    const subject = (c.req.query('subject') || '').trim();
    const folderId = (c.req.query('folderId') || '').trim();
    const tag = (c.req.query('tag') || '').trim().toLowerCase();
    const difficulty = (c.req.query('difficulty') || '').trim().toLowerCase();
    const division = (c.req.query('division') || 'all').trim().toLowerCase();
    const importantOnly = c.req.query('importantOnly') === '1';
    const search = (c.req.query('search') || '').trim().toLowerCase();
    const db = getDb(c.env);

    const conditions = [eq(mcqsTable.userId, userId)];
    if (partName) conditions.push(eq(mcqsTable.partName, partName));
    if (subject) conditions.push(eq(mcqsTable.subject, subject));
    if (importantOnly) conditions.push(eq(mcqsTable.isImportant, 1));
    if (folderId) {
      const folderIds = await collectDescendantFolderIds(db, userId, folderId);
      conditions.push(inArray(mcqsTable.folderId, folderIds));
    }

    const rows = await db
      .select()
      .from(mcqsTable)
      .where(and(...conditions))
      .orderBy(asc(mcqsTable.partName), desc(mcqsTable.isImportant), asc(mcqsTable.createdAt))
      .all();

    const allFormatted = rows.map(formatMcqResponse);
    const parts = Array.from(new Set(allFormatted.map((r) => r.partName || 'Part 1')));
    const tagSet = new Set<string>();
    for (const m of allFormatted) {
      for (const t of m.tags) tagSet.add(t);
    }
    const uniqueTags = Array.from(tagSet).sort((a, b) => a.localeCompare(b));

    let formatted = allFormatted;
    if (tag) {
      formatted = formatted.filter((m) => m.tags.some((t) => t.toLowerCase() === tag));
    }
    if (difficulty && (difficulty === 'easy' || difficulty === 'medium' || difficulty === 'hard')) {
      formatted = formatted.filter((m) => m.difficulty === difficulty);
    }
    switch (division) {
      case 'important':
        formatted = formatted.filter((m) => m.isImportant);
        break;
      case 'mistakes':
        formatted = formatted.filter((m) => m.lastResult === 'wrong' || m.attemptsCount > m.correctCount);
        break;
      case 'recent':
        formatted = formatted
          .filter((m) => Boolean(m.lastReviewedAt))
          .sort((a, b) => (b.lastReviewedAt ?? '').localeCompare(a.lastReviewedAt ?? ''));
        break;
      case 'unattempted':
        formatted = formatted.filter((m) => m.attemptsCount === 0);
        break;
      case 'mastered':
        formatted = formatted.filter((m) => m.attemptsCount > 0 && m.lastResult === 'correct');
        break;
      default:
        break;
    }
    if (search) {
      formatted = formatted.filter(
        (m) =>
          m.question.toLowerCase().includes(search) ||
          m.partName.toLowerCase().includes(search) ||
          m.subject.toLowerCase().includes(search) ||
          m.id.toLowerCase().includes(search) ||
          m.tags.some((t) => t.toLowerCase().includes(search)) ||
          m.options.some((o) => o.toLowerCase().includes(search))
      );
    }

    const totalAttempts = allFormatted.reduce((s, r) => s + r.attemptsCount, 0);
    const totalCorrect = allFormatted.reduce((s, r) => s + r.correctCount, 0);

    return jsonOk(c, {
      mcqs: formatted,
      parts,
      tags: uniqueTags,
      stats: {
        total: allFormatted.length,
        important: allFormatted.filter((m) => m.isImportant).length,
        mistakes: allFormatted.filter((m) => m.lastResult === 'wrong' || m.attemptsCount > m.correctCount).length,
        reviewed: allFormatted.filter((m) => Boolean(m.lastReviewedAt)).length,
        unattempted: allFormatted.filter((m) => m.attemptsCount === 0).length,
        mastered: allFormatted.filter((m) => m.attemptsCount > 0 && m.lastResult === 'correct').length,
        accuracyPct: totalAttempts > 0 ? Math.round((totalCorrect / totalAttempts) * 100) : 0
      }
    });
  } catch (err) {
    console.error('GET /api/mind/mcqs error:', err);
    return jsonError(c, 'Failed to load MCQs', 'MCQS_LOAD_ERROR', 500);
  }
});

// ── POST /api/mind/mcqs ─────────────────────────────
mindMcqsRoute.post('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createMcqSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid MCQ payload', 'VALIDATION_ERROR', 400);
    }

    const data = parsed.data;
    const db = getDb(c.env);
    if (data.noteId) {
      const ownedNote = await assertOwnedNote(db, userId, data.noteId);
      if (!ownedNote) {
        return jsonError(c, 'Linked note not found', 'NOT_FOUND', 404);
      }
    }
    if (data.folderId) {
      const ownedFolder = await assertOwnedNoteFolder(db, userId, data.folderId);
      if (!ownedFolder) {
        return jsonError(c, 'Folder not found', 'FOLDER_NOT_FOUND', 404);
      }
    }

    let id = data.id && data.id.length > 0 ? data.id : crypto.randomUUID();
    const safeCorrectIndex = Math.max(0, Math.min(data.options.length - 1, data.correctIndex));
    const isImportantInt = data.isImportant === true || data.isImportant === 1 ? 1 : 0;
    const tagsJson = JSON.stringify(normalizeTags(data.tags));
    const now = new Date().toISOString();

    const globalRow = data.id
      ? await db
          .select({ id: mcqsTable.id, userId: mcqsTable.userId })
          .from(mcqsTable)
          .where(eq(mcqsTable.id, id))
          .get()
      : undefined;

    if (globalRow && globalRow.userId !== userId) {
      id = crypto.randomUUID();
    }
    const isUserOwnedUpdate = Boolean(globalRow && globalRow.userId === userId);

    const row = isUserOwnedUpdate
      ? await db
          .update(mcqsTable)
          .set({
            partName: data.partName,
            subject: data.subject,
            question: data.question,
            optionsJson: JSON.stringify(data.options),
            correctIndex: safeCorrectIndex,
            explanation: data.explanation ?? '',
            isImportant: isImportantInt,
            noteId: data.noteId ?? null,
            folderId: data.folderId ?? null,
            tags: tagsJson,
            difficulty: data.difficulty,
            updatedAt: now
          })
          .where(and(eq(mcqsTable.id, id), eq(mcqsTable.userId, userId)))
          .returning()
          .get()
      : await db
          .insert(mcqsTable)
          .values({
            id,
            userId,
            partName: data.partName,
            subject: data.subject,
            question: data.question,
            optionsJson: JSON.stringify(data.options),
            correctIndex: safeCorrectIndex,
            explanation: data.explanation ?? '',
            isImportant: isImportantInt,
            attemptsCount: 0,
            correctCount: 0,
            lastResult: null,
            noteId: data.noteId ?? null,
            folderId: data.folderId ?? null,
            tags: tagsJson,
            difficulty: data.difficulty,
            lastReviewedAt: null,
            createdAt: now,
            updatedAt: now
          })
          .returning()
          .get();

    return jsonOk(c, { mcq: formatMcqResponse(row!) }, isUserOwnedUpdate ? 200 : 201);
  } catch (err) {
    console.error('POST /api/mind/mcqs error:', err);
    return jsonError(c, 'Failed to save MCQ', 'MCQ_CREATE_ERROR', 500);
  }
});

// ── POST /api/mind/mcqs/import ──────────────────────
mindMcqsRoute.post('/import', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();

    let defaultPart = 'Part 1';
    let defaultSubject = 'General';
    let defaultFolderId: string | null = null;
    let defaultTags: string[] = [];
    let defaultDifficulty: McqDifficulty = 'medium';
    let rawItems: unknown[] = [];

    if (Array.isArray(body)) {
      rawItems = body;
    } else if (body && typeof body === 'object') {
      const obj = body as Record<string, unknown>;
      if (typeof obj.partName === 'string' && obj.partName.trim()) {
        defaultPart = obj.partName.trim();
      } else if (typeof obj.part === 'string' && obj.part.trim()) {
        defaultPart = obj.part.trim();
      }
      if (typeof obj.subject === 'string' && obj.subject.trim()) {
        defaultSubject = obj.subject.trim();
      }
      if (typeof obj.folderId === 'string' && obj.folderId.trim()) {
        defaultFolderId = obj.folderId.trim();
      }
      if (obj.tags !== undefined) {
        defaultTags = normalizeTags(obj.tags);
      }
      if (obj.difficulty !== undefined) {
        defaultDifficulty = normalizeDifficulty(obj.difficulty);
      }
      if (Array.isArray(obj.mcqs)) rawItems = obj.mcqs;
      else if (Array.isArray(obj.items)) rawItems = obj.items;
      else if (Array.isArray(obj.questions)) rawItems = obj.questions;
      else if (typeof obj.question === 'string') rawItems = [obj];
    }

    if (rawItems.length === 0) {
      return jsonError(c, 'No MCQ items found in JSON payload', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const now = new Date().toISOString();
    const seenIds = new Set<string>();
    const normalizedItems: Array<ReturnType<typeof normalizeMcqItem>> = [];

    for (const entry of rawItems.slice(0, 250)) {
      if (!entry || typeof entry !== 'object') continue;
      const item = normalizeMcqItem(
        entry as Record<string, unknown>,
        defaultPart,
        defaultSubject,
        defaultFolderId,
        defaultTags,
        defaultDifficulty
      );
      if (!item.question || item.options.length < 2) continue;

      let finalId = item.id;
      if (seenIds.has(finalId)) {
        finalId = `${finalId}_${crypto.randomUUID().slice(0, 6)}`;
      }
      seenIds.add(finalId);
      normalizedItems.push({ ...item, id: finalId });
    }

    if (normalizedItems.length === 0) {
      return jsonError(
        c,
        'No valid MCQs found (each needs question and >= 2 options)',
        'VALIDATION_ERROR',
        400
      );
    }

    // Verify ownership of referenced noteIds
    const noteIds = Array.from(
      new Set(normalizedItems.map((it) => it.noteId).filter((nid): nid is string => Boolean(nid)))
    );
    if (noteIds.length > 0) {
      const ownedNoteSet = new Set<string>();
      for (let i = 0; i < noteIds.length; i += 80) {
        const slice = noteIds.slice(i, i + 80);
        const rows = await db
          .select({ id: notesTable.id })
          .from(notesTable)
          .where(and(eq(notesTable.userId, userId), inArray(notesTable.id, slice)))
          .all();
        for (const r of rows) ownedNoteSet.add(r.id);
      }
      if (noteIds.some((nid) => !ownedNoteSet.has(nid))) {
        return jsonError(c, 'One or more linked notes were not found', 'NOT_FOUND', 404);
      }
    }

    // Verify ownership of referenced folderIds
    const folderIds = Array.from(
      new Set(normalizedItems.map((it) => it.folderId).filter((fid): fid is string => Boolean(fid)))
    );
    if (folderIds.length > 0) {
      const ownedFolderSet = new Set<string>();
      for (let i = 0; i < folderIds.length; i += 80) {
        const slice = folderIds.slice(i, i + 80);
        const rows = await db
          .select({ id: noteFoldersTable.id })
          .from(noteFoldersTable)
          .where(and(eq(noteFoldersTable.userId, userId), inArray(noteFoldersTable.id, slice)))
          .all();
        for (const r of rows) ownedFolderSet.add(r.id);
      }
      if (folderIds.some((fid) => !ownedFolderSet.has(fid))) {
        return jsonError(c, 'One or more folders were not found', 'FOLDER_NOT_FOUND', 404);
      }
    }

    const candidateIds = normalizedItems.map((it) => it.id);
    const existingOwnerById = new Map<string, string>();
    for (let i = 0; i < candidateIds.length; i += 80) {
      const slice = candidateIds.slice(i, i + 80);
      const rows = await db
        .select({ id: mcqsTable.id, userId: mcqsTable.userId })
        .from(mcqsTable)
        .where(inArray(mcqsTable.id, slice))
        .all();
      for (const r of rows) existingOwnerById.set(r.id, r.userId);
    }

    const writeOps: any[] = [];
    for (const item of normalizedItems) {
      const owner = existingOwnerById.get(item.id);
      if (owner === userId) {
        writeOps.push(
          db
            .update(mcqsTable)
            .set({
              partName: item.partName,
              subject: item.subject,
              question: item.question,
              optionsJson: JSON.stringify(item.options),
              correctIndex: item.correctIndex,
              explanation: item.explanation,
              isImportant: item.isImportant,
              noteId: item.noteId,
              folderId: item.folderId,
              tags: JSON.stringify(item.tags),
              difficulty: item.difficulty,
              updatedAt: now
            })
            .where(and(eq(mcqsTable.id, item.id), eq(mcqsTable.userId, userId)))
            .returning()
        );
      } else {
        const insertId = owner && owner !== userId ? crypto.randomUUID() : item.id;
        writeOps.push(
          db
            .insert(mcqsTable)
            .values({
              id: insertId,
              userId,
              partName: item.partName,
              subject: item.subject,
              question: item.question,
              optionsJson: JSON.stringify(item.options),
              correctIndex: item.correctIndex,
              explanation: item.explanation,
              isImportant: item.isImportant,
              attemptsCount: 0,
              correctCount: 0,
              lastResult: null,
              noteId: item.noteId,
              folderId: item.folderId,
              tags: JSON.stringify(item.tags),
              difficulty: item.difficulty,
              lastReviewedAt: null,
              createdAt: now,
              updatedAt: now
            })
            .returning()
        );
      }
    }

    const saved: ReturnType<typeof formatMcqResponse>[] = [];
    for (let i = 0; i < writeOps.length; i += 20) {
      const chunk = writeOps.slice(i, i + 20);
      const batchRes = await (db.batch as any)(chunk);
      for (const rows of batchRes as McqItem[][]) {
        if (Array.isArray(rows)) {
          for (const row of rows) {
            if (row) saved.push(formatMcqResponse(row));
          }
        }
      }
    }

    return jsonOk(c, { imported: saved.length, mcqs: saved }, 201);
  } catch (err) {
    console.error('POST /api/mind/mcqs/import error:', err);
    return jsonError(c, 'Failed to import MCQs JSON', 'MCQ_IMPORT_ERROR', 500);
  }
});

// ── PUT /api/mind/mcqs/:id ──────────────────────────
mindMcqsRoute.put('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateMcqSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid MCQ update', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const existing = await db
      .select()
      .from(mcqsTable)
      .where(and(eq(mcqsTable.id, id), eq(mcqsTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'MCQ not found', 'NOT_FOUND', 404);
    }

    const d = parsed.data;
    if (d.noteId) {
      const ownedNote = await assertOwnedNote(db, userId, d.noteId);
      if (!ownedNote) {
        return jsonError(c, 'Linked note not found', 'NOT_FOUND', 404);
      }
    }
    if (d.folderId) {
      const ownedFolder = await assertOwnedNoteFolder(db, userId, d.folderId);
      if (!ownedFolder) {
        return jsonError(c, 'Folder not found', 'FOLDER_NOT_FOUND', 404);
      }
    }

    const updates: Partial<typeof mcqsTable.$inferInsert> = {
      updatedAt: new Date().toISOString()
    };

    if (d.partName !== undefined) updates.partName = d.partName;
    if (d.subject !== undefined) updates.subject = d.subject;
    if (d.question !== undefined) updates.question = d.question;
    if (d.options !== undefined) updates.optionsJson = JSON.stringify(d.options);
    if (d.correctIndex !== undefined) {
      const len = d.options ? d.options.length : parseOptions(existing.optionsJson).length;
      updates.correctIndex = Math.max(0, Math.min(Math.max(0, len - 1), d.correctIndex));
    }
    if (d.explanation !== undefined) updates.explanation = d.explanation;
    if (d.isImportant !== undefined) {
      updates.isImportant = d.isImportant === true || d.isImportant === 1 ? 1 : 0;
    }
    if (d.noteId !== undefined) updates.noteId = d.noteId;
    if (d.folderId !== undefined) updates.folderId = d.folderId;
    if (d.tags !== undefined) updates.tags = JSON.stringify(normalizeTags(d.tags));
    if (d.difficulty !== undefined) updates.difficulty = d.difficulty;

    const updated = await db
      .update(mcqsTable)
      .set(updates)
      .where(and(eq(mcqsTable.id, id), eq(mcqsTable.userId, userId)))
      .returning()
      .get();

    return jsonOk(c, { mcq: formatMcqResponse(updated ?? existing) });
  } catch (err) {
    console.error('PUT /api/mind/mcqs/:id error:', err);
    return jsonError(c, 'Failed to update MCQ', 'MCQ_UPDATE_ERROR', 500);
  }
});

// ── POST /api/mind/mcqs/:id/attempt ─────────────────
mindMcqsRoute.post('/:id/attempt', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const selectedIndex = Number(body?.selectedIndex);

    if (!Number.isInteger(selectedIndex) || selectedIndex < 0) {
      return jsonError(c, 'Valid selectedIndex is required', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const existing = await db
      .select()
      .from(mcqsTable)
      .where(and(eq(mcqsTable.id, id), eq(mcqsTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'MCQ not found', 'NOT_FOUND', 404);
    }

    const isCorrect = selectedIndex === existing.correctIndex;
    const attemptsCount = (existing.attemptsCount ?? 0) + 1;
    const correctCount = (existing.correctCount ?? 0) + (isCorrect ? 1 : 0);
    const lastResult = isCorrect ? 'correct' : 'wrong';
    const now = new Date().toISOString();

    const updated = await db
      .update(mcqsTable)
      .set({
        attemptsCount,
        correctCount,
        lastResult,
        lastReviewedAt: now,
        updatedAt: now
      })
      .where(and(eq(mcqsTable.id, id), eq(mcqsTable.userId, userId)))
      .returning()
      .get();

    return jsonOk(c, { isCorrect, mcq: formatMcqResponse(updated ?? existing) });
  } catch (err) {
    console.error('POST /api/mind/mcqs/:id/attempt error:', err);
    return jsonError(c, 'Failed to record MCQ attempt', 'MCQ_ATTEMPT_ERROR', 500);
  }
});

// ── DELETE /api/mind/mcqs/:id ───────────────────────
mindMcqsRoute.delete('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select({ id: mcqsTable.id })
      .from(mcqsTable)
      .where(and(eq(mcqsTable.id, id), eq(mcqsTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'MCQ not found', 'NOT_FOUND', 404);
    }

    await db
      .delete(mcqsTable)
      .where(and(eq(mcqsTable.id, id), eq(mcqsTable.userId, userId)));

    return jsonOk(c, { deleted: true, id });
  } catch (err) {
    console.error('DELETE /api/mind/mcqs/:id error:', err);
    return jsonError(c, 'Failed to delete MCQ', 'MCQ_DELETE_ERROR', 500);
  }
});
