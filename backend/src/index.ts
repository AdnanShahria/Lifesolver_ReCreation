import { Hono } from 'hono';
import { cors } from 'hono/cors';
import { sql, eq } from 'drizzle-orm';
import {
  tasksTable,
  featureUsageLogsTable,
  featureRequestsTable,
  notesTable,
  noteShareLinksTable
} from '@lifesolver/database';
import type { Env, AppVariables } from './types';
import { getDb } from './_core/db';
import { authMiddleware } from './_core/auth.middleware';
import { subscriptionMiddleware } from './_core/subscription.middleware';
import { jsonOk, jsonError } from './_core/response';
import { authRouter } from './Auth';
import { plannerRouter } from './Planner';
import { financeRouter } from './Finance';
import { mindRouter } from './Mind';
import { focusRouter } from './Focus';
import { assetsRouter, evaluateAllAssetsNotifications, getPublicAssetShare } from './Assets';
import { copilotRouter } from './Copilot';
import { adminRouter } from './Admin/AdminRouter';
import { settingsRouter } from './Settings/SettingsRouter';
import { createSyncBatchRouter } from './Sync/BatchRouter';

const app = new Hono<{ Bindings: Env; Variables: AppVariables }>();

// Structured JSON request logging for Cloudflare Workers Logs (skip noisy health probes)
app.use('*', async (c, next) => {
  if (c.req.path === '/api/system/probe') {
    return next();
  }
  const start = Date.now();
  await next();
  const durationMs = Date.now() - start;
  if (c.res) {
    try {
      c.res.headers.set('Server-Timing', `app;dur=${durationMs}`);
    } catch {
      // Immutable response headers (e.g., certain static/304 edge responses)
    }
  }
  console.log(
    JSON.stringify({
      level: 'info',
      event: 'http_request',
      method: c.req.method,
      path: c.req.path,
      status: c.res.status,
      durationMs
    })
  );
});

const apiCors = cors({
  origin: (origin, c) => {
    if (!origin) return '*';
    const allowedOrigins = [
      c.env.FRONTEND_URL,
      'http://localhost:5173',
      'http://127.0.0.1:5173',
      'http://localhost:8788',
      'http://127.0.0.1:8788'
    ].filter(Boolean);
    const isAdminPath = c.req.path.startsWith('/api/admin') || c.req.path.startsWith('/adm/api');
    if (allowedOrigins.includes(origin) || (!isAdminPath && origin.startsWith('chrome-extension://'))) {
      return origin;
    }
    return c.env.FRONTEND_URL || 'https://lifesolver.orbitsaas.cloud';
  },
  allowMethods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
  allowHeaders: ['Content-Type', 'Authorization', 'If-None-Match'],
  exposeHeaders: ['ETag', 'X-Cache', 'Server-Timing'],
  credentials: true
});

app.use('/api/*', apiCors);
app.use('/adm/api/*', apiCors);

app.onError((err, c) => {
  console.error(
    JSON.stringify({
      level: 'error',
      event: 'unhandled_worker_error',
      method: c.req.method,
      path: c.req.path,
      error: err instanceof Error ? err.message : String(err)
    })
  );
  return jsonError(c, 'Something went wrong on our end. Please try again.', 'INTERNAL_ERROR', 500);
});

// ── System Diagnostics Probe ──────────────────────
app.get('/api/system/probe', (c) => {
  return jsonOk(c, {
    status: 'online',
    version: '3.2.2',
    environment: c.env.ENVIRONMENT || 'production',
    timestamp: new Date().toISOString(),
    cloudflareEdge: true,
    bindings: {
      db: !!c.env.DB,
      turso: !!c.env.TURSO_URL,
      kv: !!c.env.KV,
      r2: !!c.env.R2_BUCKET,
      ai: !!c.env.AI,
      vectorize: !!c.env.VECTORIZE_INDEX,
      queue: !!c.env.NOTIFICATION_QUEUE,
      assets: !!c.env.ASSETS
    }
  });
});

// ── Public Client Runtime Config (No Secrets) ─────
app.get('/api/system/client-config', (c) => {
  c.header('Cache-Control', 'public, max-age=60, stale-while-revalidate=300');
  return jsonOk(c, {
    version: '3.2.2',
    environment: c.env.ENVIRONMENT || 'production',
    apiBaseUrl: c.env.FRONTEND_URL || new URL(c.req.url).origin,
    auth: {
      emailPassword: true,
      google: {
        enabled: Boolean(c.env.GOOGLE_CLIENT_ID && c.env.JWT_SECRET),
        webClientId: c.env.GOOGLE_CLIENT_ID || null,
        iosClientId: c.env.GOOGLE_IOS_CLIENT_ID || null,
        androidClientId: c.env.GOOGLE_ANDROID_CLIENT_ID || null,
        browserOAuthEnabled: Boolean(
          c.env.GOOGLE_CLIENT_ID && c.env.GOOGLE_CLIENT_SECRET && c.env.JWT_SECRET
        ),
        browserOAuthPath: '/api/auth/google',
        mobileCallbackScheme: 'lifesolver'
      }
    },
    features: {
      planner: true,
      finance: true,
      mind: true,
      assets: true,
      orbitmail: Boolean(
        c.env.ORBITMAIL_API_URL || c.env.GMAIL_APP_PASSWORD || c.env.RESEND_API_KEY
      )
    }
  });
});

// ── Mobile OTA Version & APK Download (R2) ────────
app.get('/api/system/app-version', async (c) => {
  c.header('Cache-Control', 'no-store');
  const origin = new URL(c.req.url).origin;
  const fallback = {
    version: '3.2.2',
    build: 1,
    downloadUrl: `${origin}/api/system/download-apk`,
    releaseNotes: 'Latest LifeSolver Android APK',
    updatedAt: null,
  };
  try {
    if (!c.env.R2_BUCKET) return jsonOk(c, fallback);
    const obj = await c.env.R2_BUCKET.get('releases/version.json');
    if (!obj) return jsonOk(c, fallback);
    const rawText = (await obj.text()).replace(/^\uFEFF/, '').trim();
    if (!rawText) return jsonOk(c, fallback);
    const data = JSON.parse(rawText) as Record<string, unknown>;
    return jsonOk(c, {
      ...fallback,
      ...data,
      downloadUrl: (data.downloadUrl as string) || fallback.downloadUrl,
    });
  } catch {
    return jsonOk(c, fallback);
  }
});

app.get('/api/system/download-apk', async (c) => {
  if (!c.env.R2_BUCKET) {
    return c.json({ success: false, error: 'File storage is temporarily unavailable.' }, 503);
  }
  const abiParam = (c.req.query('abi') || '').trim().toLowerCase();
  const preferredKey =
    abiParam === 'armeabi-v7a' || abiParam === 'arm32'
      ? 'releases/lifesolver-armeabi-v7a.apk'
      : 'releases/lifesolver-latest.apk';
  let obj = await c.env.R2_BUCKET.get(preferredKey);
  if (!obj && preferredKey !== 'releases/lifesolver-latest.apk') {
    obj = await c.env.R2_BUCKET.get('releases/lifesolver-latest.apk');
  }
  if (!obj) {
    return c.json({ success: false, error: 'APK not uploaded yet' }, 404);
  }
  const headers = new Headers();
  headers.set('Content-Type', 'application/vnd.android.package-archive');
  headers.set('Content-Disposition', 'attachment; filename="LifeSolver-latest.apk"');
  headers.set('Cache-Control', 'no-store');
  if (obj.size) headers.set('Content-Length', String(obj.size));
  return new Response(obj.body, { headers });
});

// ── Auth Module ───────────────────────────────────
app.route('/api/auth', authRouter);

// ── Settings & Locale Defaults ────────────────────
app.route('/api/settings', settingsRouter);

// ── Analytics Tracking (fire-and-forget safe) ─────
app.post('/api/analytics/track', authMiddleware, async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = (await c.req.json().catch(() => null)) as {
      featureKey?: string;
      category?: string;
      platform?: string;
      metadata?: unknown;
      eventDate?: string;
    } | null;

    const featureKey = typeof body?.featureKey === 'string' ? body.featureKey.trim().slice(0, 120) : '';
    if (!featureKey) {
      return jsonOk(c, { tracked: false });
    }

    const allowedCategories = new Set(['mind', 'focus', 'finance', 'planner', 'settings', 'other']);
    const rawCat = typeof body?.category === 'string' ? body.category.trim().toLowerCase() : 'other';
    const category = allowedCategories.has(rawCat) ? rawCat : 'other';
    const platform = body?.platform === 'flutter' ? 'flutter' : 'web';
    const rawDate = typeof body?.eventDate === 'string' ? body.eventDate.trim() : '';
    const eventDate = /^\d{4}-\d{2}-\d{2}$/.test(rawDate)
      ? rawDate
      : new Date().toISOString().slice(0, 10);

    let metadataJson: string | null = null;
    if (body?.metadata !== undefined && body?.metadata !== null) {
      try {
        metadataJson = JSON.stringify(body.metadata).slice(0, 2000);
      } catch {
        metadataJson = null;
      }
    }

    const db = getDb(c.env);
    await db.insert(featureUsageLogsTable).values({
      id: crypto.randomUUID(),
      userId,
      featureKey,
      category,
      platform,
      eventDate,
      metadataJson,
      createdAt: new Date().toISOString()
    });

    return jsonOk(c, { tracked: true });
  } catch (err) {
    console.warn('POST /api/analytics/track skipped:', err);
    return jsonOk(c, { tracked: false });
  }
});

// ── Feature Request Submission (Authenticated) ────
app.post('/api/feedback/feature-requests', authMiddleware, async (c) => {
  try {
    const userId = c.get('userId')!;
    const body = (await c.req.json().catch(() => null)) as {
      title?: string;
      description?: string;
      category?: string;
      platform?: string;
    } | null;

    const title = typeof body?.title === 'string' ? body.title.trim().slice(0, 160) : '';
    const description = typeof body?.description === 'string' ? body.description.trim().slice(0, 4000) : '';
    if (!title || !description) {
      return jsonError(c, 'Title and description are required', 'VALIDATION_ERROR', 400);
    }

    const category =
      typeof body?.category === 'string' && body.category.trim()
        ? body.category.trim().slice(0, 48)
        : 'general';
    const platform = body?.platform === 'flutter' ? 'flutter' : 'web';
    const id = crypto.randomUUID();
    const createdAt = new Date().toISOString();

    const db = getDb(c.env);
    await db.insert(featureRequestsTable).values({
      id,
      userId,
      title,
      description,
      category,
      status: 'open',
      platform,
      createdAt
    });

    return jsonOk(
      c,
      {
        id,
        userId,
        title,
        description,
        category,
        status: 'open',
        platform,
        createdAt
      },
      201
    );
  } catch (err) {
    console.error('POST /api/feedback/feature-requests error:', err);
    return jsonError(c, 'Failed to submit feature request', 'FEEDBACK_CREATE_ERROR', 500);
  }
});

// ── Public Expiring Note Share View (Before authMiddleware) ──
app.get('/api/mind/shared/:token', async (c) => {
  try {
    const token = c.req.param('token')?.trim();
    if (!token) {
      return jsonError(c, 'Invalid share token', 'INVALID_TOKEN', 400);
    }

    const db = getDb(c.env);
    const link = await db
      .select()
      .from(noteShareLinksTable)
      .where(eq(noteShareLinksTable.token, token))
      .get();

    if (!link) {
      return jsonError(c, 'Shared note link not found', 'NOT_FOUND', 404);
    }

    const nowMs = Date.now();
    const expiresMs = Date.parse(link.expiresAt);
    if (Number.isFinite(expiresMs) && expiresMs < nowMs) {
      return jsonError(c, 'This share link has expired', 'LINK_EXPIRED', 404);
    }

    const note = await db
      .select({
        id: notesTable.id,
        title: notesTable.title,
        content: notesTable.content,
        noteType: notesTable.noteType,
        checklistJson: notesTable.checklistJson,
        canvasJson: notesTable.canvasJson,
        paperPattern: notesTable.paperPattern,
        paperColor: notesTable.paperColor,
        studySubject: notesTable.studySubject,
        aiSummary: notesTable.aiSummary,
        markedSnippet: notesTable.markedSnippet,
        tags: notesTable.tags,
        updatedAt: notesTable.updatedAt,
        createdAt: notesTable.createdAt
      })
      .from(notesTable)
      .where(eq(notesTable.id, link.noteId))
      .get();

    if (!note) {
      return jsonError(c, 'Shared note no longer exists', 'NOT_FOUND', 404);
    }

    const parseJson = <T>(raw: string | null | undefined, fallback: T): T => {
      if (!raw) return fallback;
      try {
        return JSON.parse(raw) as T;
      } catch {
        return fallback;
      }
    };

    return jsonOk(c, {
      permission: link.permission,
      expiresAt: link.expiresAt,
      note: {
        id: note.id,
        title: note.title,
        content: note.content || '',
        noteType: note.noteType,
        checklist: parseJson(note.checklistJson, []),
        canvasData: parseJson(note.canvasJson, null),
        paperPattern: note.paperPattern || 'none',
        paperColor: note.paperColor || '#FFFFFF',
        studySubject: note.studySubject || null,
        aiSummary: note.aiSummary || null,
        markedSnippet: note.markedSnippet || null,
        tags: parseJson(note.tags, []),
        updatedAt: note.updatedAt,
        createdAt: note.createdAt
      }
    });
  } catch (err) {
    console.error('GET /api/mind/shared/:token error:', err);
    return jsonError(c, 'Failed to load shared note', 'SHARED_NOTE_ERROR', 500);
  }
});

// ── Public Expiring Asset Share View (Before authMiddleware) ──
app.get('/api/assets/shared/:token', async (c) => {
  try {
    const token = c.req.param('token')?.trim();
    if (!token) {
      return jsonError(c, 'Invalid share token', 'INVALID_TOKEN', 400);
    }

    const result = await getPublicAssetShare(c.env, token);
    if (!result.ok) {
      if (result.reason === 'expired') {
        return jsonError(c, 'This share link has expired', 'LINK_EXPIRED', 404);
      }
      return jsonError(c, 'Shared asset list not found', 'NOT_FOUND', 404);
    }

    c.header('Cache-Control', 'no-store');
    return jsonOk(c, result.data);
  } catch (err) {
    console.error('GET /api/assets/shared/:token error:', err);
    return jsonError(c, 'Failed to load shared asset list', 'SHARED_ASSETS_ERROR', 500);
  }
});

// ── 8 Core Verticals (Protected) ─────────────────

// 1. Planner (Tasks, Lists, Subtasks, Columns, Folders)
app.route('/api/planner', plannerRouter);

// 2. Mind (Notes, Study Canvas, Nested Folders, Flashcards)
app.route('/api/mind', mindRouter);

// 3. Finance (Ledger, Budgets, Savings, Bills, Loans, Analytics)
app.route('/api/finance', financeRouter);

// 4. Health (Habits, Gym, Vitals)
app.get('/api/health/habits', authMiddleware, subscriptionMiddleware, async (c) => {
  return jsonOk(c, { habits: [] });
});

// 5. Focus (Pomodoro, Stopwatch, Flowtime, Timers, Stats, Shield & Telemetry)
app.route('/api/focus', focusRouter);

// 6. Assets (Inventory, Warranties, Encrypted Vault, Maintenance, Insurance, Claims & Alerts)
app.route('/api/assets', assetsRouter);

// 7. Network (Contacts, Commitments)
app.get('/api/network/contacts', authMiddleware, subscriptionMiddleware, async (c) => {
  return jsonOk(c, { contacts: [] });
});

// 8. Copilot (Orbit AI Engine)
app.route('/api/copilot', copilotRouter);

// ── Billing & Subscriptions ───────────────────────
app.get('/api/billing/plans', async (c) => {
  c.header('Cache-Control', 'public, max-age=300, stale-while-revalidate=600');
  return jsonOk(c, {
    plans: [
      { id: 'free', name: 'Free Starter', price: 0 },
      { id: 'pro', name: 'Pro Life OS', price: 9.99 },
      { id: 'elite', name: 'Elite Master', price: 19.99 }
    ]
  });
});

// ── Offline Batched Sync Endpoint ─────────────────
app.route('/api/sync', createSyncBatchRouter(app.fetch));

// ── SysAdmin Monitoring & Governance Matrix ──────
app.route('/api/admin', adminRouter);
app.route('/adm/api', adminRouter);

// ── R2 Public Media CDN Serving ───────────────────
app.get('/cdn/:key{.*}', async (c) => {
  const rawKey = c.req.param('key');
  if (
    !rawKey ||
    rawKey.startsWith('/') ||
    rawKey.includes('..') ||
    rawKey.includes('\\') ||
    rawKey.includes('\0')
  ) {
    return c.notFound();
  }
  if (!c.env.R2_BUCKET) {
    return jsonError(c, 'File storage is temporarily unavailable.', 'STORAGE_UNAVAILABLE', 503);
  }
  const obj = await c.env.R2_BUCKET.get(rawKey);
  if (!obj) {
    return c.notFound();
  }
  const headers = new Headers();
  obj.writeHttpMetadata(headers);
  if (!headers.get('Content-Type')) {
    headers.set('Content-Type', 'application/octet-stream');
  }
  if (obj.httpEtag) {
    headers.set('ETag', obj.httpEtag);
  }
  headers.set('Cache-Control', 'public, max-age=31536000, immutable');
  headers.set('Access-Control-Allow-Origin', '*');
  headers.set('Cross-Origin-Resource-Policy', 'cross-origin');
  if (obj.size) {
    headers.set('Content-Length', String(obj.size));
  }
  return new Response(obj.body, { headers });
});

// ── Single-Worker SPA Static Asset Fallback ──────
app.all('/api/*', (c) => jsonError(c, 'API route not found', 'NOT_FOUND', 404));
app.all('/adm/api/*', (c) => jsonError(c, 'API route not found', 'NOT_FOUND', 404));

app.get('*', async (c) => {
  if (!c.env.ASSETS) {
    return c.notFound();
  }
  const assetRes = await c.env.ASSETS.fetch(c.req.raw);
  if (assetRes.status !== 404) {
    return assetRes;
  }
  // SPA client-side route fallback (e.g. /planner, /finance, /auth) -> /index.html
  const spaUrl = new URL('/index.html', c.req.url);
  return c.env.ASSETS.fetch(new Request(spaUrl.toString(), { method: 'GET', headers: c.req.raw.headers }));
});

export { app };

export default {
  fetch: app.fetch,

  async scheduled(controller: ScheduledController, env: Env, ctx: ExecutionContext): Promise<void> {
    ctx.waitUntil(
      (async () => {
        let overdueActiveTasks: number | null = null;
        let assetAlertsEval: { usersProcessed: number; alertsCreated: number } | null = null;
        if (env.DB) {
          try {
            const db = getDb(env);
            const todayStr = new Date().toISOString().slice(0, 10);
            const row = await db
              .select({
                count: sql<number>`COALESCE(SUM(CASE WHEN ${tasksTable.dueDate} IS NOT NULL AND substr(${tasksTable.dueDate}, 1, 10) < ${todayStr} AND ${tasksTable.status} NOT IN ('done', 'wont_do', 'archived', 'trashed') THEN 1 ELSE 0 END), 0)`
              })
              .from(tasksTable)
              .get();
            overdueActiveTasks = Number(row?.count || 0);
          } catch (err) {
            console.warn(
              JSON.stringify({
                level: 'warn',
                event: 'cron_overdue_probe_failed',
                error: err instanceof Error ? err.message : String(err)
              })
            );
          }

          try {
            assetAlertsEval = await evaluateAllAssetsNotifications(env);
          } catch (err) {
            console.warn(
              JSON.stringify({
                level: 'warn',
                event: 'cron_assets_eval_failed',
                error: err instanceof Error ? err.message : String(err)
              })
            );
          }
        }

        console.log(
          JSON.stringify({
            level: 'info',
            event: 'cron_triggered',
            cron: controller.cron,
            scheduledTime: new Date(controller.scheduledTime).toISOString(),
            environment: env.ENVIRONMENT || 'production',
            overdueActiveTasks,
            assetAlertsEval
          })
        );
      })()
    );
  }
} satisfies ExportedHandler<Env>;
