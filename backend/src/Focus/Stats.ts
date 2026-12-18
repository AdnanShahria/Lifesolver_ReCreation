import { Hono } from 'hono';
import { eq, desc } from 'drizzle-orm';
import {
  extensionUsageTable,
  focusSessionsTable,
  focusSettingsTable,
  focusTimersTable,
  frictionEventsTable,
  tasksTable,
} from '@lifesolver/database';
import { getDb } from '../_core/db';
import { authMiddleware } from '../_core/auth.middleware';
import { jsonOk } from '../_core/response';
import type { AppVariables, Env } from '../types';

export const statsRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();
statsRoute.use('*', authMiddleware);

function toIsoDate(d: Date): string {
  return d.toISOString().slice(0, 10);
}

function addDays(iso: string, delta: number): string {
  const [y, m, d] = iso.split('-').map(Number);
  const utc = new Date(Date.UTC(y, m - 1, d + delta));
  return toIsoDate(utc);
}

function getEffectiveMinutes(s: { durationSeconds: number; durationMinutes: number }): number {
  if (s.durationSeconds && s.durationSeconds > 0) {
    return Math.max(1, Math.round(s.durationSeconds / 60));
  }
  return s.durationMinutes || 0;
}

function getRangeBounds(
  range: string,
  anchorIso: string,
  customFrom?: string,
  customTo?: string
): { fromIso: string; toIso: string } {
  if (range === 'custom' && customFrom && customTo) {
    return { fromIso: customFrom.slice(0, 10), toIso: customTo.slice(0, 10) };
  }
  if (range === 'day') {
    return { fromIso: anchorIso, toIso: anchorIso };
  }
  if (range === 'week') {
    const [y, m, d] = anchorIso.split('-').map(Number);
    const dt = new Date(Date.UTC(y, m - 1, d));
    const dow = dt.getUTCDay();
    const start = addDays(anchorIso, -dow);
    return { fromIso: start, toIso: addDays(start, 6) };
  }
  if (range === 'month') {
    const [y, m] = anchorIso.split('-').map(Number);
    const start = `${y}-${String(m).padStart(2, '0')}-01`;
    const lastDay = new Date(Date.UTC(y, m, 0)).getUTCDate();
    const end = `${y}-${String(m).padStart(2, '0')}-${String(lastDay).padStart(2, '0')}`;
    return { fromIso: start, toIso: end };
  }
  if (range === 'year') {
    const y = anchorIso.slice(0, 4);
    return { fromIso: `${y}-01-01`, toIso: `${y}-12-31` };
  }
  return { fromIso: anchorIso, toIso: anchorIso };
}

// GET /api/focus/stats
statsRoute.get('/', async (c) => {
  const userId = c.get('userId')!;
  const db = getDb(c.env);

  const range = c.req.query('range') || 'week';
  const trendsRange = c.req.query('trendsRange') || 'week';
  const groupBy = c.req.query('groupBy') || 'timer'; // 'timer' | 'task' | 'mode'
  const anchorParam = c.req.query('anchor');
  const todayIso = toIsoDate(new Date());
  const anchorIso =
    anchorParam && /^\d{4}-\d{2}-\d{2}$/.test(anchorParam) ? anchorParam : todayIso;
  const customFrom = c.req.query('from');
  const customTo = c.req.query('to');

  const [sessions, timers, tasks, settingsRow, extUsage, frictionEvents] = await Promise.all([
    db
      .select()
      .from(focusSessionsTable)
      .where(eq(focusSessionsTable.userId, userId))
      .orderBy(desc(focusSessionsTable.startedAt), desc(focusSessionsTable.createdAt))
      .all(),
    db
      .select()
      .from(focusTimersTable)
      .where(eq(focusTimersTable.userId, userId))
      .all(),
    db
      .select({ id: tasksTable.id, title: tasksTable.title })
      .from(tasksTable)
      .where(eq(tasksTable.userId, userId))
      .all(),
    db
      .select()
      .from(focusSettingsTable)
      .where(eq(focusSettingsTable.userId, userId))
      .get(),
    db
      .select()
      .from(extensionUsageTable)
      .where(eq(extensionUsageTable.userId, userId))
      .all(),
    db
      .select()
      .from(frictionEventsTable)
      .where(eq(frictionEventsTable.userId, userId))
      .all(),
  ]);

  const timerMap = new Map(timers.map((t) => [t.id, t]));
  const taskMap = new Map(tasks.map((t) => [t.id, t]));
  const validSessions = sessions.filter((s) => s.status !== 'abandoned');

  // ── 1. Global KPIs & Streak ─────────────────────────────
  const yesterdayIso = addDays(todayIso, -1);
  let todayPomoCount = 0;
  let yesterdayPomoCount = 0;
  let todayFocusMinutes = 0;
  let yesterdayFocusMinutes = 0;
  let totalPomoCount = 0;
  let totalFocusMinutes = 0;
  let flowSum = 0;
  let flowCount = 0;

  const dailyMinutesMap = new Map<string, number>();

  for (const s of validSessions) {
    const mins = getEffectiveMinutes(s);
    const startRaw = s.startedAt || s.createdAt || new Date().toISOString();
    const day = startRaw.slice(0, 10);
    const isPomo = s.type === 'pomodoro' || s.type === 'deep_work';

    totalFocusMinutes += mins;
    if (isPomo) totalPomoCount += 1;
    dailyMinutesMap.set(day, (dailyMinutesMap.get(day) || 0) + mins);

    if (day === todayIso) {
      todayFocusMinutes += mins;
      if (isPomo) todayPomoCount += 1;
    } else if (day === yesterdayIso) {
      yesterdayFocusMinutes += mins;
      if (isPomo) yesterdayPomoCount += 1;
    }

    if (s.flowRating && s.flowRating >= 1 && s.flowRating <= 3) {
      flowSum += s.flowRating;
      flowCount += 1;
    }
  }

  // Current & Best Streak
  let currentStreakDays = 0;
  let cursor = dailyMinutesMap.has(todayIso) ? todayIso : yesterdayIso;
  while ((dailyMinutesMap.get(cursor) || 0) > 0) {
    currentStreakDays += 1;
    cursor = addDays(cursor, -1);
  }

  const sortedActiveDays = Array.from(dailyMinutesMap.entries())
    .filter(([, mins]) => mins > 0)
    .map(([d]) => d)
    .sort();
  let bestStreakDays = 0;
  let runStreak = 0;
  let prevDay: string | null = null;
  for (const d of sortedActiveDays) {
    if (prevDay && addDays(prevDay, 1) === d) {
      runStreak += 1;
    } else {
      runStreak = 1;
    }
    if (runStreak > bestStreakDays) bestStreakDays = runStreak;
    prevDay = d;
  }

  // ── 2. Breakdown (Donut + Focus Ranking) ─────────────────
  const { fromIso, toIso } = getRangeBounds(range, anchorIso, customFrom, customTo);
  const rangeSessions = validSessions.filter((s) => {
    const day = (s.startedAt || s.createdAt || '').slice(0, 10);
    return day >= fromIso && day <= toIso;
  });

  const palette = ['#8b5cf6', '#6366f1', '#10b981', '#f59e0b', '#06b6d4', '#f43f5e'];
  const bucketMap = new Map<string, { id: string; name: string; color: string; minutes: number; sessions: number }>();

  for (const s of rangeSessions) {
    const mins = getEffectiveMinutes(s);
    let key = 'unassigned';
    let name = s.label || 'Quick Focus';
    let color = '#8b5cf6';

    if (groupBy === 'task') {
      if (s.taskId && taskMap.has(s.taskId)) {
        key = `task:${s.taskId}`;
        name = taskMap.get(s.taskId)!.title;
        color = '#6366f1';
      } else {
        key = `label:${s.label || 'General'}`;
        name = s.label || 'General Focus';
      }
    } else if (groupBy === 'mode') {
      key = `mode:${s.type}`;
      name =
        s.type === 'stopwatch'
          ? 'Stopwatch'
          : s.type === 'flowtime'
            ? 'Flowtime'
            : 'Pomodoro';
      color = s.type === 'stopwatch' ? '#6366f1' : s.type === 'flowtime' ? '#10b981' : '#8b5cf6';
    } else {
      if (s.timerId && timerMap.has(s.timerId)) {
        const timer = timerMap.get(s.timerId)!;
        key = `timer:${timer.id}`;
        name = timer.name;
        color = timer.color;
      } else {
        key = `label:${s.label || 'Quick Focus'}`;
        name = s.label || 'Quick Focus';
      }
    }

    const existing = bucketMap.get(key);
    if (existing) {
      existing.minutes += mins;
      existing.sessions += 1;
    } else {
      const fallbackColor = palette[bucketMap.size % palette.length];
      bucketMap.set(key, {
        id: key,
        name,
        color: color || fallbackColor,
        minutes: mins,
        sessions: 1,
      });
    }
  }

  const rangeTotalMinutes = Array.from(bucketMap.values()).reduce((acc, b) => acc + b.minutes, 0);
  const breakdown = Array.from(bucketMap.values())
    .sort((a, b) => b.minutes - a.minutes)
    .map((item) => ({
      ...item,
      percentage: rangeTotalMinutes > 0 ? Math.round((item.minutes / rangeTotalMinutes) * 100) : 0,
    }));

  // ── 3. Trends (Week / Month / Year + Daily Average) ──────
  const trendBars: Array<{ key: string; label: string; minutes: number }> = [];
  if (trendsRange === 'month') {
    const [y, m] = anchorIso.split('-').map(Number);
    const daysInMonth = new Date(Date.UTC(y, m, 0)).getUTCDate();
    for (let dayNum = 1; dayNum <= daysInMonth; dayNum++) {
      const iso = `${y}-${String(m).padStart(2, '0')}-${String(dayNum).padStart(2, '0')}`;
      trendBars.push({ key: iso, label: String(dayNum), minutes: dailyMinutesMap.get(iso) || 0 });
    }
  } else if (trendsRange === 'year') {
    const y = anchorIso.slice(0, 4);
    const monthTotals = new Array<number>(12).fill(0);
    for (const [dayIso, mins] of dailyMinutesMap.entries()) {
      if (dayIso.startsWith(`${y}-`)) {
        const idx = Number(dayIso.slice(5, 7)) - 1;
        if (idx >= 0 && idx < 12) monthTotals[idx] += mins;
      }
    }
    const monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    for (let i = 0; i < 12; i++) {
      trendBars.push({ key: `${y}-${String(i + 1).padStart(2, '0')}`, label: monthNames[i], minutes: monthTotals[i] });
    }
  } else {
    const [y, m, d] = anchorIso.split('-').map(Number);
    const dow = new Date(Date.UTC(y, m - 1, d)).getUTCDay();
    const weekStart = addDays(anchorIso, -dow);
    const dayLabels = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];
    for (let i = 0; i < 7; i++) {
      const iso = addDays(weekStart, i);
      trendBars.push({ key: iso, label: dayLabels[i], minutes: dailyMinutesMap.get(iso) || 0 });
    }
  }

  const trendsTotalMinutes = trendBars.reduce((acc, b) => acc + b.minutes, 0);
  const nonZeroBuckets = trendBars.filter((b) => b.minutes > 0).length;
  const dailyAverageMinutes =
    nonZeroBuckets > 0 ? Math.round(trendsTotalMinutes / nonZeroBuckets) : 0;

  // ── 4. Weekly 24h Timeline Block Matrix ──────────────────
  const [ay, am, ad] = anchorIso.split('-').map(Number);
  const anchorDow = new Date(Date.UTC(ay, am - 1, ad)).getUTCDay();
  const matrixStart = addDays(anchorIso, -anchorDow);
  const matrixEnd = addDays(matrixStart, 6);

  const timelineBlocks: Array<{
    id: string;
    date: string;
    dayIndex: number;
    startMinute: number;
    endMinute: number;
    durationMinutes: number;
    label: string;
    color: string;
  }> = [];

  for (const s of validSessions) {
    const startStr = s.startedAt || s.createdAt;
    if (!startStr) continue;
    const day = startStr.slice(0, 10);
    if (day < matrixStart || day > matrixEnd) continue;

    const dt = new Date(startStr);
    if (Number.isNaN(dt.getTime())) continue;
    const startMinute = dt.getUTCHours() * 60 + dt.getUTCMinutes();
    const mins = Math.max(5, getEffectiveMinutes(s));
    const endMinute = Math.min(1440, startMinute + mins);
    const timer = s.timerId ? timerMap.get(s.timerId) : undefined;

    timelineBlocks.push({
      id: s.id,
      date: day,
      dayIndex: dt.getUTCDay(),
      startMinute,
      endMinute,
      durationMinutes: mins,
      label: s.label || timer?.name || 'Focus',
      color: timer?.color || '#8b5cf6',
    });
  }

  // ── 5. Most Focused Time (24-hour distribution) ──────────
  const hourBuckets = Array.from({ length: 24 }, (_, hour) => ({
    hour,
    label: `${String(hour).padStart(2, '0')}:00`,
    totalMinutes: 0,
    sessions: 0,
  }));

  for (const s of validSessions) {
    const startStr = s.startedAt || s.createdAt;
    if (!startStr) continue;
    const dt = new Date(startStr);
    if (Number.isNaN(dt.getTime())) continue;
    const h = dt.getUTCHours();
    hourBuckets[h].totalMinutes += getEffectiveMinutes(s);
    hourBuckets[h].sessions += 1;
  }

  let peakHour = 9;
  let peakMinutes = -1;
  for (const b of hourBuckets) {
    if (b.totalMinutes > peakMinutes) {
      peakMinutes = b.totalMinutes;
      peakHour = b.hour;
    }
  }
  const peakWindowLabel =
    peakMinutes > 0
      ? `${String(peakHour).padStart(2, '0')}:00 – ${String((peakHour + 2) % 24).padStart(2, '0')}:00`
      : 'No peak window yet';

  // ── 6. 365-Day Consistency Heatmap ───────────────────────
  const heatmap365: Array<{ date: string; minutes: number; level: 0 | 1 | 2 | 3 | 4 }> = [];
  for (let offset = 364; offset >= 0; offset--) {
    const dIso = addDays(todayIso, -offset);
    const mins = dailyMinutesMap.get(dIso) || 0;
    const level: 0 | 1 | 2 | 3 | 4 =
      mins === 0 ? 0 : mins < 30 ? 1 : mins < 60 ? 2 : mins < 120 ? 3 : 4;
    heatmap365.push({ date: dIso, minutes: mins, level });
  }

  // ── 7. Shield & Extension Telemetry ──────────────────────
  const distractionSeconds = extUsage.reduce((acc, u) => acc + (u.durationSeconds || 0), 0);
  const blockedAttempts = frictionEvents.filter((f) => f.eventType === 'blocked_attempt').length;
  const domainTotals = new Map<string, number>();
  for (const u of extUsage) {
    domainTotals.set(u.domain, (domainTotals.get(u.domain) || 0) + (u.durationSeconds || 0));
  }
  const topDomains = Array.from(domainTotals.entries())
    .sort((a, b) => b[1] - a[1])
    .slice(0, 6)
    .map(([domain, seconds]) => ({
      domain,
      minutes: Math.round(seconds / 60),
    }));

  return jsonOk(c, {
    kpis: {
      todayPomoCount,
      yesterdayPomoCount,
      todayFocusMinutes,
      yesterdayFocusMinutes,
      totalPomoCount,
      totalFocusMinutes,
      currentStreakDays,
      bestStreakDays,
      dailyGoalMinutes: settingsRow?.dailyGoalMinutes ?? 120,
      avgFlowRating: flowCount > 0 ? Number((flowSum / flowCount).toFixed(2)) : null,
    },
    breakdown: {
      range,
      fromIso,
      toIso,
      totalMinutes: rangeTotalMinutes,
      items: breakdown,
    },
    trends: {
      range: trendsRange,
      totalMinutes: trendsTotalMinutes,
      dailyAverageMinutes,
      bars: trendBars,
    },
    timeline: {
      weekStart: matrixStart,
      weekEnd: matrixEnd,
      blocks: timelineBlocks,
    },
    mostFocusedTime: {
      peakWindowLabel,
      hours: hourBuckets,
    },
    heatmap365,
    shieldTelemetry: {
      focusMinutes: totalFocusMinutes,
      distractionMinutes: Math.round(distractionSeconds / 60),
      blockedAttempts,
      topDomains,
    },
  });
});
