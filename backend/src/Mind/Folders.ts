import { Hono } from 'hono';
import { z } from 'zod';
import { eq, and, asc, desc, sql } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { noteFoldersTable, notesTable, mindFilesTable, mcqsTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { assertOwnedNoteFolder, hasNoteFolderCycle } from '../_core/ownership';
import type { Env, AppVariables } from '../types';

export const mindFoldersRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

mindFoldersRoute.use('*', authMiddleware);

const createFolderSchema = z.object({
  name: z.string().trim().min(1, 'Folder name is required').max(120),
  parentFolderId: z.string().optional().nullable(),
  color: z.string().trim().optional().default('#8b5cf6'),
  icon: z.string().trim().optional().default('folder')
});

const updateFolderSchema = z.object({
  name: z.string().trim().min(1).max(120).optional(),
  parentFolderId: z.string().optional().nullable(),
  color: z.string().trim().optional(),
  icon: z.string().trim().optional(),
  isCollapsed: z.union([z.boolean(), z.number().int().min(0).max(1)]).optional()
});

// ── GET /api/mind/folders ───────────────────────────
mindFoldersRoute.get('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);

    const [folders, counts, mcqCounts] = await Promise.all([
      db
        .select()
        .from(noteFoldersTable)
        .where(eq(noteFoldersTable.userId, userId))
        .orderBy(asc(noteFoldersTable.orderIndex), asc(noteFoldersTable.createdAt))
        .all(),
      db
        .select({
          folderId: notesTable.folderId,
          count: sql<number>`COUNT(*)`
        })
        .from(notesTable)
        .where(and(eq(notesTable.userId, userId), eq(notesTable.isTrashed, 0)))
        .groupBy(notesTable.folderId)
        .all(),
      db
        .select({
          folderId: mcqsTable.folderId,
          count: sql<number>`COUNT(*)`
        })
        .from(mcqsTable)
        .where(eq(mcqsTable.userId, userId))
        .groupBy(mcqsTable.folderId)
        .all()
    ]);

    const countMap = new Map<string, number>();
    for (const row of counts) {
      if (row.folderId) countMap.set(row.folderId, Number(row.count));
    }

    const mcqCountMap = new Map<string, number>();
    for (const row of mcqCounts) {
      if (row.folderId) mcqCountMap.set(row.folderId, Number(row.count));
    }

    const childrenByParent = new Map<string, string[]>();
    for (const f of folders) {
      if (!f.parentFolderId) continue;
      const list = childrenByParent.get(f.parentFolderId) ?? [];
      list.push(f.id);
      childrenByParent.set(f.parentFolderId, list);
    }

    const recursiveCountMemo = new Map<string, number>();
    const computeRecursiveCount = (folderId: string, visited: Set<string>): number => {
      const cached = recursiveCountMemo.get(folderId);
      if (cached !== undefined) return cached;
      if (visited.has(folderId)) return 0;
      visited.add(folderId);

      let total = countMap.get(folderId) ?? 0;
      for (const childId of childrenByParent.get(folderId) ?? []) {
        total += computeRecursiveCount(childId, visited);
      }
      recursiveCountMemo.set(folderId, total);
      return total;
    };

    const recursiveMcqMemo = new Map<string, number>();
    const computeRecursiveMcqCount = (folderId: string, visited: Set<string>): number => {
      const cached = recursiveMcqMemo.get(folderId);
      if (cached !== undefined) return cached;
      if (visited.has(folderId)) return 0;
      visited.add(folderId);

      let total = mcqCountMap.get(folderId) ?? 0;
      for (const childId of childrenByParent.get(folderId) ?? []) {
        total += computeRecursiveMcqCount(childId, visited);
      }
      recursiveMcqMemo.set(folderId, total);
      return total;
    };

    return jsonOk(c, {
      folders: folders.map((f) => {
        const directNoteCount = countMap.get(f.id) ?? 0;
        const noteCount = computeRecursiveCount(f.id, new Set<string>());
        const directMcqCount = mcqCountMap.get(f.id) ?? 0;
        const mcqCount = computeRecursiveMcqCount(f.id, new Set<string>());
        return {
          id: f.id,
          name: f.name,
          parentFolderId: f.parentFolderId ?? null,
          color: f.color || '#8b5cf6',
          icon: f.icon || 'folder',
          orderIndex: f.orderIndex ?? 0,
          isCollapsed: Boolean(f.isCollapsed),
          noteCount,
          directNoteCount,
          mcqCount,
          directMcqCount,
          createdAt: f.createdAt ?? new Date().toISOString()
        };
      })
    });
  } catch (err) {
    console.error('GET /api/mind/folders error:', err);
    return jsonError(c, 'Failed to load folders', 'FOLDERS_LOAD_ERROR', 500);
  }
});

// ── POST /api/mind/folders ──────────────────────────
mindFoldersRoute.post('/', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json();
    const parsed = createFolderSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid folder payload', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const { name, parentFolderId, color, icon } = parsed.data;

    if (parentFolderId) {
      const parent = await assertOwnedNoteFolder(db, userId, parentFolderId);
      if (!parent) {
        return jsonError(c, 'Parent folder not found', 'PARENT_NOT_FOUND', 404);
      }
    }

    const id = crypto.randomUUID();
    const now = new Date().toISOString();

    await db.insert(noteFoldersTable).values({
      id,
      userId,
      name,
      parentFolderId: parentFolderId ?? null,
      color,
      icon,
      orderIndex: 0,
      isCollapsed: 0,
      createdAt: now
    });

    return jsonOk(
      c,
      {
        folder: {
          id,
          name,
          parentFolderId: parentFolderId ?? null,
          color,
          icon,
          orderIndex: 0,
          isCollapsed: false,
          noteCount: 0,
          createdAt: now
        }
      },
      201
    );
  } catch (err) {
    console.error('POST /api/mind/folders error:', err);
    return jsonError(c, 'Failed to create folder', 'FOLDER_CREATE_ERROR', 500);
  }
});

// ── PUT /api/mind/folders/:id ───────────────────────
mindFoldersRoute.put('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const body = await c.req.json();
    const parsed = updateFolderSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, 'Invalid folder update payload', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const data = parsed.data;
    if (data.parentFolderId === id) {
      return jsonError(c, 'Folder cannot be its own parent', 'VALIDATION_ERROR', 400);
    }
    if (data.parentFolderId) {
      const parent = await assertOwnedNoteFolder(db, userId, data.parentFolderId);
      if (!parent) {
        return jsonError(c, 'Parent folder not found', 'PARENT_NOT_FOUND', 404);
      }
      const wouldCycle = await hasNoteFolderCycle(db, userId, id, data.parentFolderId);
      if (wouldCycle) {
        return jsonError(c, 'Circular folder hierarchy is not allowed', 'VALIDATION_ERROR', 400);
      }
    }

    const updates: Partial<typeof noteFoldersTable.$inferInsert> = {};
    if (data.name !== undefined) updates.name = data.name;
    if (data.parentFolderId !== undefined) updates.parentFolderId = data.parentFolderId;
    if (data.color !== undefined) updates.color = data.color;
    if (data.icon !== undefined) updates.icon = data.icon;
    if (data.isCollapsed !== undefined) {
      updates.isCollapsed = data.isCollapsed === true || data.isCollapsed === 1 ? 1 : 0;
    }

    const updated =
      Object.keys(updates).length > 0
        ? await db
            .update(noteFoldersTable)
            .set(updates)
            .where(and(eq(noteFoldersTable.id, id), eq(noteFoldersTable.userId, userId)))
            .returning()
            .get()
        : await db
            .select()
            .from(noteFoldersTable)
            .where(and(eq(noteFoldersTable.id, id), eq(noteFoldersTable.userId, userId)))
            .get();

    if (!updated) {
      return jsonError(c, 'Folder not found', 'NOT_FOUND', 404);
    }

    return jsonOk(c, {
      folder: {
        id: updated.id,
        name: updated.name,
        parentFolderId: updated.parentFolderId ?? null,
        color: updated.color || '#8b5cf6',
        icon: updated.icon || 'folder',
        orderIndex: updated.orderIndex ?? 0,
        isCollapsed: Boolean(updated.isCollapsed),
        createdAt: updated.createdAt
      }
    });
  } catch (err) {
    console.error('PUT /api/mind/folders/:id error:', err);
    return jsonError(c, 'Failed to update folder', 'FOLDER_UPDATE_ERROR', 500);
  }
});

// ── DELETE /api/mind/folders/:id ────────────────────
mindFoldersRoute.delete('/:id', async (c) => {
  try {
    const userId = c.get('userId')!;
    const id = c.req.param('id');
    const db = getDb(c.env);

    const existing = await db
      .select()
      .from(noteFoldersTable)
      .where(and(eq(noteFoldersTable.id, id), eq(noteFoldersTable.userId, userId)))
      .get();

    if (!existing) {
      return jsonError(c, 'Folder not found', 'NOT_FOUND', 404);
    }

    // Re-parent nested child folders, notes, files, and MCQs up one level
    const fallbackParent = existing.parentFolderId ?? null;
    await Promise.all([
      db
        .update(noteFoldersTable)
        .set({ parentFolderId: fallbackParent })
        .where(and(eq(noteFoldersTable.userId, userId), eq(noteFoldersTable.parentFolderId, id))),
      db
        .update(notesTable)
        .set({ folderId: fallbackParent })
        .where(and(eq(notesTable.userId, userId), eq(notesTable.folderId, id))),
      db
        .update(mindFilesTable)
        .set({ folderId: fallbackParent })
        .where(and(eq(mindFilesTable.userId, userId), eq(mindFilesTable.folderId, id))),
      db
        .update(mcqsTable)
        .set({ folderId: fallbackParent })
        .where(and(eq(mcqsTable.userId, userId), eq(mcqsTable.folderId, id)))
    ]);

    await db
      .delete(noteFoldersTable)
      .where(and(eq(noteFoldersTable.id, id), eq(noteFoldersTable.userId, userId)));

    return jsonOk(c, { deleted: true, id });
  } catch (err) {
    console.error('DELETE /api/mind/folders/:id error:', err);
    return jsonError(c, 'Failed to delete folder', 'FOLDER_DELETE_ERROR', 500);
  }
});
