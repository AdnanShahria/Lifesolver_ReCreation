import { Hono } from 'hono';
import { z } from 'zod';
import { and, desc, eq, gte, lte } from 'drizzle-orm';
import {
  focusSessionsTable,
  focusTimersTable,
  notesTable,
  tasksTable,
} from '@lifesolver/database';
import { getDb } from '../_core/db';
import { authMiddleware } from '../_core/auth.middleware';
import { bumpDomainVersion } from '../_core/cache';
import { jsonError, jsonOk } from '../_core/response';
import type { AppVariables, Env } from '../types';

export const sessionsRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();
sessionsRoute.use('*', authMiddleware);

const SESSION_TYPES = ['pomodoro', 'stopwatch', 'flowtime', 'deep_work'] as const;
const SESSION_STATUSES = ['completed', 'abandoned', 'manual'] as const;

const createSessionSchema = z.object({
  type: z.enum(SESSION_TYPES).default('pomodoro'),
  timerId: z.string().nullable().optional(),
  taskId: z.string().nullable().optional(),
  mindNoteId: z.string().nullable().optional(),
  label: z.string().trim().max(120).nullable().optional(),
  durationMinutes: z.number().int().min(0).max(1440).optional(),
  durationSeconds: z.number().int().min(0).max(86400).optional(),
  plannedSeconds: z.number().int().min(0).max(86400).default(1500),
  startedAt: z.string().optional(),
  endedAt: z.string().optional(),
  status: z.enum(SESSION_STATUSES).default('completed'),
  note: z.string().max(4000).nullable().optional(),
  flowRating: z.number().int().min(1).max(3).nullable().optional(),
  interruptions: z.number().int().min(0).max(500).default(0),
  ambientSound: z.string().max(120).nullable().optional(),
  strictMode: z.boolean().default(false),
  deviceType: z.string().max(30).default('web'),
  markTaskDone: z.boolean().optional().default(false),
});

const updateSessionSchema = z.object({
  label: z.string().trim().max(120).nullable().optional(),
  note: z.string().max(4000).nullable().optional(),
  flowRating: z.number().int().min(1).max(3).nullable().optional(),
  durationSeconds: z.number().int().min(0).max(86400).optional(),
  durationMinutes: z.number().int().min(0).max(1440).optional(),
  status: z.enum(SESSION_STATUSES).optional(),
});

const parkToTaskSchema = z.object({
  title: z.string().trim().min(1).max(200),
  dueDate: z.string().optional(),
  priority: z.enum(['urgent', 'high', 'medium', 'low', 'none']).default('medium'),
});

// GET /api/focus/sessions
sessionsRoute.get('/', async (c) => {
  const userId = c.get('userId')!;
  const db = getDb(c.env);

  const from = c.req.query('from');
  const to = c.req.query('to');
  const timerId = c.req.query('timerId');
  const taskId = c.req.query('taskId');
  const limitRaw = Number(c.req.query('limit') || '50');
  const limit = Number.isFinite(limitRaw) ? Math.min(Math.max(limitRaw, 1), 200) : 50;

  const conditions = [eq(focusSessionsTable.userId, userId)];
  if (timerId) conditions.push(eq(focusSessionsTable.timerId, timerId));
  if (taskId) conditions.push(eq(focusSessionsTable.taskId, taskId));
  if (from) conditions.push(gte(focusSessionsTable.startedAt, `${from.slice(0, 10)}T00:00:00`));
  if (to) conditions.push(lte(focusSessionsTable.startedAt, `${to.slice(0, 10)}T23:59:59.999Z`));

  const rows = await db
    .select()
    .from(focusSessionsTable)
    .where(and(...conditions))
    .orderBy(desc(focusSessionsTable.startedAt), desc(focusSessionsTable.createdAt))
    .limit(limit)
    .all();

  const timers = await db
    .select()
    .from(focusTimersTable)
    .where(eq(focusTimersTable.userId, userId))
    .all();
  const timerMap = new Map(timers.map((t) => [t.id, t]));

  const sessions = rows.map((row) => {
    const timer = row.timerId ? timerMap.get(row.timerId) : undefined;
    return {
      ...row,
      completed: Boolean(row.completed),
      strictMode: Boolean(row.strictMode),
      timerName: timer?.name ?? null,
      timerColor: timer?.color ?? '#8b5cf6',
      timerIcon: timer?.icon ?? 'target',
      effectiveMinutes:
        row.durationSeconds > 0 ? Math.round(row.durationSeconds / 60) : row.durationMinutes,
    };
  });

  return jsonOk(c, { sessions });
});

// POST /api/focus/sessions
sessionsRoute.post('/', async (c) => {
  const userId = c.get('userId')!;
  const body = await c.req.json().catch(() => null);
  const parsed = createSessionSchema.safeParse(body);
  if (!parsed.success) {
    return jsonError(c, parsed.error.issues[0]?.message || 'Invalid session payload', 'VALIDATION_ERROR', 400);
  }

  const db = getDb(c.env);
  const d = parsed.data;
  const nowIso = new Date().toISOString();

  const durationSeconds =
    d.durationSeconds !== undefined
      ? d.durationSeconds
      : (d.durationMinutes ?? 25) * 60;
  const durationMinutes =
    d.durationMinutes !== undefined
      ? d.durationMinutes
      : Math.max(1, Math.round(durationSeconds / 60));

  const endedAt = d.endedAt || nowIso;
  const startedAt =
    d.startedAt ||
    new Date(new Date(endedAt).getTime() - durationSeconds * 1000).toISOString();

  let resolvedLabel = d.label ?? null;
  if (d.timerId) {
    const timer = await db
      .select({ id: focusTimersTable.id, name: focusTimersTable.name })
      .from(focusTimersTable)
      .where(and(eq(focusTimersTable.id, d.timerId), eq(focusTimersTable.userId, userId)))
      .get();
    if (!timer) {
      return jsonError(c, 'Timer not found', 'NOT_FOUND', 404);
    }
    if (!resolvedLabel) resolvedLabel = timer.name;
  }
  if (d.taskId) {
    const task = await db
      .select({ id: tasksTable.id, title: tasksTable.title })
      .from(tasksTable)
      .where(and(eq(tasksTable.id, d.taskId), eq(tasksTable.userId, userId)))
      .get();
    if (!task) {
      return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
    }
    if (!resolvedLabel) resolvedLabel = task.title;
  }
  if (d.mindNoteId) {
    const note = await db
      .select({ id: notesTable.id })
      .from(notesTable)
      .where(and(eq(notesTable.id, d.mindNoteId), eq(notesTable.userId, userId)))
      .get();
    if (!note) {
      return jsonError(c, 'Note not found', 'NOT_FOUND', 404);
    }
  }

  const id = `fs_${crypto.randomUUID().slice(0, 12)}`;
  const record = {
    id,
    userId,
    type: d.type,
    durationMinutes,
    taskId: d.taskId ?? null,
    completed: d.status === 'abandoned' ? 0 : 1,
    createdAt: nowIso,
    timerId: d.timerId ?? null,
    mindNoteId: d.mindNoteId ?? null,
    label: resolvedLabel || 'Focus',
    durationSeconds,
    plannedSeconds: d.plannedSeconds,
    startedAt,
    endedAt,
    status: d.status,
    note: d.note ?? null,
    flowRating: d.flowRating ?? null,
    interruptions: d.interruptions,
    ambientSound: d.ambientSound ?? null,
    strictMode: d.strictMode ? 1 : 0,
    deviceType: d.deviceType,
  };

  await db.insert(focusSessionsTable).values(record).run();

  if (d.markTaskDone && d.taskId && d.status !== 'abandoned') {
    await db
      .update(tasksTable)
      .set({ status: 'done', completedAt: nowIso })
      .where(and(eq(tasksTable.id, d.taskId), eq(tasksTable.userId, userId)))
      .run();
    await bumpDomainVersion(c.env, userId, 'planner');
  }

  return jsonOk(
    c,
    {
      session: {
        ...record,
        completed: Boolean(record.completed),
        strictMode: Boolean(record.strictMode),
      },
    },
    201
  );
});

// PATCH /api/focus/sessions/:id
sessionsRoute.patch('/:id', async (c) => {
  const userId = c.get('userId')!;
  const sessionId = c.req.param('id');
  const body = await c.req.json().catch(() => null);
  const parsed = updateSessionSchema.safeParse(body);
  if (!parsed.success) {
    return jsonError(c, parsed.error.issues[0]?.message || 'Invalid session update', 'VALIDATION_ERROR', 400);
  }

  const db = getDb(c.env);
  const existing = await db
    .select()
    .from(focusSessionsTable)
    .where(and(eq(focusSessionsTable.id, sessionId), eq(focusSessionsTable.userId, userId)))
    .get();

  if (!existing) {
    return jsonError(c, 'Focus session not found', 'NOT_FOUND', 404);
  }

  const d = parsed.data;
  const nextSeconds =
    d.durationSeconds !== undefined
      ? d.durationSeconds
      : d.durationMinutes !== undefined
        ? d.durationMinutes * 60
        : undefined;
  const nextMinutes =
    d.durationMinutes !== undefined
      ? d.durationMinutes
      : nextSeconds !== undefined
        ? Math.max(1, Math.round(nextSeconds / 60))
        : undefined;

  await db
    .update(focusSessionsTable)
    .set({
      ...(d.label !== undefined ? { label: d.label } : {}),
      ...(d.note !== undefined ? { note: d.note } : {}),
      ...(d.flowRating !== undefined ? { flowRating: d.flowRating } : {}),
      ...(nextSeconds !== undefined ? { durationSeconds: nextSeconds } : {}),
      ...(nextMinutes !== undefined ? { durationMinutes: nextMinutes } : {}),
      ...(d.status !== undefined
        ? { status: d.status, completed: d.status === 'abandoned' ? 0 : 1 }
        : {}),
    })
    .where(and(eq(focusSessionsTable.id, sessionId), eq(focusSessionsTable.userId, userId)))
    .run();

  const updated = await db
    .select()
    .from(focusSessionsTable)
    .where(and(eq(focusSessionsTable.id, sessionId), eq(focusSessionsTable.userId, userId)))
    .get();

  return jsonOk(c, { session: updated });
});

// DELETE /api/focus/sessions/:id
sessionsRoute.delete('/:id', async (c) => {
  const userId = c.get('userId')!;
  const sessionId = c.req.param('id');
  const db = getDb(c.env);

  const existing = await db
    .select({ id: focusSessionsTable.id })
    .from(focusSessionsTable)
    .where(and(eq(focusSessionsTable.id, sessionId), eq(focusSessionsTable.userId, userId)))
    .get();

  if (!existing) {
    return jsonError(c, 'Focus session not found', 'NOT_FOUND', 404);
  }

  await db
    .delete(focusSessionsTable)
    .where(and(eq(focusSessionsTable.id, sessionId), eq(focusSessionsTable.userId, userId)))
    .run();

  return jsonOk(c, { deleted: true, id: sessionId });
});

// POST /api/focus/sessions/:id/park-to-task (Convert Focus Parking Lot Note into Planner Task)
sessionsRoute.post('/:id/park-to-task', async (c) => {
  const userId = c.get('userId')!;
  const sessionId = c.req.param('id');
  const body = await c.req.json().catch(() => null);
  const parsed = parkToTaskSchema.safeParse(body);
  if (!parsed.success) {
    return jsonError(c, parsed.error.issues[0]?.message || 'Task title is required', 'VALIDATION_ERROR', 400);
  }

  const db = getDb(c.env);
  if (sessionId !== 'quick') {
    const existing = await db
      .select({ id: focusSessionsTable.id })
      .from(focusSessionsTable)
      .where(and(eq(focusSessionsTable.id, sessionId), eq(focusSessionsTable.userId, userId)))
      .get();
    if (!existing) {
      return jsonError(c, 'Session not found', 'NOT_FOUND', 404);
    }
  }

  const taskId = `tsk_${crypto.randomUUID().slice(0, 12)}`;
  const nowIso = new Date().toISOString();
  const dueDate = parsed.data.dueDate || nowIso.slice(0, 10);

  await db
    .insert(tasksTable)
    .values({
      id: taskId,
      userId,
      title: parsed.data.title,
      description: 'Captured from Focus Parking Lot',
      priority: parsed.data.priority,
      status: 'todo',
      dueDate,
      createdAt: nowIso,
    })
    .run();

  await bumpDomainVersion(c.env, userId, 'planner');

  return jsonOk(c, { task: { id: taskId, title: parsed.data.title, dueDate } }, 201);
});
