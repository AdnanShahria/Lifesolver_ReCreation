import type { Hono } from 'hono';
import { eq, and, asc } from 'drizzle-orm';
import { getDb } from '../../_core/db';
import {
  tasksTable,
  taskListsTable,
  taskSubtasksTable
} from '@lifesolver/database';
import { jsonOk, jsonError } from '../../_core/response';
import type { Env, AppVariables } from '../../types';
import { resolveTodayIso } from './taskDateHelpers';
import {
  TASK_STATUS_VALUES,
  updateTaskSchema,
  reorderTaskSchema,
  statusUpdateSchema
} from './taskSchemas';
import {
  formatTaskResponse,
  spawnNextRecurrence,
  verifyTaskReferencesOwnership
} from './taskFormatters';

export function registerTaskItemRoutes(
  tasksRoute: Hono<{ Bindings: Env; Variables: AppVariables }>
) {
  // ── GET /:id (Get Single Task by ID) ────────────────
  tasksRoute.get('/:id', async (c) => {
    try {
      const userId = c.get('userId')!;
      const id = c.req.param('id');
      const db = getDb(c.env);

      const [task, subtasks] = await Promise.all([
        db
          .select()
          .from(tasksTable)
          .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
          .get(),
        db
          .select()
          .from(taskSubtasksTable)
          .where(eq(taskSubtasksTable.taskId, id))
          .orderBy(asc(taskSubtasksTable.orderIndex), asc(taskSubtasksTable.createdAt))
      ]);

      if (!task) {
        return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
      }

      return jsonOk(c, {
        task: formatTaskResponse(task, subtasks)
      });
    } catch (error: any) {
      console.error('Get task error:', error);
      return jsonError(c, 'Failed to retrieve task', 'TASK_ERROR', 500);
    }
  });

  // ── PUT /:id (Update Task) ──────────────────────────
  tasksRoute.put('/:id', async (c) => {
    try {
      const userId = c.get('userId')!;
      const id = c.req.param('id');
      const body = await c.req.json();
      const parsed = updateTaskSchema.safeParse(body);
      if (!parsed.success) {
        return jsonError(
          c,
          parsed.error.issues[0]?.message || 'Invalid update payload',
          'VALIDATION_ERROR',
          400
        );
      }

      const db = getDb(c.env);

      const existing = await db
        .select()
        .from(tasksTable)
        .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
        .get();

      if (!existing) {
        return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
      }

      const updates: Partial<typeof tasksTable.$inferInsert> = {};

      let targetListId: string | null | undefined = parsed.data.listId;
      if (targetListId === 'inbox') {
        const inbox = await db
          .select({ id: taskListsTable.id })
          .from(taskListsTable)
          .where(and(eq(taskListsTable.userId, userId), eq(taskListsTable.isInbox, 1)))
          .get();
        targetListId = inbox ? inbox.id : null;
      }

      const refError = await verifyTaskReferencesOwnership(db, userId, {
        listId: targetListId,
        columnId: parsed.data.columnId,
        parentTaskId: parsed.data.parentTaskId === id ? undefined : parsed.data.parentTaskId,
        budgetId: parsed.data.budgetId
      });
      if (refError) {
        return jsonError(c, refError, 'NOT_FOUND', 404);
      }
      if (parsed.data.parentTaskId === id) {
        return jsonError(c, 'A task cannot be its own parent', 'VALIDATION_ERROR', 400);
      }

      if (parsed.data.title !== undefined) updates.title = parsed.data.title;
      if (parsed.data.description !== undefined || parsed.data.notes !== undefined) {
        updates.description = parsed.data.description ?? parsed.data.notes;
      }
      if (parsed.data.listId !== undefined) updates.listId = targetListId ?? null;
      if (parsed.data.columnId !== undefined) updates.columnId = parsed.data.columnId;
      if (parsed.data.parentTaskId !== undefined) updates.parentTaskId = parsed.data.parentTaskId;
      if (parsed.data.priority !== undefined) updates.priority = parsed.data.priority;
      if (parsed.data.dueDate !== undefined) updates.dueDate = parsed.data.dueDate;
      if (parsed.data.startTime !== undefined || parsed.data.dueTime !== undefined) {
        updates.startTime = parsed.data.startTime ?? parsed.data.dueTime;
      }
      if (parsed.data.endTime !== undefined) updates.endTime = parsed.data.endTime;
      if (parsed.data.estimatedDuration !== undefined) updates.estimatedDuration = parsed.data.estimatedDuration;
      if (parsed.data.actualDuration !== undefined) updates.actualDuration = parsed.data.actualDuration;
      if (parsed.data.recurrenceRule !== undefined || parsed.data.recurrence !== undefined) {
        updates.recurrenceRule = parsed.data.recurrenceRule ?? parsed.data.recurrence;
      }
      if (parsed.data.repeatFrom !== undefined) updates.repeatFrom = parsed.data.repeatFrom;
      if (parsed.data.reminderTime !== undefined) updates.reminderTime = parsed.data.reminderTime;
      if (parsed.data.kind !== undefined) updates.kind = parsed.data.kind;
      if (parsed.data.timeZone !== undefined) updates.timeZone = parsed.data.timeZone;
      if (parsed.data.isAllDay !== undefined) {
        updates.isAllDay =
          typeof parsed.data.isAllDay === 'boolean'
            ? parsed.data.isAllDay
              ? 1
              : 0
            : parsed.data.isAllDay;
      }
      if (parsed.data.annoyingAlert !== undefined) {
        updates.annoyingAlert =
          typeof parsed.data.annoyingAlert === 'boolean'
            ? parsed.data.annoyingAlert
              ? 1
              : 0
            : parsed.data.annoyingAlert;
      }
      if (parsed.data.orbitmailNotify !== undefined) {
        updates.contextType = parsed.data.orbitmailNotify ? 'orbitmail' : 'general';
      }
      if (parsed.data.isPinned !== undefined) {
        updates.isPinned =
          typeof parsed.data.isPinned === 'boolean'
            ? parsed.data.isPinned
              ? 1
              : 0
            : parsed.data.isPinned;
      }
      if (parsed.data.isFloating !== undefined) {
        updates.isFloating =
          typeof parsed.data.isFloating === 'boolean'
            ? parsed.data.isFloating
              ? 1
              : 0
            : parsed.data.isFloating;
      }
      if (parsed.data.progress !== undefined) updates.progress = parsed.data.progress;
      if (parsed.data.budgetId !== undefined) updates.budgetId = parsed.data.budgetId;
      if (parsed.data.expectedCost !== undefined) updates.expectedCost = parsed.data.expectedCost;
      if (parsed.data.financeType !== undefined || parsed.data.budgetCategory !== undefined) {
        updates.financeType = parsed.data.financeType ?? parsed.data.budgetCategory;
      }
      if (parsed.data.orderIndex !== undefined) updates.orderIndex = parsed.data.orderIndex;

      const rawLabels = parsed.data.labels ?? parsed.data.tags;
      if (rawLabels !== undefined) {
        updates.labels = Array.isArray(rawLabels) ? JSON.stringify(rawLabels) : rawLabels;
      }

      // Status & completedAt handling
      let targetStatus = parsed.data.status;
      if (parsed.data.completed !== undefined) {
        targetStatus = parsed.data.completed ? 'done' : 'todo';
      }

      if (targetStatus !== undefined) {
        updates.status = targetStatus;
        if (targetStatus === 'done' && existing.status !== 'done') {
          updates.completedAt = new Date().toISOString();
          if (parsed.data.progress === undefined) {
            updates.progress = 100;
          }
        } else if (targetStatus !== 'done' && existing.status === 'done') {
          updates.completedAt = null;
          if (parsed.data.progress === undefined) {
            updates.progress = 0;
          }
        }
      }

      const [updatedTask, subtasks] = await Promise.all([
        db
          .update(tasksTable)
          .set(updates)
          .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
          .returning()
          .get(),
        db
          .select()
          .from(taskSubtasksTable)
          .where(eq(taskSubtasksTable.taskId, id))
          .orderBy(asc(taskSubtasksTable.orderIndex), asc(taskSubtasksTable.createdAt))
      ]);

      let spawnedTask: ReturnType<typeof formatTaskResponse> | null = null;
      if (existing.status !== 'done' && updatedTask?.status === 'done') {
        const todayIso = resolveTodayIso(c.req.query('today'));
        spawnedTask = await spawnNextRecurrence(db, updatedTask, todayIso);
      }

      return jsonOk(c, {
        task: formatTaskResponse(updatedTask!, subtasks),
        ...(spawnedTask ? { spawnedTask } : {})
      });
    } catch (error: any) {
      console.error('Update task error:', error);
      return jsonError(c, 'Failed to update task', 'UPDATE_TASK_ERROR', 500);
    }
  });

  // ── DELETE /:id (Soft Delete to Trash or Permanent) ───
  tasksRoute.delete('/:id', async (c) => {
    try {
      const userId = c.get('userId')!;
      const id = c.req.param('id');
      const permanent = c.req.query('permanent') === 'true';
      const db = getDb(c.env);

      const existing = await db
        .select({ id: tasksTable.id })
        .from(tasksTable)
        .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
        .get();

      if (!existing) {
        return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
      }

      if (permanent) {
        await db.batch([
          db.delete(taskSubtasksTable).where(eq(taskSubtasksTable.taskId, id)),
          db.delete(tasksTable).where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
        ]);
        return jsonOk(c, { deleted: true, permanent: true, id });
      }

      await db
        .update(tasksTable)
        .set({ status: 'trashed' })
        .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)));

      return jsonOk(c, { deleted: true, trashed: true, id });
    } catch (error: any) {
      console.error('Delete task error:', error);
      return jsonError(c, 'Failed to delete task', 'DELETE_TASK_ERROR', 500);
    }
  });

  // ── POST /:id/restore (Restore Task from Trash) ─────
  tasksRoute.post('/:id/restore', async (c) => {
    try {
      const userId = c.get('userId')!;
      const id = c.req.param('id');
      const db = getDb(c.env);

      const existing = await db
        .select()
        .from(tasksTable)
        .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
        .get();

      if (!existing) {
        return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
      }

      const [updated, subtasks] = await Promise.all([
        db
          .update(tasksTable)
          .set({
            status: 'todo',
            completedAt: null,
            progress: existing.progress === 100 ? 0 : existing.progress
          })
          .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
          .returning()
          .get(),
        db
          .select()
          .from(taskSubtasksTable)
          .where(eq(taskSubtasksTable.taskId, id))
          .orderBy(asc(taskSubtasksTable.orderIndex), asc(taskSubtasksTable.createdAt))
      ]);

      return jsonOk(c, {
        task: formatTaskResponse(updated!, subtasks)
      });
    } catch (error: any) {
      console.error('Restore task error:', error);
      return jsonError(c, 'Failed to restore task', 'RESTORE_TASK_ERROR', 500);
    }
  });

  // ── PATCH /:id/status (Toggle / Update Status) ───────
  tasksRoute.patch('/:id/status', async (c) => {
    try {
      const userId = c.get('userId')!;
      const id = c.req.param('id');
      const db = getDb(c.env);

      const existing = await db
        .select()
        .from(tasksTable)
        .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
        .get();

      if (!existing) {
        return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
      }

      let nextStatus: (typeof TASK_STATUS_VALUES)[number];

      // Check if body provides status or completed
      let body: any = null;
      try {
        body = await c.req.json();
      } catch {
        // Empty or non-JSON body: toggle status
      }

      if (body && (body.status || body.completed !== undefined)) {
        const parsed = statusUpdateSchema.safeParse(body);
        if (!parsed.success) {
          return jsonError(c, 'Invalid status update', 'VALIDATION_ERROR', 400);
        }
        if (parsed.data.status) {
          nextStatus = parsed.data.status;
        } else if (parsed.data.completed !== undefined) {
          nextStatus = parsed.data.completed ? 'done' : 'todo';
        } else {
          nextStatus = existing.status === 'done' || existing.status === 'wont_do' ? 'todo' : 'done';
        }
      } else {
        // Toggle logic: done or wont_do -> todo, otherwise -> done
        nextStatus = existing.status === 'done' || existing.status === 'wont_do' ? 'todo' : 'done';
      }

      const isDone = nextStatus === 'done';
      const isWontDo = nextStatus === 'wont_do';
      const nowIso = new Date().toISOString();

      const updates: Partial<typeof tasksTable.$inferInsert> = {
        status: nextStatus,
        completedAt: isDone ? nowIso : null,
        progress: isDone ? 100 : isWontDo ? existing.progress : existing.progress === 100 ? 0 : existing.progress
      };

      const [updated, subtasks] = await Promise.all([
        db
          .update(tasksTable)
          .set(updates)
          .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
          .returning()
          .get(),
        db
          .select()
          .from(taskSubtasksTable)
          .where(eq(taskSubtasksTable.taskId, id))
          .orderBy(asc(taskSubtasksTable.orderIndex), asc(taskSubtasksTable.createdAt))
      ]);

      let spawnedTask: ReturnType<typeof formatTaskResponse> | null = null;
      if (existing.status !== 'done' && nextStatus === 'done' && updated) {
        const todayIso = resolveTodayIso(c.req.query('today'));
        spawnedTask = await spawnNextRecurrence(db, updated, todayIso);
      }

      return jsonOk(c, {
        task: formatTaskResponse(updated!, subtasks),
        ...(spawnedTask ? { spawnedTask } : {})
      });
    } catch (error: any) {
      console.error('Patch task status error:', error);
      return jsonError(c, 'Failed to update task status', 'STATUS_UPDATE_ERROR', 500);
    }
  });

  // ── POST /:id/reorder (Update Order Index / Column) ──
  tasksRoute.post('/:id/reorder', async (c) => {
    try {
      const userId = c.get('userId')!;
      const id = c.req.param('id');
      const body = await c.req.json();
      const parsed = reorderTaskSchema.safeParse(body);
      if (!parsed.success) {
        return jsonError(
          c,
          parsed.error.issues[0]?.message || 'Invalid reorder parameters',
          'VALIDATION_ERROR',
          400
        );
      }

      const db = getDb(c.env);

      const existing = await db
        .select()
        .from(tasksTable)
        .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
        .get();

      if (!existing) {
        return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
      }

      const refError = await verifyTaskReferencesOwnership(db, userId, {
        listId: parsed.data.listId,
        columnId: parsed.data.columnId
      });
      if (refError) {
        return jsonError(c, refError, 'NOT_FOUND', 404);
      }

      const updates: Partial<typeof tasksTable.$inferInsert> = {
        orderIndex: parsed.data.orderIndex
      };

      if (parsed.data.columnId !== undefined) {
        updates.columnId = parsed.data.columnId;
      }
      if (parsed.data.listId !== undefined) {
        updates.listId = parsed.data.listId;
      }

      const updated = await db
        .update(tasksTable)
        .set(updates)
        .where(and(eq(tasksTable.id, id), eq(tasksTable.userId, userId)))
        .returning()
        .get();

      return jsonOk(c, { task: formatTaskResponse(updated!, []) });
    } catch (error: any) {
      console.error('Reorder task error:', error);
      return jsonError(c, 'Failed to reorder task', 'REORDER_ERROR', 500);
    }
  });
}
