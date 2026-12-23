import { Hono } from 'hono';
import { z } from 'zod';
import { authMiddleware } from '../_core/auth.middleware';
import { jsonError, jsonOk } from '../_core/response';
import {
  bumpDomainVersion,
  getAllDomainVersions,
  INTERNAL_BATCH_HEADER,
  getInternalBatchToken,
  type CacheDomain
} from '../_core/cache';
import type { AppVariables, Env } from '../types';

export type AppFetchDispatcher = (
  req: Request,
  env: Env,
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  executionCtx?: any
) => Response | Promise<Response>;

const ALLOWED_PREFIXES = ['/api/planner/', '/api/mind/', '/api/finance/', '/api/focus/'] as const;

const operationSchema = z.object({
  opId: z.string().min(1).max(120),
  method: z.enum(['POST', 'PUT', 'PATCH', 'DELETE']),
  path: z.string().min(1).max(512),
  body: z.unknown().optional(),
  tempId: z.string().min(1).max(120).optional()
});

const batchSyncSchema = z.object({
  operations: z.array(operationSchema).min(1).max(40)
});

function isAllowedBatchPath(path: string): boolean {
  if (!path.startsWith('/api/')) return false;
  if (path.includes('..') || path.includes('//')) return false;
  if (
    path.startsWith('/api/sync') ||
    path.startsWith('/api/admin') ||
    path.startsWith('/adm/api')
  ) {
    return false;
  }
  if (path === '/api/auth/profile') return true;
  return ALLOWED_PREFIXES.some((prefix) => path.startsWith(prefix));
}

function resolveBatchDomain(path: string): CacheDomain | null {
  if (path.startsWith('/api/planner/')) return 'planner';
  if (path.startsWith('/api/mind/')) return 'mind';
  if (path.startsWith('/api/finance/')) return 'finance';
  if (path.startsWith('/api/focus/')) return 'focus';
  if (path === '/api/auth/profile') return 'profile';
  return null;
}

function replaceTempIdsInString(value: string, idMap: Record<string, string>): string {
  let out = value;
  for (const [tempId, serverId] of Object.entries(idMap)) {
    if (out.includes(tempId)) {
      out = out.split(tempId).join(serverId);
    }
  }
  return out;
}

function replaceTempIdsInValue(value: unknown, idMap: Record<string, string>): unknown {
  if (value === undefined || value === null || Object.keys(idMap).length === 0) {
    return value;
  }
  if (typeof value === 'string') {
    return replaceTempIdsInString(value, idMap);
  }
  if (Array.isArray(value)) {
    return value.map((item) => replaceTempIdsInValue(item, idMap));
  }
  if (typeof value === 'object') {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(value as Record<string, unknown>)) {
      out[k] = replaceTempIdsInValue(v, idMap);
    }
    return out;
  }
  return value;
}

function extractCreatedEntityId(payload: unknown): string | undefined {
  if (!payload || typeof payload !== 'object') return undefined;
  const root = payload as Record<string, unknown>;
  const data = (root.data && typeof root.data === 'object' ? root.data : root) as Record<
    string,
    unknown
  >;

  const nestedKeys = [
    'note',
    'task',
    'folder',
    'list',
    'account',
    'transaction',
    'budget',
    'bill',
    'loan',
    'transfer',
    'flashcard',
    'mcq'
  ];

  for (const key of nestedKeys) {
    const child = data[key];
    if (child && typeof child === 'object') {
      const id = (child as Record<string, unknown>).id;
      if (typeof id === 'string' && id.length > 0) {
        return id;
      }
    }
  }

  return typeof data.id === 'string' && data.id.length > 0 ? data.id : undefined;
}

export function createSyncBatchRouter(dispatchRequest: AppFetchDispatcher) {
  const syncRouter = new Hono<{ Bindings: Env; Variables: AppVariables }>();

  syncRouter.use('*', authMiddleware);

  // ── Lightweight Multi-Device Version Check (0 D1 Queries) ─────────
  syncRouter.get('/versions', async (c) => {
    try {
      const userId = c.get('userId')!;
      const versions = await getAllDomainVersions(c.env, userId);
      const etag = `W/"sv-${versions.planner}|${versions.mind}|${versions.finance}|${versions.focus}|${versions.profile}"`;
      const ifNoneMatch = c.req.header('If-None-Match');

      if (ifNoneMatch && ifNoneMatch === etag) {
        return new Response(null, {
          status: 304,
          headers: {
            ETag: etag,
            'Cache-Control': 'private, no-cache',
            Vary: 'Authorization'
          }
        });
      }

      c.header('ETag', etag);
      c.header('Cache-Control', 'private, no-cache');
      c.header('Vary', 'Authorization');
      return jsonOk(c, {
        versions,
        serverTime: new Date().toISOString()
      });
    } catch (error) {
      console.error('GET /api/sync/versions error:', error);
      return jsonError(c, 'Failed to fetch sync versions', 'SYNC_VERSIONS_ERROR', 500);
    }
  });

  syncRouter.post('/batch', async (c) => {
    try {
      const rawBody = await c.req.json().catch(() => null);
      const parsed = batchSyncSchema.safeParse(rawBody);
      if (!parsed.success) {
        return jsonError(
          c,
          parsed.error.issues[0]?.message || 'Invalid batch sync payload',
          'VALIDATION_ERROR',
          400
        );
      }

      const authHeader = c.req.header('Authorization') || '';
      const requestOrigin = new URL(c.req.url).origin;
      let execCtx: unknown;
      try {
        execCtx = c.executionCtx;
      } catch {
        execCtx = undefined;
      }

      const idMap: Record<string, string> = {};
      const results: Array<{
        opId: string;
        ok: boolean;
        status: number;
        data?: unknown;
        serverId?: string;
        error?: string;
      }> = [];

      let syncedCount = 0;
      let failedCount = 0;
      const touchedDomains = new Set<CacheDomain>();

      for (const op of parsed.data.operations) {
        const resolvedPath = replaceTempIdsInString(op.path.trim(), idMap);
        if (!isAllowedBatchPath(resolvedPath)) {
          failedCount += 1;
          results.push({
            opId: op.opId,
            ok: false,
            status: 403,
            error: `Disallowed sync path: ${resolvedPath}`
          });
          continue;
        }

        const resolvedBody =
          op.body !== undefined ? replaceTempIdsInValue(op.body, idMap) : undefined;
        const headers = new Headers();
        if (authHeader) {
          headers.set('Authorization', authHeader);
        }
        headers.set(INTERNAL_BATCH_HEADER, getInternalBatchToken());
        if (resolvedBody !== undefined && op.method !== 'DELETE') {
          headers.set('Content-Type', 'application/json');
        }

        const internalReq = new Request(`${requestOrigin}${resolvedPath}`, {
          method: op.method,
          headers,
          body:
            resolvedBody !== undefined && op.method !== 'DELETE'
              ? JSON.stringify(resolvedBody)
              : undefined
        });

        try {
          const res = await dispatchRequest(internalReq, c.env, execCtx);
          const payload = await res.json().catch(() => null);
          const isOk = res.ok && !(payload && typeof payload === 'object' && (payload as any).ok === false);

          if (isOk) {
            syncedCount += 1;
            const domain = resolveBatchDomain(resolvedPath);
            if (domain) {
              touchedDomains.add(domain);
            }
            const serverId = op.tempId ? extractCreatedEntityId(payload) : undefined;
            if (op.tempId && serverId) {
              idMap[op.tempId] = serverId;
            }
            results.push({
              opId: op.opId,
              ok: true,
              status: res.status,
              data: payload && typeof payload === 'object' && 'data' in payload
                ? (payload as any).data
                : payload,
              ...(serverId ? { serverId } : {})
            });
          } else {
            failedCount += 1;
            const errMsg =
              (payload && typeof payload === 'object' && ((payload as any).message || (payload as any).error)) ||
              `Request failed with status ${res.status}`;
            results.push({
              opId: op.opId,
              ok: false,
              status: res.status,
              error: String(errMsg)
            });
          }
        } catch (err) {
          failedCount += 1;
          results.push({
            opId: op.opId,
            ok: false,
            status: 500,
            error: err instanceof Error ? err.message : 'Internal batch operation failure'
          });
        }
      }

      const userId = c.get('userId')!;
      if (touchedDomains.size > 0) {
        await Promise.all(
          Array.from(touchedDomains).map((domain) => bumpDomainVersion(c.env, userId, domain))
        );
      }
      const versions = await getAllDomainVersions(c.env, userId);

      return jsonOk(c, {
        results,
        idMap,
        syncedCount,
        failedCount,
        versions
      });
    } catch (error) {
      console.error('POST /api/sync/batch error:', error);
      return jsonError(c, 'Failed to process batch sync', 'BATCH_SYNC_ERROR', 500);
    }
  });

  return syncRouter;
}
