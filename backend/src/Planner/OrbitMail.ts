import { Hono } from 'hono';
import { eq, and, sql, ne, asc } from 'drizzle-orm';
import { getDb } from '../_core/db';
import { tasksTable, usersTable } from '@lifesolver/database';
import { jsonOk, jsonError } from '../_core/response';
import { authMiddleware } from '../_core/auth.middleware';
import { sendEmail, escapeHtml, type EmailDispatchResult } from '../_routers/EmailRouter';
import { resolveTodayIso } from './Tasks';
import type { Env, AppVariables } from '../types';

export const orbitmailRoute = new Hono<{ Bindings: Env; Variables: AppVariables }>();

orbitmailRoute.use('*', authMiddleware);

export interface OrbitMailDispatchLog {
  id: string;
  type: 'digest' | 'reminder' | 'broadcast';
  subject: string;
  provider: EmailDispatchResult['provider'];
  status: EmailDispatchResult['status'];
  sentAt: string;
  taskCount: number;
}

export interface OrbitMailGlobalStats {
  totalDispatches: number;
  lastDispatchAt: string | null;
}

function detectActiveProvider(env: Env): 'orbitmail' | 'gmail' | 'resend' | 'devlog' {
  if (env.ORBITMAIL_API_URL && env.ORBITMAIL_API_KEY) return 'orbitmail';
  if (env.GMAIL_USER && env.GMAIL_APP_PASSWORD) return 'gmail';
  if (env.RESEND_API_KEY) return 'resend';
  return 'devlog';
}

async function recordOrbitMailDispatch(
  env: Env,
  userId: string,
  entry: OrbitMailDispatchLog
): Promise<void> {
  if (!env.KV) return;
  try {
    const logKey = `orbitmail:logs:${userId}`;
    const existingLogs = (await env.KV.get<OrbitMailDispatchLog[]>(logKey, 'json')) || [];
    const nextLogs = [entry, ...(Array.isArray(existingLogs) ? existingLogs : [])].slice(0, 15);
    await env.KV.put(logKey, JSON.stringify(nextLogs));

    const statsKey = 'orbitmail:stats:global';
    const existingStats = (await env.KV.get<OrbitMailGlobalStats>(statsKey, 'json')) || {
      totalDispatches: 0,
      lastDispatchAt: null
    };
    const nextStats: OrbitMailGlobalStats = {
      totalDispatches: Number(existingStats?.totalDispatches || 0) + 1,
      lastDispatchAt: entry.sentAt
    };
    await env.KV.put(statsKey, JSON.stringify(nextStats));
  } catch (err) {
    console.warn('[OrbitMail] KV log write skipped:', err);
  }
}

// ── GET /status ──────────────────────────────────────
orbitmailRoute.get('/status', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);
    const todayStr = resolveTodayIso(c.req.query('today'));

    const [user, countsRow, recentDispatches] = await Promise.all([
      db
        .select({ email: usersTable.email, name: usersTable.name })
        .from(usersTable)
        .where(eq(usersTable.id, userId))
        .get(),
      db
        .select({
          alertTasksCount: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.contextType} = 'orbitmail' AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
          overdueCount: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.dueDate} IS NOT NULL AND substr(${tasksTable.dueDate}, 1, 10) < ${todayStr} AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
          todayCount: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.dueDate} IS NOT NULL AND substr(${tasksTable.dueDate}, 1, 10) = ${todayStr} AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`,
          pendingCount: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`
        })
        .from(tasksTable)
        .where(eq(tasksTable.userId, userId))
        .get(),
      (async (): Promise<OrbitMailDispatchLog[]> => {
        if (!c.env.KV) return [];
        try {
          const logs = await c.env.KV.get<OrbitMailDispatchLog[]>(`orbitmail:logs:${userId}`, 'json');
          return Array.isArray(logs) ? logs : [];
        } catch {
          return [];
        }
      })()
    ]);

    return jsonOk(c, {
      provider: detectActiveProvider(c.env),
      orbitmailConfigured: Boolean(c.env.ORBITMAIL_API_URL && c.env.ORBITMAIL_API_KEY),
      email: user?.email || c.get('userEmail') || '',
      alertTasksCount: Number(countsRow?.alertTasksCount || 0),
      overdueCount: Number(countsRow?.overdueCount || 0),
      todayCount: Number(countsRow?.todayCount || 0),
      pendingCount: Number(countsRow?.pendingCount || 0),
      recentDispatches
    });
  } catch (error: any) {
    console.error('OrbitMail status error:', error);
    return jsonError(c, 'Failed to fetch OrbitMail status', 'ORBITMAIL_STATUS_ERROR', 500);
  }
});

// ── POST /send-digest ────────────────────────────────
orbitmailRoute.post('/send-digest', async (c) => {
  try {
    const userId = c.get('userId')!;
    const db = getDb(c.env);

    let body: { today?: string } = {};
    try {
      body = await c.req.json();
    } catch {
      // optional JSON body
    }

    const todayStr = resolveTodayIso(body?.today || c.req.query('today'));

    const [user, activeTasks] = await Promise.all([
      db
        .select({ email: usersTable.email, name: usersTable.name })
        .from(usersTable)
        .where(eq(usersTable.id, userId))
        .get(),
      db
        .select()
        .from(tasksTable)
        .where(
          and(
            eq(tasksTable.userId, userId),
            ne(tasksTable.status, 'done'),
            ne(tasksTable.status, 'wont_do'),
            ne(tasksTable.status, 'archived'),
            ne(tasksTable.status, 'trashed')
          )
        )
        .orderBy(asc(tasksTable.dueDate), asc(tasksTable.orderIndex))
    ]);

    const recipientEmail = user?.email || c.get('userEmail');
    if (!recipientEmail) {
      return jsonError(c, 'User email not found', 'NOT_FOUND', 404);
    }

    const overdueTasks = activeTasks.filter(
      (t) => t.dueDate && t.dueDate.slice(0, 10) < todayStr
    );
    const todayTasks = activeTasks.filter(
      (t) => t.dueDate && t.dueDate.slice(0, 10) === todayStr
    );
    const orbitmailAlerts = activeTasks.filter((t) => t.contextType === 'orbitmail');

    const digestTasksMap = new Map<string, (typeof activeTasks)[number]>();
    for (const t of [...overdueTasks, ...todayTasks, ...orbitmailAlerts]) {
      digestTasksMap.set(t.id, t);
    }
    const digestTasks = Array.from(digestTasksMap.values()).slice(0, 25);

    const safeName = escapeHtml(user?.name || 'Planner User');
    const safeToday = escapeHtml(todayStr);

    const rowsHtml =
      digestTasks.length > 0
        ? digestTasks
            .map((t) => {
              const datePart = t.dueDate ? t.dueDate.slice(0, 10) : 'Unscheduled';
              const isOverdue = Boolean(t.dueDate && t.dueDate.slice(0, 10) < todayStr);
              const badge = isOverdue ? 'OVERDUE' : t.contextType === 'orbitmail' ? 'ORBITMAIL' : 'TODAY';
              return `<tr>
                <td style="padding:10px 12px;border-bottom:1px solid #e5e7eb;font-weight:600;color:#111827;">${escapeHtml(t.title)}</td>
                <td style="padding:10px 12px;border-bottom:1px solid #e5e7eb;color:#4b5563;">${escapeHtml(t.priority.toUpperCase())}</td>
                <td style="padding:10px 12px;border-bottom:1px solid #e5e7eb;color:${isOverdue ? '#dc2626' : '#4b5563'};">${escapeHtml(datePart)} (${badge})</td>
              </tr>`;
            })
            .join('')
        : `<tr><td colspan="3" style="padding:14px;text-align:center;color:#6b7280;">No overdue, today, or OrbitMail-flagged tasks remaining.</td></tr>`;

    const subject = `OrbitMail Daily Digest (${todayStr}) — ${overdueTasks.length} overdue, ${todayTasks.length} due today`;
    const html = `
      <div style="font-family:Inter,system-ui,-apple-system,sans-serif;max-width:640px;margin:0 auto;padding:24px;background:#ffffff;color:#111827;">
        <h2 style="margin:0 0 8px 0;font-size:20px;color:#111827;">OrbitMail Planner Digest</h2>
        <p style="margin:0 0 18px 0;color:#4b5563;font-size:14px;">Hello ${safeName}, here is your LifeSolver task briefing for <strong>${safeToday}</strong>.</p>
        <div style="display:flex;gap:12px;margin-bottom:18px;">
          <div style="padding:10px 14px;border-radius:8px;background:#fef2f2;color:#991b1b;font-size:13px;"><strong>${overdueTasks.length}</strong> Overdue</div>
          <div style="padding:10px 14px;border-radius:8px;background:#eff6ff;color:#1e40af;font-size:13px;"><strong>${todayTasks.length}</strong> Due Today</div>
          <div style="padding:10px 14px;border-radius:8px;background:#f5f3ff;color:#5b21b6;font-size:13px;"><strong>${activeTasks.length}</strong> Total Pending</div>
        </div>
        <table style="width:100%;border-collapse:collapse;border:1px solid #e5e7eb;border-radius:8px;font-size:13px;">
          <thead>
            <tr style="background:#f9fafb;text-align:left;color:#6b7280;">
              <th style="padding:10px 12px;border-bottom:1px solid #e5e7eb;">Task</th>
              <th style="padding:10px 12px;border-bottom:1px solid #e5e7eb;">Priority</th>
              <th style="padding:10px 12px;border-bottom:1px solid #e5e7eb;">Schedule</th>
            </tr>
          </thead>
          <tbody>${rowsHtml}</tbody>
        </table>
      </div>
    `;

    const dispatch = await sendEmail(
      {
        to: recipientEmail,
        subject,
        html,
        fromName: c.env.ORBITMAIL_FROM_NAME || 'OrbitMail · LifeSolver'
      },
      c.env
    );

    await recordOrbitMailDispatch(c.env, userId, {
      id: dispatch.messageId,
      type: 'digest',
      subject,
      provider: dispatch.provider,
      status: dispatch.status,
      sentAt: dispatch.sentAt,
      taskCount: digestTasks.length
    });

    return jsonOk(c, {
      dispatch,
      counts: {
        overdue: overdueTasks.length,
        today: todayTasks.length,
        orbitmailAlerts: orbitmailAlerts.length,
        pending: activeTasks.length
      }
    });
  } catch (error: any) {
    console.error('OrbitMail send-digest error:', error);
    return jsonError(c, 'Failed to dispatch OrbitMail digest', 'ORBITMAIL_DIGEST_ERROR', 500);
  }
});

// ── POST /remind/:taskId ─────────────────────────────
orbitmailRoute.post('/remind/:taskId', async (c) => {
  try {
    const userId = c.get('userId')!;
    const taskId = c.req.param('taskId');
    const db = getDb(c.env);

    const [task, user] = await Promise.all([
      db
        .select()
        .from(tasksTable)
        .where(and(eq(tasksTable.id, taskId), eq(tasksTable.userId, userId)))
        .get(),
      db
        .select({ email: usersTable.email, name: usersTable.name })
        .from(usersTable)
        .where(eq(usersTable.id, userId))
        .get()
    ]);

    if (!task) {
      return jsonError(c, 'Task not found', 'NOT_FOUND', 404);
    }

    const recipientEmail = user?.email || c.get('userEmail');
    if (!recipientEmail) {
      return jsonError(c, 'User email not found', 'NOT_FOUND', 404);
    }

    const safeName = escapeHtml(user?.name || 'Planner User');
    const safeTitle = escapeHtml(task.title);
    const safeDesc = task.description ? escapeHtml(task.description) : 'No additional notes.';
    const safeDue = escapeHtml(task.dueDate ? task.dueDate.slice(0, 10) : 'Unscheduled');
    const safePriority = escapeHtml(task.priority.toUpperCase());

    const subject = `OrbitMail Reminder: ${task.title}`;
    const html = `
      <div style="font-family:Inter,system-ui,-apple-system,sans-serif;max-width:560px;margin:0 auto;padding:24px;background:#ffffff;color:#111827;">
        <p style="margin:0 0 6px 0;font-size:12px;font-weight:700;letter-spacing:0.06em;text-transform:uppercase;color:#6366f1;">OrbitMail Task Reminder</p>
        <h2 style="margin:0 0 12px 0;font-size:20px;color:#111827;">${safeTitle}</h2>
        <p style="margin:0 0 16px 0;color:#4b5563;font-size:14px;">Hi ${safeName}, here is your requested reminder from LifeSolver Planner.</p>
        <div style="padding:14px 16px;border:1px solid #e5e7eb;border-radius:10px;background:#f9fafb;font-size:13px;line-height:1.6;">
          <div><strong>Priority:</strong> ${safePriority}</div>
          <div><strong>Due Date:</strong> ${safeDue}</div>
          <div><strong>Notes:</strong> ${safeDesc}</div>
        </div>
      </div>
    `;

    const dispatch = await sendEmail(
      {
        to: recipientEmail,
        subject,
        html,
        fromName: c.env.ORBITMAIL_FROM_NAME || 'OrbitMail · LifeSolver'
      },
      c.env
    );

    await recordOrbitMailDispatch(c.env, userId, {
      id: dispatch.messageId,
      type: 'reminder',
      subject,
      provider: dispatch.provider,
      status: dispatch.status,
      sentAt: dispatch.sentAt,
      taskCount: 1
    });

    return jsonOk(c, {
      dispatch,
      taskId
    });
  } catch (error: any) {
    console.error('OrbitMail remind error:', error);
    return jsonError(c, 'Failed to send OrbitMail task reminder', 'ORBITMAIL_REMIND_ERROR', 500);
  }
});
