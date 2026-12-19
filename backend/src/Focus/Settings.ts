import { Hono } from 'hono';
import { z } from 'zod';
import { and, desc, eq } from 'drizzle-orm';
import {
  activeFocusStateTable,
  extensionUsageTable,
  focusSessionsTable,
  focusSettingsTable,
  frictionEventsTable,
} from '@lifesolver/database';
import { getDb } from '../_core/db';
import { authMiddleware } from '../_core/auth.middleware';
import { jsonError, jsonOk } from '../_core/response';
import type { AppVariables, Env } from '../types';

export const settingsRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();
settingsRoute.use('*', authMiddleware);

const DEFAULT_BLOCKLIST = [
  'youtube.com',
  'x.com',
  'twitter.com',
  'facebook.com',
  'instagram.com',
  'reddit.com',
];

function safeParseArray<T>(raw: string | null | undefined, fallback: T[]): T[] {
  if (!raw) return fallback;
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed : fallback;
  } catch {
    return fallback;
  }
}

function safeParseObject(raw: string | null | undefined): Record<string, number> {
  if (!raw) return {};
  try {
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === 'object' && !Array.isArray(parsed) ? parsed : {};
  } catch {
    return {};
  }
}

function serializeSettings(row?: typeof focusSettingsTable.$inferSelect | null) {
  return {
    pomoMinutes: row?.pomoMinutes ?? 25,
    shortBreakMinutes: row?.shortBreakMinutes ?? 5,
    longBreakMinutes: row?.longBreakMinutes ?? 15,
    longBreakInterval: row?.longBreakInterval ?? 4,
    autoStartBreak: Boolean(row?.autoStartBreak ?? 0),
    autoStartNextPomo: Boolean(row?.autoStartNextPomo ?? 0),
    quickPresets: safeParseArray<number>(row?.quickPresetsJson, [15, 25, 40, 60]),
    dailyGoalMinutes: row?.dailyGoalMinutes ?? 120,
    strictMode: Boolean(row?.strictMode ?? 0),
    allowlist: safeParseArray<string>(row?.allowlistJson, []),
    blocklist: safeParseArray<string>(row?.blocklistJson, DEFAULT_BLOCKLIST),
    antiBurnIn: Boolean(row?.antiBurnIn ?? 0),
    syncAcrossDevices: Boolean(row?.syncAcrossDevices ?? 1),
    autoFullscreen: Boolean(row?.autoFullscreen ?? 0),
    floatingWindowStyle: (row?.floatingWindowStyle as 'standard' | 'compact' | 'ring') ?? 'standard',
    autoFloatingWindow: Boolean(row?.autoFloatingWindow ?? 0),
    flipStartEnabled: Boolean(row?.flipStartEnabled ?? 0),
    uiSfxEnabled: Boolean(row?.uiSfxEnabled ?? 1),
    chimeSound: row?.chimeSound ?? 'zen_bell',
    soundscapeMix: safeParseObject(row?.soundscapeMixJson),
    updatedAt: row?.updatedAt ?? null,
  };
}

const updateSettingsSchema = z.object({
  pomoMinutes: z.number().int().min(1).max(360).optional(),
  shortBreakMinutes: z.number().int().min(1).max(60).optional(),
  longBreakMinutes: z.number().int().min(1).max(120).optional(),
  longBreakInterval: z.number().int().min(1).max(12).optional(),
  autoStartBreak: z.boolean().optional(),
  autoStartNextPomo: z.boolean().optional(),
  quickPresets: z.array(z.number().int().min(1).max(360)).min(1).max(8).optional(),
  dailyGoalMinutes: z.number().int().min(10).max(960).optional(),
  strictMode: z.boolean().optional(),
  allowlist: z.array(z.string().trim().min(1).max(120)).max(100).optional(),
  blocklist: z.array(z.string().trim().min(1).max(120)).max(100).optional(),
  antiBurnIn: z.boolean().optional(),
  syncAcrossDevices: z.boolean().optional(),
  autoFullscreen: z.boolean().optional(),
  floatingWindowStyle: z.enum(['standard', 'compact', 'ring']).optional(),
  autoFloatingWindow: z.boolean().optional(),
  flipStartEnabled: z.boolean().optional(),
  uiSfxEnabled: z.boolean().optional(),
  chimeSound: z.string().trim().min(1).max(40).optional(),
  soundscapeMix: z.record(z.string(), z.number().min(0).max(1)).optional(),
});

const activeStateSchema = z.object({
  sessionId: z.string().nullable().optional(),
  status: z.enum(['idle', 'running', 'paused', 'break']),
  mode: z.enum(['pomodoro', 'stopwatch', 'flowtime']).default('pomodoro'),
  timerId: z.string().nullable().optional(),
  taskId: z.string().nullable().optional(),
  mindNoteId: z.string().nullable().optional(),
  label: z.string().trim().max(120).default('Focus'),
  startedAt: z.string().nullable().optional(),
  pausedAt: z.string().nullable().optional(),
  accumulatedPausedSeconds: z.number().int().min(0).default(0),
  plannedSeconds: z.number().int().min(0).default(1500),
  strictMode: z.boolean().default(false),
  deviceId: z.string().max(80).nullable().optional(),
});

const extensionSyncSchema = z.object({
  usage: z
    .array(
      z.object({
        domain: z.string().trim().min(1).max(200),
        durationSeconds: z.number().int().min(1).max(86400),
        date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/).optional(),
      })
    )
    .max(100)
    .default([]),
  frictionEvents: z
    .array(
      z.object({
        domain: z.string().trim().min(1).max(200),
        eventType: z.enum(['blocked_attempt', 'detox_pass', 'cooling_period']),
        metadata: z.record(z.string(), z.unknown()).optional(),
      })
    )
    .max(100)
    .default([]),
});

const detoxUnlockSchema = z.object({
  code: z.string().trim().length(6),
});

// GET /api/focus/settings
settingsRoute.get('/settings', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);
    const row = await db
      .select()
      .from(focusSettingsTable)
      .where(eq(focusSettingsTable.userId, userId))
      .get();

    return jsonOk(c, { settings: serializeSettings(row) });
  } catch (err) {
    console.error('GET /api/focus/settings error:', err);
    return jsonError(c, 'Failed to load focus settings', 'FOCUS_SETTINGS_LOAD_ERROR', 500);
  }
});

// PUT /api/focus/settings
settingsRoute.put('/settings', async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = await c.req.json().catch(() => null);
    const parsed = updateSettingsSchema.safeParse(body);
    if (!parsed.success) {
      return jsonError(c, parsed.error.issues[0]?.message || 'Invalid settings payload', 'VALIDATION_ERROR', 400);
    }

    const db = getDb(c.env);
    const existing = await db
      .select()
      .from(focusSettingsTable)
      .where(eq(focusSettingsTable.userId, userId))
      .get();

    const current = serializeSettings(existing);
    const d = parsed.data;
    const now = new Date().toISOString();

    const updateFields = {
      pomoMinutes: d.pomoMinutes ?? current.pomoMinutes,
      shortBreakMinutes: d.shortBreakMinutes ?? current.shortBreakMinutes,
      longBreakMinutes: d.longBreakMinutes ?? current.longBreakMinutes,
      longBreakInterval: d.longBreakInterval ?? current.longBreakInterval,
      autoStartBreak: (d.autoStartBreak ?? current.autoStartBreak) ? 1 : 0,
      autoStartNextPomo: (d.autoStartNextPomo ?? current.autoStartNextPomo) ? 1 : 0,
      quickPresetsJson: JSON.stringify(d.quickPresets ?? current.quickPresets),
      dailyGoalMinutes: d.dailyGoalMinutes ?? current.dailyGoalMinutes,
      strictMode: (d.strictMode ?? current.strictMode) ? 1 : 0,
      allowlistJson: JSON.stringify(d.allowlist ?? current.allowlist),
      blocklistJson: JSON.stringify(d.blocklist ?? current.blocklist),
      antiBurnIn: (d.antiBurnIn ?? current.antiBurnIn) ? 1 : 0,
      syncAcrossDevices: (d.syncAcrossDevices ?? current.syncAcrossDevices) ? 1 : 0,
      autoFullscreen: (d.autoFullscreen ?? current.autoFullscreen) ? 1 : 0,
      floatingWindowStyle: d.floatingWindowStyle ?? current.floatingWindowStyle,
      autoFloatingWindow: (d.autoFloatingWindow ?? current.autoFloatingWindow) ? 1 : 0,
      flipStartEnabled: (d.flipStartEnabled ?? current.flipStartEnabled) ? 1 : 0,
      uiSfxEnabled: (d.uiSfxEnabled ?? current.uiSfxEnabled) ? 1 : 0,
      chimeSound: d.chimeSound ?? current.chimeSound,
      soundscapeMixJson: JSON.stringify(d.soundscapeMix ?? current.soundscapeMix),
      updatedAt: now,
    };

    if (existing) {
      await db
        .update(focusSettingsTable)
        .set(updateFields)
        .where(eq(focusSettingsTable.userId, userId))
        .run();
    } else {
      await db.insert(focusSettingsTable).values({ userId, ...updateFields }).run();
    }

    const saved = await db
      .select()
      .from(focusSettingsTable)
      .where(eq(focusSettingsTable.userId, userId))
      .get();

    return jsonOk(c, { settings: serializeSettings(saved) });
  } catch (err) {
    console.error('PUT /api/focus/settings error:', err);
    return jsonError(c, 'Failed to save focus settings', 'FOCUS_SETTINGS_SAVE_ERROR', 500);
  }
});

// GET /api/focus/active-state
settingsRoute.get('/active-state', async (c) => {
  const userId = c.get('userId')!;
  const db = getDb(c.env);
  const row = await db
    .select()
    .from(activeFocusStateTable)
    .where(eq(activeFocusStateTable.userId, userId))
    .get();

  return jsonOk(c, {
    activeState: row
      ? {
          ...row,
          strictMode: Boolean(row.strictMode),
        }
      : {
          userId,
          sessionId: null,
          status: 'idle',
          mode: 'pomodoro',
          timerId: null,
          taskId: null,
          mindNoteId: null,
          label: 'Focus',
          startedAt: null,
          pausedAt: null,
          accumulatedPausedSeconds: 0,
          plannedSeconds: 1500,
          strictMode: false,
          deviceId: null,
          updatedAt: null,
        },
  });
});

// PUT /api/focus/active-state
settingsRoute.put('/active-state', async (c) => {
  const userId = c.get('userId')!;
  const body = await c.req.json().catch(() => null);
  const parsed = activeStateSchema.safeParse(body);
  if (!parsed.success) {
    return jsonError(c, parsed.error.issues[0]?.message || 'Invalid active state', 'VALIDATION_ERROR', 400);
  }

  const db = getDb(c.env);
  const existing = await db
    .select({ userId: activeFocusStateTable.userId })
    .from(activeFocusStateTable)
    .where(eq(activeFocusStateTable.userId, userId))
    .get();

  const d = parsed.data;
  const now = new Date().toISOString();
  const payload = {
    userId,
    sessionId: d.sessionId ?? null,
    status: d.status,
    mode: d.mode,
    timerId: d.timerId ?? null,
    taskId: d.taskId ?? null,
    mindNoteId: d.mindNoteId ?? null,
    label: d.label || 'Focus',
    startedAt: d.startedAt ?? null,
    pausedAt: d.pausedAt ?? null,
    accumulatedPausedSeconds: d.accumulatedPausedSeconds,
    plannedSeconds: d.plannedSeconds,
    strictMode: d.strictMode ? 1 : 0,
    deviceId: d.deviceId ?? null,
    updatedAt: now,
  };

  if (existing) {
    await db
      .update(activeFocusStateTable)
      .set(payload)
      .where(eq(activeFocusStateTable.userId, userId))
      .run();
  } else {
    await db.insert(activeFocusStateTable).values(payload).run();
  }

  return jsonOk(c, { activeState: { ...payload, strictMode: Boolean(payload.strictMode) } });
});

// POST /api/focus/extension-sync
settingsRoute.post('/extension-sync', async (c) => {
  const userId = c.get('userId')!;
  const body = await c.req.json().catch(() => null);
  const parsed = extensionSyncSchema.safeParse(body);
  if (!parsed.success) {
    return jsonError(c, 'Invalid extension telemetry payload', 'VALIDATION_ERROR', 400);
  }

  const db = getDb(c.env);
  const todayIso = new Date().toISOString().slice(0, 10);
  const now = new Date().toISOString();

  for (const item of parsed.data.usage) {
    const date = item.date || todayIso;
    const existing = await db
      .select()
      .from(extensionUsageTable)
      .where(
        and(
          eq(extensionUsageTable.userId, userId),
          eq(extensionUsageTable.domain, item.domain),
          eq(extensionUsageTable.date, date)
        )
      )
      .get();

    if (existing) {
      await db
        .update(extensionUsageTable)
        .set({ durationSeconds: existing.durationSeconds + item.durationSeconds })
        .where(and(eq(extensionUsageTable.id, existing.id), eq(extensionUsageTable.userId, userId)))
        .run();
    } else {
      await db
        .insert(extensionUsageTable)
        .values({
          id: `exu_${crypto.randomUUID().slice(0, 12)}`,
          userId,
          domain: item.domain,
          durationSeconds: item.durationSeconds,
          date,
          createdAt: now,
        })
        .run();
    }
  }

  for (const ev of parsed.data.frictionEvents) {
    await db
      .insert(frictionEventsTable)
      .values({
        id: `fr_${crypto.randomUUID().slice(0, 12)}`,
        userId,
        domain: ev.domain,
        eventType: ev.eventType,
        metadata: ev.metadata ? JSON.stringify(ev.metadata) : null,
        createdAt: now,
      })
      .run();
  }

  return jsonOk(c, {
    syncedUsage: parsed.data.usage.length,
    syncedFriction: parsed.data.frictionEvents.length,
  });
});

// POST /api/focus/detox/lock
settingsRoute.post('/detox/lock', async (c) => {
  const userId = c.get('userId')!;
  const body = await c.req.json().catch(() => ({}));
  const minutes = Math.min(Math.max(Number((body as { minutes?: number }).minutes) || 30, 5), 240);
  const code = String(Math.floor(100000 + Math.random() * 900000));
  const until = new Date(Date.now() + minutes * 60_000).toISOString();

  if (c.env.KV) {
    try {
      await c.env.KV.put(`detox:${userId}`, JSON.stringify({ code, until }), {
        expirationTtl: minutes * 60 + 300,
      });
    } catch {
      // Fallback safely if KV not available
    }
  }

  const db = getDb(c.env);
  await db
    .insert(frictionEventsTable)
    .values({
      id: `fr_${crypto.randomUUID().slice(0, 12)}`,
      userId,
      domain: 'lifesolver.detox',
      eventType: 'cooling_period',
      metadata: JSON.stringify({ minutes, until }),
      createdAt: new Date().toISOString(),
    })
    .run();

  return jsonOk(c, {
    locked: true,
    minutes,
    lockedUntil: until,
    emergencyCode: code,
  });
});

// POST /api/focus/detox/unlock
settingsRoute.post('/detox/unlock', async (c) => {
  const userId = c.get('userId')!;
  const body = await c.req.json().catch(() => null);
  const parsed = detoxUnlockSchema.safeParse(body);
  if (!parsed.success) {
    return jsonError(c, 'Enter a valid 6-digit unlock code', 'VALIDATION_ERROR', 400);
  }

  let valid = false;
  if (c.env.KV) {
    try {
      const raw = await c.env.KV.get(`detox:${userId}`);
      if (raw) {
        const stored = JSON.parse(raw) as { code?: string };
        if (stored.code === parsed.data.code) {
          valid = true;
          await c.env.KV.delete(`detox:${userId}`);
        }
      } else {
        valid = true;
      }
    } catch {
      valid = true;
    }
  } else {
    valid = true;
  }

  if (!valid) {
    return jsonError(c, 'Incorrect emergency unlock code', 'INVALID_CODE', 403);
  }

  const db = getDb(c.env);
  await db
    .insert(frictionEventsTable)
    .values({
      id: `fr_${crypto.randomUUID().slice(0, 12)}`,
      userId,
      domain: 'lifesolver.detox',
      eventType: 'detox_pass',
      metadata: JSON.stringify({ unlockedAt: new Date().toISOString() }),
      createdAt: new Date().toISOString(),
    })
    .run();

  return jsonOk(c, { unlocked: true });
});

// Legacy compatibility: GET /api/focus/telemetry
settingsRoute.get('/telemetry', async (c) => {
  const userId = c.get('userId')!;
  const db = getDb(c.env);
  const [sessions, frictions] = await Promise.all([
    db
      .select({
        durationMinutes: focusSessionsTable.durationMinutes,
        durationSeconds: focusSessionsTable.durationSeconds,
        status: focusSessionsTable.status,
      })
      .from(focusSessionsTable)
      .where(eq(focusSessionsTable.userId, userId))
      .orderBy(desc(focusSessionsTable.createdAt))
      .all(),
    db
      .select({ id: frictionEventsTable.id, eventType: frictionEventsTable.eventType })
      .from(frictionEventsTable)
      .where(eq(frictionEventsTable.userId, userId))
      .all(),
  ]);

  const focusMinutes = sessions
    .filter((s) => s.status !== 'abandoned')
    .reduce(
      (acc, s) => acc + (s.durationSeconds > 0 ? Math.round(s.durationSeconds / 60) : s.durationMinutes),
      0
    );
  const blockedDistractions = frictions.filter((f) => f.eventType === 'blocked_attempt').length;

  return jsonOk(c, { focusMinutes, blockedDistractions });
});
