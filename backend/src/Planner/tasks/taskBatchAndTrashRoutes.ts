import type { Hono } from 'hono';
import { eq, and, inArray } from 'drizzle-orm';
import { getDb } from '../../_core/db';
import {
  tasksTable,
  taskListsTable,
  taskColumnsTable,
  taskSubtasksTable
} from '@lifesolver/database';
import { jsonOk, jsonError } from '../../_core/response';
import type { Env, AppVariables } from '../../types';
import { batchTasksSchema } from './taskSchemas';

export function registerTaskBatchAndTrashRoutes(
  tasksRoute: Hono<{ Bindings: Env; Variables: AppVariables }>
) {
  // ── POST /batch (Bulk Operations) ───────────────────
  tasksRoute.post('/batch', async (c) => {
    try {
      const userId = c.get('userId')!;
      const body = await c.req.json();
      const parsed = batchTasksSchema.safeParse(body);
      if (!parsed.success) {
        return jsonError(
          c,
          parsed.error.issues[0]?.message || 'Invalid batch operation payload',
          'VALIDATION_ERROR',
          400
        );
      }

      const { taskIds, action, data } = parsed.data;
      const db = getDb(c.env);
      const nowIso = new Date().toISOString();

      if (action === 'permanent_delete') {
        const ownedRows = await db
          .select({ id: tasksTable.id })
          .from(tasksTable)
          .where(and(eq(tasksTable.userId, userId), inArray(tasksTable.id, taskIds)));
        const ownedIds = ownedRows.map((r) => r.id);
        if (ownedIds.length > 0) {
          await db.batch([
            db.delete(taskSubtasksTable).where(inArray(taskSubtasksTable.taskId, ownedIds)),
            db.delete(tasksTable).where(and(eq(tasksTable.userId, userId), inArray(tasksTable.id, ownedIds)))
          ]);
        }
        return jsonOk(c, { success: true, count: ownedIds.length, action });
      }

      if (action === 'delete' || action === 'trash') {
        await db
          .update(tasksTable)
          .set({ status: 'trashed' })
          .where(and(eq(tasksTable.userId, userId), inArray(tasksTable.id, taskIds)));
        return jsonOk(c, { success: true, count: taskIds.length, action });
      }

      if (action === 'restore') {
        await db
          .update(tasksTable)
          .set({ status: 'todo', completedAt: null })
          .where(and(eq(tasksTable.userId, userId), inArray(tasksTable.id, taskIds)));
        return jsonOk(c, { success: true, count: taskIds.length, action });
      }

      const updates: Partial<typeof tasksTable.$inferInsert> = {};
      if (action === 'complete') {
        updates.status = 'done';
        updates.completedAt = nowIso;
        updates.progress = 100;
      } else if (action === 'uncomplete') {
        updates.status = 'todo';
        updates.completedAt = null;
        updates.progress = 0;
      } else if (action === 'reschedule' && data?.dueDate !== undefined) {
        updates.dueDate = data.dueDate || null;
      } else if (action === 'set_priority' && data?.priority) {
        updates.priority = data.priority;
      } else if (action === 'move_list' && data?.listId !== undefined) {
        if (data.listId) {
          const ownedList = await db
            .select({ id: taskListsTable.id })
            .from(taskListsTable)
            .where(and(eq(taskListsTable.id, data.listId), eq(taskListsTable.userId, userId)))
            .get();
          if (!ownedList) {
            return jsonError(c, 'Target list not found', 'NOT_FOUND', 404);
          }
        }
        updates.listId = data.listId || null;
        updates.columnId = null;
      } else if (action === 'move_column' && data?.columnId !== undefined) {
        if (data.columnId) {
          const ownedColumn = await db
            .select({ id: taskColumnsTable.id })
            .from(taskColumnsTable)
            .innerJoin(taskListsTable, eq(taskColumnsTable.listId, taskListsTable.id))
            .where(and(eq(taskColumnsTable.id, data.columnId), eq(taskListsTable.userId, userId)))
            .get();
          if (!ownedColumn) {
            return jsonError(c, 'Target column not found', 'NOT_FOUND', 404);
          }
        }
        updates.columnId = data.columnId || null;
      }

      if (Object.keys(updates).length > 0) {
        await db
          .update(tasksTable)
          .set(updates)
          .where(and(eq(tasksTable.userId, userId), inArray(tasksTable.id, taskIds)));
      }

      return jsonOk(c, { success: true, count: taskIds.length, action });
    } catch (error: any) {
      console.error('Batch task error:', error);
      return jsonError(c, 'Failed to execute batch operation', 'BATCH_ERROR', 500);
    }
  });

  // ── POST /trash/empty (Empty Trash Permanently) ─────
  tasksRoute.post('/trash/empty', async (c) => {
    try {
      const userId = c.get('userId')!;
      const db = getDb(c.env);

      const trashedRows = await db
        .select({ id: tasksTable.id })
        .from(tasksTable)
        .where(and(eq(tasksTable.userId, userId), eq(tasksTable.status, 'trashed')));

      const trashedIds = trashedRows.map((r) => r.id);
      if (trashedIds.length === 0) {
        return jsonOk(c, { emptied: true, count: 0 });
      }

      await db.batch([
        db.delete(taskSubtasksTable).where(inArray(taskSubtasksTable.taskId, trashedIds)),
        db.delete(tasksTable).where(and(eq(tasksTable.userId, userId), eq(tasksTable.status, 'trashed')))
      ]);

      return jsonOk(c, { emptied: true, count: trashedIds.length });
    } catch (error: any) {
      console.error('Empty trash error:', error);
      return jsonError(c, 'Failed to empty trash', 'EMPTY_TRASH_ERROR', 500);
    }
  });
}
