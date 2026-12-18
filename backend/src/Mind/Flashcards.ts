import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, asc } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { flashcardsTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { assertOwnedNote } from '../_core/ownership';
import type { Env, AppVariables } from '../types';

export const mindFlashcardsRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

mindFlashcardsRoute.use('*', authMiddleware);

const createCardSchema = z.object({
  front: z.string().trim().min(1, 'Front prompt is required'),
  back: z.string().trim().min(1, 'Back answer is required'),
  deckName: z.string().trim().default('General'),
  noteId: z.string().optional().nullable()
});

const reviewCardSchema = z.object({
  quality: z.number().int().min(0).max(5) // SM-2: 0-2 fail, 3 hard, 4 good, 5 easy
});

// ── GET /api/mind/flashcards ────────────────────────
mindFlashcardsRoute.get('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const dueOnly = c.req.query('dueOnly') === '1';
    const deckName = c.req.query('deckName');
    const noteId = c.req.query('noteId');
    const db = getDb(c.env);

    const conditions = [eq(flashcardsTable.userId, userId)];
    if (deckName) conditions.push(eq(flashcardsTable.deckName, deckName));
    if (noteId) conditions.push(eq(flashcardsTable.noteId, noteId));

    const rows = await db
      .select()
      .from(flashcardsTable)
      .where(and(...conditions))
      .orderBy(asc(flashcardsTable.nextReviewDate), asc(flashcardsTable.createdAt))
      .all();

    const todayIso = new Date().toISOString().slice(0, 10);
    const cards = rows
      .filter((r) => !dueOnly || r.nextReviewDate.slice(0, 10) <= todayIso)
      .map((r) => ({
        id: r.id,
        front: r.front,
        back: r.back,
        deckName: r.deckName || 'General',
        repetitions: r.repetitions ?? 0,
        interval: r.interval ?? 1,
        easeFactor: r.easeFactor ?? 2.5,
        nextReviewDate: r.nextReviewDate,
        noteId: r.noteId ?? null,
        isDue: r.nextReviewDate.slice(0, 10) <= todayIso,
        createdAt: r.createdAt
      }));

    return jsonOk(c, { flashcards: cards });
  } catch (err) {
    console.error('GET /api/mind/flashcards error:', err);
    return jsonError(c, 'Failed to load flashcards', 'FLASHCARDS_LOAD_ERROR', 500);
  }
});

// ── POST /api/mind/flashcards ───────────────────────
mindFlashcardsRoute.post('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createCardSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid flashcard', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    if (parsed.data.noteId) {
      const ownedNote = await assertOwnedNote(db, userId, parsed.data.noteId);
      if (!ownedNote) {
        return jsonError(c, 'Linked note not found', 'NOT_FOUND', 404);
      }
    }
    const id = crypto.randomUUID();
    const todayIso = new Date().toISOString().slice(0, 10);
    const now = new Date().toISOString();

    await db.insert(flashcardsTable).values({
      id,
      userId,
      front: parsed.data.front,
      back: parsed.data.back,
      deckName: parsed.data.deckName || 'General',
      repetitions: 0,
      interval: 1,
      easeFactor: 2.5,
      nextReviewDate: todayIso,
      noteId: parsed.data.noteId ?? null,
      createdAt: now
    });

    return jsonOk(
      c,
      {
        flashcard: {
          id,
          front: parsed.data.front,
          back: parsed.data.back,
          deckName: parsed.data.deckName || 'General',
          repetitions: 0,
          interval: 1,
          easeFactor: 2.5,
          nextReviewDate: todayIso,
          noteId: parsed.data.noteId ?? null,
          isDue: true,
          createdAt: now
        }
      },
      201
    );
  } catch (err) {
    console.error('POST /api/mind/flashcards error:', err);
    return jsonError(c, 'Failed to create flashcard', 'FLASHCARD_CREATE_ERROR', 500);
  }
});

// ── POST /api/mind/flashcards/:id/review ────────────
mindFlashcardsRoute.post('/:id/review', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = reviewCardSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, 'Quality must be between 0 and 5', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const card = await db
      .select()
      .from(flashcardsTable)
      .where(and(eq(flashcardsTable.id, id), eq(flashcardsTable.userId, userId)))
      .get();

    if (!card) {
      return jsonError(c, 'Flashcard not found', 'NOT_FOUND', 404);
    }

    // Standard SuperMemo SM-2 algorithm
    const q = parsed.data.quality;
    let repetitions = card.repetitions ?? 0;
    let interval = card.interval ?? 1;
    let easeFactor = card.easeFactor ?? 2.5;

    if (q < 3) {
      repetitions = 0;
      interval = 1;
    } else {
      if (repetitions === 0) {
        interval = 1;
      } else if (repetitions === 1) {
        interval = 6;
      } else {
        interval = Math.round(interval * easeFactor);
      }
      repetitions += 1;
    }

    easeFactor = Math.max(1.3, easeFactor + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02)));

    const nextDate = new Date();
    nextDate.setUTCDate(nextDate.getUTCDate() + interval);
    const nextReviewDate = nextDate.toISOString().slice(0, 10);

    await db
      .update(flashcardsTable)
      .set({ repetitions, interval, easeFactor, nextReviewDate })
      .where(and(eq(flashcardsTable.id, id), eq(flashcardsTable.userId, userId)));

    return jsonOk(c, {
      flashcard: {
        id: card.id,
        front: card.front,
        back: card.back,
        deckName: card.deckName || 'General',
        repetitions,
        interval,
        easeFactor,
        nextReviewDate,
        noteId: card.noteId ?? null,
        isDue: false,
        createdAt: card.createdAt
      }
    });
  } catch (err) {
    console.error('POST /api/mind/flashcards/:id/review error:', err);
    return jsonError(c, 'Failed to review flashcard', 'FLASHCARD_REVIEW_ERROR', 500);
  }
});

// ── DELETE /api/mind/flashcards/:id ─────────────────
mindFlashcardsRoute.delete('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    await db
      .delete(flashcardsTable)
      .where(and(eq(flashcardsTable.id, id), eq(flashcardsTable.userId, userId)));

    return jsonOk(c, { deleted: true, id });
  } catch (err) {
    console.error('DELETE /api/mind/flashcards/:id error:', err);
    return jsonError(c, 'Failed to delete flashcard', 'FLASHCARD_DELETE_ERROR', 500);
  }
});
