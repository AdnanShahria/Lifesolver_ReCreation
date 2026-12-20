import { Hono } from 'hono';
import { z } from 'zod';
import { and, asc, desc, eq } from 'drizzle-orm';
import {
  focusSessionsTable,
  focusTimersTable,
  type FocusTimer,
} from '@lifesolver/database';
import { getDb } from '../_core/db';
import { authMiddleware } from '../_core/auth.middleware';
import { jsonError, jsonOk } from '../_core/response';
import type { AppVariables, Env } from '../types';

export const timersRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();
timersRoute.use('*', authMiddleware);

const TIMER_MODES = ['pomodoro', 'stopwatch', 'flowtime'] as const;

const createTimerSchema = z.object({
  name: z.string().trim().min(1).max(60),
  icon: z.string().trim().min(1).max(40).default('target'),
  monogram: z.string().trim().max(3).nullable().optional(),
  color: z.string().trim().regex(/^#[0-9a-fA-F]{6}$/).default('#8b5cf6'),
  mode: z.enum(TIMER_MODES).default('pomodoro'),
  defaultMinutes: z.number().int().min(1).max(360).default(25),
  shortBreakMinutes: z.number().int().min(1).max(60).default(5),
  longBreakMinutes: z.number().int().min(1).max(120).default(15),
  isPinned: z.boolean().optional().default(false),
});

const updateTimerSchema = createTimerSchema.partial().extend({
  archived: z.boolean().optional(),
  sortOrder: z.number().int().min(0).optional(),
});

const reorderSchema = z.object({
  orderedIds: z.array(z.string().min(1)).min(1).max(100),
});

function buildStarterTimers(userId: string) {
  const now = new Date().toISOString();
  return [
    {
      id: `ft_${crypto.randomUUID().slice(0, 12)}`,
      userId,
      name: 'Deep Work',
      icon: 'flame',
      monogram: null,
      color: '#8b5cf6',
      mode: 'pomodoro',
      defaultMinutes: 40,
      shortBreakMinutes: 8,
      longBreakMinutes: 20,
      isPinned: 1,
      sortOrder: 0,
      archived: 0,
      createdAt: now,
      updatedAt: now,
    },
    {
      id: `ft_${crypto.randomUUID().slice(0, 12)}`,
      userId,
      name: 'Study',
      icon: 'book-open',
      monogram: null,
      color: '#10b981',
      mode: 'pomodoro',
      defaultMinutes: 25,
      shortBreakMinutes: 5,
      longBreakMinutes: 15,
      isPinned: 1,
      sortOrder: 1,
      archived: 0,
      createdAt: now,
      updatedAt: now,
    },
    {
      id: `ft_${crypto.randomUUID().slice(0, 12)}`,
      userId,
      name: 'Exam Prep',
      icon: 'graduation-cap',
      monogram: null,
      color: '#6366f1',
      mode: 'stopwatch',
      defaultMinutes: 60,
      shortBreakMinutes: 10,
      longBreakMinutes: 20,
      isPinned: 0,
      sortOrder: 2,
      archived: 0,
      createdAt: now,
      updatedAt: now,
    },
  ];
}

function getSessionDurationMinutes(s: {
  durationSeconds: number;
  durationMinutes: number;
}): number {
  if (s.durationSeconds && s.durationSeconds > 0) {
    return Math.round(s.durationSeconds / 60);
  }
  return s.durationMinutes || 0;
}

function getSessionDateIso(s: { startedAt: string | null; createdAt: string | null }): string {
  const raw = s.startedAt || s.createdAt || new Date().toISOString();
  return raw.slice(0, 10);
}

// GET /api/focus/timers
timersRoute.get('/', async (c) => {
  const userId = c.get('userId')!;
  const db = getDb(c.env);
  const includeArchived = c.req.query('archived') === '1';

  let timers = await db
    .select()
    .from(focusTimersTable)
    .where(eq(focusTimersTable.userId, userId))
    .orderBy(asc(focusTimersTable.sortOrder), asc(focusTimersTable.createdAt))
    .all();

  if (timers.length === 0) {
    const starterRows = buildStarterTimers(userId);
    for (const row of starterRows) {
      await db.insert(focusTimersTable).values({ ...row, userId }).run();
    }
    timers = await db
      .select()
      .from(focusTimersTable)
      .where(eq(focusTimersTable.userId, userId))
      .orderBy(asc(focusTimersTable.sortOrder), asc(focusTimersTable.createdAt))
      .all();
  }

  const sessions = await db
    .select()
    .from(focusSessionsTable)
    .where(eq(focusSessionsTable.userId, userId))
    .all();

  const todayIso = new Date().toISOString().slice(0, 10);
  const statsByTimer = new Map<
    string,
    { todayMinutes: number; totalMinutes: number; days: Set<string>; sessionCount: number }
  >();

  for (const s of sessions) {
    if (!s.timerId || s.status === 'abandoned') continue;
    const entry = statsByTimer.get(s.timerId) || {
      todayMinutes: 0,
      totalMinutes: 0,
      days: new Set<string>(),
      sessionCount: 0,
    };
    const mins = getSessionDurationMinutes(s);
    const day = getSessionDateIso(s);
    entry.totalMinutes += mins;
    entry.sessionCount += 1;
    entry.days.add(day);
    if (day === todayIso) {
      entry.todayMinutes += mins;
    }
    statsByTimer.set(s.timerId, entry);
  }

  const enriched = timers
    .filter((t) => includeArchived || !t.archived)
    .map((t: FocusTimer) => {
      const st = statsByTimer.get(t.id);
      return {
        ...t,
        isPinned: Boolean(t.isPinned),
        archived: Boolean(t.archived),
        todayMinutes: st?.todayMinutes ?? 0,
        totalMinutes: st?.totalMinutes ?? 0,
        focusedDays: st?.days.size ?? 0,
        sessionCount: st?.sessionCount ?? 0,
      };
    });

  return jsonOk(c, { timers: enriched });
});

// POST /api/focus/timers
timersRoute.post('/', async (c) => {
  const userId = c.get('userId')!;
  const body = await c.req.json().catch(() => null);
  const parsed = createTimerSchema.safeParse(body);
  if (!parsed.success) {
    return jsonError(c, parsed.error.issues[0]?.message || 'Invalid timer payload', 'VALIDATION_ERROR', 400);
  }

  const db = getDb(c.env);
  const existing = await db
    .select({ id: focusTimersTable.id })
    .from(focusTimersTable)
    .where(eq(focusTimersTable.userId, userId))
    .all();

  const now = new Date().toISOString();
  const id = `ft_${crypto.randomUUID().slice(0, 12)}`;
  const d = parsed.data;

  const newRow = {
    id,
    userId,
    name: d.name,
    icon: d.icon,
    monogram: d.monogram ? d.monogram.toUpperCase() : null,
    color: d.color,
    mode: d.mode,
    defaultMinutes: d.defaultMinutes,
    shortBreakMinutes: d.shortBreakMinutes,
    longBreakMinutes: d.longBreakMinutes,
    isPinned: d.isPinned ? 1 : 0,
    sortOrder: existing.length,
    archived: 0,
    createdAt: now,
    updatedAt: now,
  };

  await db.insert(focusTimersTable).values(newRow).run();

  return jsonOk(
    c,
    {
      timer: {
        ...newRow,
        isPinned: Boolean(newRow.isPinned),
        archived: false,
        todayMinutes: 0,
        totalMinutes: 0,
        focusedDays: 0,
        sessionCount: 0,
      },
    },
    201
  );
});

// PATCH /api/focus/timers/reorder
timersRoute.patch('/reorder', async (c) => {
  const userId = c.get('userId')!;
  const body = await c.req.json().catch(() => null);
  const parsed = reorderSchema.safeParse(body);
  if (!parsed.success) {
    return jsonError(c, 'Invalid reorder payload', 'VALIDATION_ERROR', 400);
  }

  const db = getDb(c.env);
  const now = new Date().toISOString();
  for (let i = 0; i < parsed.data.orderedIds.length; i++) {
    const id = parsed.data.orderedIds[i];
    await db
      .update(focusTimersTable)
      .set({ sortOrder: i, updatedAt: now })
      .where(and(eq(focusTimersTable.id, id), eq(focusTimersTable.userId, userId)))
      .run();
  }

  return jsonOk(c, { reordered: true });
});

// PUT /api/focus/timers/:id
timersRoute.put('/:id', async (c) => {
  const userId = c.get('userId')!;
  const timerId = c.req.param('id');
  const body = await c.req.json().catch(() => null);
  const parsed = updateTimerSchema.safeParse(body);
  if (!parsed.success) {
    return jsonError(c, parsed.error.issues[0]?.message || 'Invalid timer update', 'VALIDATION_ERROR', 400);
  }

  const db = getDb(c.env);
  const existing = await db
    .select()
    .from(focusTimersTable)
    .where(and(eq(focusTimersTable.id, timerId), eq(focusTimersTable.userId, userId)))
    .get();

  if (!existing) {
    return jsonError(c, 'Timer not found', 'NOT_FOUND', 404);
  }

  const d = parsed.data;
  const now = new Date().toISOString();
  await db
    .update(focusTimersTable)
    .set({
      ...(d.name !== undefined ? { name: d.name } : {}),
      ...(d.icon !== undefined ? { icon: d.icon } : {}),
      ...(d.monogram !== undefined ? { monogram: d.monogram ? d.monogram.toUpperCase() : null } : {}),
      ...(d.color !== undefined ? { color: d.color } : {}),
      ...(d.mode !== undefined ? { mode: d.mode } : {}),
      ...(d.defaultMinutes !== undefined ? { defaultMinutes: d.defaultMinutes } : {}),
      ...(d.shortBreakMinutes !== undefined ? { shortBreakMinutes: d.shortBreakMinutes } : {}),
      ...(d.longBreakMinutes !== undefined ? { longBreakMinutes: d.longBreakMinutes } : {}),
      ...(d.isPinned !== undefined ? { isPinned: d.isPinned ? 1 : 0 } : {}),
      ...(d.archived !== undefined ? { archived: d.archived ? 1 : 0 } : {}),
      ...(d.sortOrder !== undefined ? { sortOrder: d.sortOrder } : {}),
      updatedAt: now,
    })
    .where(and(eq(focusTimersTable.id, timerId), eq(focusTimersTable.userId, userId)))
    .run();

  const updated = await db
    .select()
    .from(focusTimersTable)
    .where(and(eq(focusTimersTable.id, timerId), eq(focusTimersTable.userId, userId)))
    .get();

  return jsonOk(c, {
    timer: updated
      ? {
          ...updated,
          isPinned: Boolean(updated.isPinned),
          archived: Boolean(updated.archived),
        }
      : null,
  });
});

// DELETE /api/focus/timers/:id
timersRoute.delete('/:id', async (c) => {
  const userId = c.get('userId')!;
  const timerId = c.req.param('id');
  const db = getDb(c.env);

  const existing = await db
    .select({ id: focusTimersTable.id })
    .from(focusTimersTable)
    .where(and(eq(focusTimersTable.id, timerId), eq(focusTimersTable.userId, userId)))
    .get();

  if (!existing) {
    return jsonError(c, 'Timer not found', 'NOT_FOUND', 404);
  }

  await db
    .delete(focusTimersTable)
    .where(and(eq(focusTimersTable.id, timerId), eq(focusTimersTable.userId, userId)))
    .run();

  return jsonOk(c, { deleted: true, id: timerId });
});

// GET /api/focus/timers/:id/stats?period=week|month|year&anchor=YYYY-MM-DD
timersRoute.get('/:id/stats', async (c) => {
  const userId = c.get('userId')!;
  const timerId = c.req.param('id');
  const periodParam = c.req.query('period');
  const period = periodParam === 'month' || periodParam === 'year' ? periodParam : 'week';
  const anchorParam = c.req.query('anchor');
  const anchorDate =
    anchorParam && /^\d{4}-\d{2}-\d{2}$/.test(anchorParam)
      ? new Date(`${anchorParam}T00:00:00Z`)
      : new Date();

  const db = getDb(c.env);
  const timer = await db
    .select()
    .from(focusTimersTable)
    .where(and(eq(focusTimersTable.id, timerId), eq(focusTimersTable.userId, userId)))
    .get();

  if (!timer) {
    return jsonError(c, 'Timer not found', 'NOT_FOUND', 404);
  }

  const sessions = await db
    .select()
    .from(focusSessionsTable)
    .where(and(eq(focusSessionsTable.userId, userId), eq(focusSessionsTable.timerId, timerId)))
    .orderBy(desc(focusSessionsTable.createdAt))
    .all();

  const validSessions = sessions.filter((s) => s.status !== 'abandoned');
  const todayIso = new Date().toISOString().slice(0, 10);
  const daySet = new Set<string>();
  let todayMinutes = 0;
  let totalMinutes = 0;

  const byDay = new Map<string, number>();
  for (const s of validSessions) {
    const mins = getSessionDurationMinutes(s);
    const day = getSessionDateIso(s);
    daySet.add(day);
    totalMinutes += mins;
    if (day === todayIso) todayMinutes += mins;
    byDay.set(day, (byDay.get(day) || 0) + mins);
  }

  const bars: Array<{ key: string; label: string; minutes: number }> = [];
  let rangeLabel: string;

  if (period === 'week') {
    const utcDay = anchorDate.getUTCDay(); // 0=Sun
    const start = new Date(Date.UTC(anchorDate.getUTCFullYear(), anchorDate.getUTCMonth(), anchorDate.getUTCDate() - utcDay));
    const end = new Date(start);
    end.setUTCDate(start.getUTCDate() + 6);
    const shortLabels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    for (let i = 0; i < 7; i++) {
      const d = new Date(start);
      d.setUTCDate(start.getUTCDate() + i);
      const iso = d.toISOString().slice(0, 10);
      bars.push({ key: iso, label: shortLabels[i], minutes: byDay.get(iso) || 0 });
    }
    rangeLabel = `${start.toISOString().slice(5, 10)} - ${end.toISOString().slice(5, 10)}`;
  } else if (period === 'month') {
    const y = anchorDate.getUTCFullYear();
    const m = anchorDate.getUTCMonth();
    const daysInMonth = new Date(Date.UTC(y, m + 1, 0)).getUTCDate();
    for (let dayNum = 1; dayNum <= daysInMonth; dayNum++) {
      const iso = new Date(Date.UTC(y, m, dayNum)).toISOString().slice(0, 10);
      bars.push({ key: iso, label: String(dayNum), minutes: byDay.get(iso) || 0 });
    }
    rangeLabel = anchorDate.toLocaleString('en-US', { month: 'long', year: 'numeric', timeZone: 'UTC' });
  } else {
    const y = anchorDate.getUTCFullYear();
    const monthTotals = new Array<number>(12).fill(0);
    for (const [dayIso, mins] of byDay.entries()) {
      if (dayIso.startsWith(`${y}-`)) {
        const monthIdx = Number(dayIso.slice(5, 7)) - 1;
        if (monthIdx >= 0 && monthIdx < 12) {
          monthTotals[monthIdx] += mins;
        }
      }
    }
    for (let m = 0; m < 12; m++) {
      bars.push({ key: `${y}-${String(m + 1).padStart(2, '0')}`, label: String(m + 1), minutes: monthTotals[m] });
    }
    rangeLabel = String(y);
  }

  const periodTotalMinutes = bars.reduce((acc, b) => acc + b.minutes, 0);
  const activeBuckets = bars.filter((b) => b.minutes > 0).length;
  const averageMinutes = activeBuckets > 0 ? Math.round(periodTotalMinutes / activeBuckets) : 0;

  return jsonOk(c, {
    timer: {
      ...timer,
      isPinned: Boolean(timer.isPinned),
      archived: Boolean(timer.archived),
    },
    summary: {
      focusedDays: daySet.size,
      todayMinutes,
      totalMinutes,
      sessionCount: validSessions.length,
    },
    chart: {
      period,
      rangeLabel,
      periodTotalMinutes,
      averageMinutes,
      bars,
    },
  });
});
