import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, or, ne, sql, inArray } from 'drizzle-orm';
import { getDb } from '../_core/db';
import {
  usersTable,
  noteFoldersTable,
  notesTable,
  flashcardsTable,
  mcqsTable
} from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import type { Env, AppVariables } from '../types';

export const mindShareRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

mindShareRoute.use('*', authMiddleware);

// Simple per-user sliding-window lookup rate limiter (30 queries / 60s)
const lookupBuckets = new Map<string, number[]>();

function checkLookupRateLimit(userId: string): boolean {
  const now = Date.now();
  const windowMs = 60_000;
  const maxReqs = 30;
  const prev = lookupBuckets.get(userId) ?? [];
  const recent = prev.filter((ts) => now - ts < windowMs);
  if (recent.length >= maxReqs) {
    lookupBuckets.set(userId, recent);
    return false;
  }
  recent.push(now);
  lookupBuckets.set(userId, recent);
  return true;
}

function maskEmail(email: string): string {
  const trimmed = email.trim();
  const atIdx = trimmed.indexOf('@');
  if (atIdx <= 0) return '***';
  const local = trimmed.slice(0, atIdx);
  const domain = trimmed.slice(atIdx);
  if (local.length <= 2) return `${local[0] ?? '*'}***${domain}`;
  return `${local.slice(0, 2)}***${local.slice(-1)}${domain}`;
}

const snapshotShareSchema = z.object({
  recipientUserId: z.string().trim().min(1, 'recipientUserId is required').max(120)
});

async function getOrCreateSharedRootFolder(
  db: ReturnType<typeof getDb>,
  recipientUserId: string,
  senderName: string
): Promise<{ id: string; name: string }> {
  const safeSender = senderName.trim() || 'LifeSolver User';
  const folderName = `Shared from ${safeSender}`;

  const existing = await db
    .select({ id: noteFoldersTable.id, name: noteFoldersTable.name })
    .from(noteFoldersTable)
    .where(
      and(
        eq(noteFoldersTable.userId, recipientUserId),
        eq(noteFoldersTable.name, folderName),
        sql`${noteFoldersTable.parentFolderId} IS NULL`
      )
    )
    .get();

  if (existing) return existing;

  const id = crypto.randomUUID();
  await db.insert(noteFoldersTable).values({
    id,
    userId: recipientUserId,
    name: folderName,
    parentFolderId: null,
    color: '#06b6d4',
    icon: 'share-2',
    orderIndex: 0,
    isCollapsed: 0
  });
  return { id, name: folderName };
}

// ── GET /api/mind/share/lookup?q=<email|name> ───────────────────────────────
mindShareRoute.get('/lookup', async (c) => {
  try {
    const userId = c.get('userId')!;
    if (!checkLookupRateLimit(userId)) {
      return c.json(
        {
          ok: false,
          error: {
            code: 'RATE_LIMITED',
            message: 'Too many account lookups. Please wait a minute and try again.'
          }
        },
        429
      );
    }

    const rawQ = (c.req.query('q') ?? '').trim();
    if (rawQ.length < 2) {
      return jsonOk(c, { users: [], query: rawQ });
    }

    const qLower = rawQ.toLowerCase();
    const db = getDb(c.env);
    const pattern = `%${qLower}%`;

    const matches = await db
      .select({
        id: usersTable.id,
        name: usersTable.name,
        email: usersTable.email,
        avatarUrl: usersTable.avatarUrl,
        isVerified: usersTable.isVerified
      })
      .from(usersTable)
      .where(
        and(
          ne(usersTable.id, userId),
          or(
            sql`lower(${usersTable.email}) = ${qLower}`,
            sql`lower(${usersTable.name}) LIKE ${pattern}`,
            sql`lower(${usersTable.email}) LIKE ${`${qLower}%`}`
          )
        )
      )
      .limit(10)
      .all();

    // Prioritize exact email matches first
    matches.sort((a, b) => {
      const aExact = a.email.toLowerCase() === qLower ? 1 : 0;
      const bExact = b.email.toLowerCase() === qLower ? 1 : 0;
      return bExact - aExact;
    });

    return jsonOk(c, {
      query: rawQ,
      users: matches.map((u) => {
        const isExact = u.email.toLowerCase() === qLower;
        return {
          id: u.id,
          name: u.name,
          email: isExact ? u.email : maskEmail(u.email),
          exactEmailMatch: isExact,
          avatarUrl: u.avatarUrl ?? null,
          isVerified: u.isVerified === 1
        };
      })
    });
  } catch (err) {
    console.error('GET /api/mind/share/lookup error:', err);
    return jsonError(c, 'Failed to look up account', 'SHARE_LOOKUP_ERROR', 500);
  }
});

// ── POST /api/mind/share/note/:id ───────────────────────────────────────────
// Creates a one-time independent snapshot copy of a single note (+ linked
// flashcards & MCQs) inside the recipient's LifeSolver account.
mindShareRoute.post('/note/:id', async (c) => {
  try {
    const senderId = c.get('userId')!;
    const noteId = c.req.param('id');
    const body = await c.req.json().catch(() => null);
    const parsed = snapshotShareSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, 'Invalid recipientUserId', 'VALIDATION_ERROR', 400);
    }
    const { recipientUserId } = parsed.data;
    if (recipientUserId === senderId) {
      return jsonError(c, 'Cannot share a snapshot to your own account', 'SELF_SHARE', 400);
    }

    const db = getDb(c.env);

    const [sender, recipient, sourceNote] = await Promise.all([
      db
        .select({ id: usersTable.id, name: usersTable.name })
        .from(usersTable)
        .where(eq(usersTable.id, senderId))
        .get(),
      db
        .select({ id: usersTable.id, name: usersTable.name })
        .from(usersTable)
        .where(eq(usersTable.id, recipientUserId))
        .get(),
      db
        .select()
        .from(notesTable)
        .where(and(eq(notesTable.id, noteId), eq(notesTable.userId, senderId)))
        .get()
    ]);

    if (!recipient) {
      return jsonError(c, 'Recipient LifeSolver account not found', 'RECIPIENT_NOT_FOUND', 404);
    }
    if (!sourceNote) {
      return jsonError(c, 'Note not found or not owned by you', 'NOTE_NOT_FOUND', 404);
    }

    const sharedFolder = await getOrCreateSharedRootFolder(
      db,
      recipientUserId,
      sender?.name ?? 'LifeSolver User'
    );

    const newNoteId = crypto.randomUUID();
    const nowIso = new Date().toISOString();

    await db.insert(notesTable).values({
      id: newNoteId,
      userId: recipientUserId,
      folderId: sharedFolder.id,
      title: sourceNote.title,
      content: sourceNote.content,
      noteType: sourceNote.noteType,
      checklistJson: sourceNote.checklistJson,
      canvasJson: sourceNote.canvasJson,
      paperPattern: sourceNote.paperPattern,
      paperColor: sourceNote.paperColor,
      studySubject: sourceNote.studySubject,
      aiSummary: sourceNote.aiSummary,
      markedSnippet: sourceNote.markedSnippet,
      tags: sourceNote.tags,
      isPinned: 0,
      isFavorite: 0,
      isImportant: sourceNote.isImportant,
      color: sourceNote.color,
      isArchived: 0,
      isTrashed: 0,
      openCount: 0,
      lastOpenedAt: null,
      updatedAt: nowIso,
      createdAt: nowIso
    });

    // Clone linked flashcards & MCQs independently
    const [linkedCards, linkedMcqs] = await Promise.all([
      db
        .select()
        .from(flashcardsTable)
        .where(and(eq(flashcardsTable.userId, senderId), eq(flashcardsTable.noteId, noteId)))
        .all(),
      db
        .select()
        .from(mcqsTable)
        .where(and(eq(mcqsTable.userId, senderId), eq(mcqsTable.noteId, noteId)))
        .all()
    ]);

    for (const card of linkedCards) {
      await db.insert(flashcardsTable).values({
        id: crypto.randomUUID(),
        userId: recipientUserId,
        front: card.front,
        back: card.back,
        deckName: card.deckName,
        repetitions: 0,
        interval: 1,
        easeFactor: 2.5,
        nextReviewDate: nowIso,
        noteId: newNoteId,
        createdAt: nowIso
      });
    }

    for (const mcq of linkedMcqs) {
      await db.insert(mcqsTable).values({
        id: crypto.randomUUID(),
        userId: recipientUserId,
        partName: mcq.partName,
        subject: mcq.subject,
        question: mcq.question,
        optionsJson: mcq.optionsJson,
        correctIndex: mcq.correctIndex,
        explanation: mcq.explanation,
        isImportant: mcq.isImportant,
        attemptsCount: 0,
        correctCount: 0,
        lastResult: null,
        noteId: newNoteId,
        folderId: sharedFolder.id,
        tags: mcq.tags,
        difficulty: mcq.difficulty,
        lastReviewedAt: null,
        createdAt: nowIso,
        updatedAt: nowIso
      });
    }

    return jsonOk(
      c,
      {
        noteId: newNoteId,
        folderId: sharedFolder.id,
        folderName: sharedFolder.name,
        recipientName: recipient.name,
        clonedFlashcards: linkedCards.length,
        clonedMcqs: linkedMcqs.length
      },
      201
    );
  } catch (err) {
    console.error('POST /api/mind/share/note/:id error:', err);
    return jsonError(c, 'Failed to send note snapshot', 'SHARE_NOTE_ERROR', 500);
  }
});

// ── POST /api/mind/share/folder/:id ─────────────────────────────────────────
// Recursively clones an entire folder tree (subfolders, non-trashed notes,
// linked MCQs & flashcards) as independent snapshots in the recipient's account.
mindShareRoute.post('/folder/:id', async (c) => {
  try {
    const senderId = c.get('userId')!;
    const rootSourceFolderId = c.req.param('id');
    const body = await c.req.json().catch(() => null);
    const parsed = snapshotShareSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, 'Invalid recipientUserId', 'VALIDATION_ERROR', 400);
    }
    const { recipientUserId } = parsed.data;
    if (recipientUserId === senderId) {
      return jsonError(c, 'Cannot share a folder to your own account', 'SELF_SHARE', 400);
    }

    const db = getDb(c.env);

    const [sender, recipient, allSenderFolders] = await Promise.all([
      db
        .select({ id: usersTable.id, name: usersTable.name })
        .from(usersTable)
        .where(eq(usersTable.id, senderId))
        .get(),
      db
        .select({ id: usersTable.id, name: usersTable.name })
        .from(usersTable)
        .where(eq(usersTable.id, recipientUserId))
        .get(),
      db
        .select()
        .from(noteFoldersTable)
        .where(eq(noteFoldersTable.userId, senderId))
        .all()
    ]);

    if (!recipient) {
      return jsonError(c, 'Recipient LifeSolver account not found', 'RECIPIENT_NOT_FOUND', 404);
    }

    const folderMap = new Map(allSenderFolders.map((f) => [f.id, f]));
    const sourceRoot = folderMap.get(rootSourceFolderId);
    if (!sourceRoot) {
      return jsonError(c, 'Folder not found or not owned by you', 'FOLDER_NOT_FOUND', 404);
    }

    // BFS to collect sourceRoot and all descendant subfolders
    const childrenByParent = new Map<string, typeof allSenderFolders>();
    for (const f of allSenderFolders) {
      if (!f.parentFolderId) continue;
      const list = childrenByParent.get(f.parentFolderId) ?? [];
      list.push(f);
      childrenByParent.set(f.parentFolderId, list);
    }

    const orderedFolders: typeof allSenderFolders = [];
    const visited = new Set<string>();
    const queue = [sourceRoot];
    while (queue.length > 0) {
      const cur = queue.shift()!;
      if (visited.has(cur.id)) continue;
      visited.add(cur.id);
      orderedFolders.push(cur);
      for (const child of childrenByParent.get(cur.id) ?? []) {
        queue.push(child);
      }
    }

    const sourceFolderIds = orderedFolders.map((f) => f.id);
    const sharedRoot = await getOrCreateSharedRootFolder(
      db,
      recipientUserId,
      sender?.name ?? 'LifeSolver User'
    );

    const folderIdRemap = new Map<string, string>();
    const nowIso = new Date().toISOString();

    for (const f of orderedFolders) {
      const newFid = crypto.randomUUID();
      folderIdRemap.set(f.id, newFid);
      const newParentId =
        f.id === rootSourceFolderId
          ? sharedRoot.id
          : f.parentFolderId
            ? folderIdRemap.get(f.parentFolderId) ?? sharedRoot.id
            : sharedRoot.id;

      await db.insert(noteFoldersTable).values({
        id: newFid,
        userId: recipientUserId,
        name: f.name,
        parentFolderId: newParentId,
        color: f.color,
        icon: f.icon,
        orderIndex: f.orderIndex,
        isCollapsed: 0,
        createdAt: nowIso
      });
    }

    const sourceNotes = await db
      .select()
      .from(notesTable)
      .where(
        and(
          eq(notesTable.userId, senderId),
          eq(notesTable.isTrashed, 0),
          inArray(notesTable.folderId, sourceFolderIds)
        )
      )
      .all();

    const noteIdRemap = new Map<string, string>();
    for (const n of sourceNotes) {
      const newNid = crypto.randomUUID();
      noteIdRemap.set(n.id, newNid);
      const mappedFolderId = n.folderId
        ? folderIdRemap.get(n.folderId) ?? sharedRoot.id
        : sharedRoot.id;

      await db.insert(notesTable).values({
        id: newNid,
        userId: recipientUserId,
        folderId: mappedFolderId,
        title: n.title,
        content: n.content,
        noteType: n.noteType,
        checklistJson: n.checklistJson,
        canvasJson: n.canvasJson,
        paperPattern: n.paperPattern,
        paperColor: n.paperColor,
        studySubject: n.studySubject,
        aiSummary: n.aiSummary,
        markedSnippet: n.markedSnippet,
        tags: n.tags,
        isPinned: 0,
        isFavorite: 0,
        isImportant: n.isImportant,
        color: n.color,
        isArchived: 0,
        isTrashed: 0,
        openCount: 0,
        lastOpenedAt: null,
        updatedAt: nowIso,
        createdAt: nowIso
      });
    }

    // Clone MCQs residing in the shared folders
    const sourceMcqs = await db
      .select()
      .from(mcqsTable)
      .where(
        and(eq(mcqsTable.userId, senderId), inArray(mcqsTable.folderId, sourceFolderIds))
      )
      .all();

    for (const mcq of sourceMcqs) {
      await db.insert(mcqsTable).values({
        id: crypto.randomUUID(),
        userId: recipientUserId,
        partName: mcq.partName,
        subject: mcq.subject,
        question: mcq.question,
        optionsJson: mcq.optionsJson,
        correctIndex: mcq.correctIndex,
        explanation: mcq.explanation,
        isImportant: mcq.isImportant,
        attemptsCount: 0,
        correctCount: 0,
        lastResult: null,
        noteId: mcq.noteId ? noteIdRemap.get(mcq.noteId) ?? null : null,
        folderId: mcq.folderId ? folderIdRemap.get(mcq.folderId) ?? sharedRoot.id : sharedRoot.id,
        tags: mcq.tags,
        difficulty: mcq.difficulty,
        lastReviewedAt: null,
        createdAt: nowIso,
        updatedAt: nowIso
      });
    }

    // Clone flashcards linked to cloned notes
    let clonedFlashcards = 0;
    const sourceNoteIds = Array.from(noteIdRemap.keys());
    if (sourceNoteIds.length > 0) {
      const sourceCards = await db
        .select()
        .from(flashcardsTable)
        .where(
          and(
            eq(flashcardsTable.userId, senderId),
            inArray(flashcardsTable.noteId, sourceNoteIds)
          )
        )
        .all();

      for (const card of sourceCards) {
        clonedFlashcards++;
        await db.insert(flashcardsTable).values({
          id: crypto.randomUUID(),
          userId: recipientUserId,
          front: card.front,
          back: card.back,
          deckName: card.deckName,
          repetitions: 0,
          interval: 1,
          easeFactor: 2.5,
          nextReviewDate: nowIso,
          noteId: card.noteId ? noteIdRemap.get(card.noteId) ?? null : null,
          createdAt: nowIso
        });
      }
    }

    return jsonOk(
      c,
      {
        rootFolderId: folderIdRemap.get(rootSourceFolderId) ?? sharedRoot.id,
        sharedRootName: sharedRoot.name,
        folderName: sourceRoot.name,
        recipientName: recipient.name,
        clonedFolders: orderedFolders.length,
        clonedNotes: sourceNotes.length,
        clonedMcqs: sourceMcqs.length,
        clonedFlashcards
      },
      201
    );
  } catch (err) {
    console.error('POST /api/mind/share/folder/:id error:', err);
    return jsonError(c, 'Failed to send folder snapshot', 'SHARE_FOLDER_ERROR', 500);
  }
});
