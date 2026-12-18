import type { Context, MiddlewareHandler } from 'hono';
import type { AppVariables, Env } from '../types';

export type CacheDomain = 'planner' | 'finance' | 'mind' | 'profile';

interface CachedPayload {
  body: string;
  etag: string;
  expiresAt: number;
}

interface CachedEpoch {
  version: string;
  expiresAt: number;
}

const L1_MAX_ENTRIES = 250;
const L1_PAYLOAD_TTL_MS = 15_000;
const L1_EPOCH_TTL_MS = 10_000;

const l1PayloadCache = new Map<string, CachedPayload>();
const l1EpochCache = new Map<string, CachedEpoch>();

function pruneL1IfNeeded<T>(map: Map<string, T>, maxEntries: number) {
  if (map.size < maxEntries) return;
  const oldestKey = map.keys().next().value;
  if (oldestKey !== undefined) {
    map.delete(oldestKey);
  }
}

/**
 * Fast FNV-1a 32-bit weak ETag generator for JSON payloads.
 */
function computeWeakEtag(body: string): string {
  let hash = 0x811c9dc5;
  for (let i = 0; i < body.length; i++) {
    hash ^= body.charCodeAt(i);
    hash = Math.imul(hash, 0x01000193);
  }
  return `W/"${(hash >>> 0).toString(36)}-${body.length}"`;
}

function epochStorageKey(userId: string, domain: CacheDomain): string {
  return `cv:${userId}:${domain}`;
}

function l1Prefix(userId: string, domain: CacheDomain): string {
  return `rc:${domain}:${userId}:`;
}

function buildNormalizedCacheKey(
  userId: string,
  domain: CacheDomain,
  version: string,
  urlStr: string
): string {
  const url = new URL(urlStr);
  const sortedParams = Array.from(url.searchParams.entries())
    .sort(([aKey, aVal], [bKey, bVal]) =>
      aKey === bKey ? aVal.localeCompare(bVal) : aKey.localeCompare(bKey)
    )
    .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(v)}`)
    .join('&');
  return `${l1Prefix(userId, domain)}v${version}:${url.pathname}${sortedParams ? `?${sortedParams}` : ''}`;
}

function waitUntilSafe(c: Context, promise: Promise<unknown>) {
  try {
    c.executionCtx.waitUntil(promise.catch(() => {}));
  } catch {
    promise.catch(() => {});
  }
}

export async function getDomainVersion(
  env: Env,
  userId: string,
  domain: CacheDomain
): Promise<string> {
  const key = epochStorageKey(userId, domain);
  const now = Date.now();
  const l1 = l1EpochCache.get(key);
  if (l1 && l1.expiresAt > now) {
    return l1.version;
  }

  let version = '1';
  try {
    if (env.KV) {
      const stored = await env.KV.get(key);
      if (stored) version = stored;
    }
  } catch {
    // Fail open on transient KV read error
  }

  pruneL1IfNeeded(l1EpochCache, L1_MAX_ENTRIES);
  l1EpochCache.set(key, { version, expiresAt: now + L1_EPOCH_TTL_MS });
  return version;
}

export async function bumpDomainVersion(
  env: Env,
  userId: string,
  domain: CacheDomain
): Promise<void> {
  const key = epochStorageKey(userId, domain);
  const nextVersion = `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 6)}`;

  // Immediately invalidate warm isolate L1 entries for this user/domain
  const prefix = l1Prefix(userId, domain);
  for (const existingKey of l1PayloadCache.keys()) {
    if (existingKey.startsWith(prefix)) {
      l1PayloadCache.delete(existingKey);
    }
  }

  pruneL1IfNeeded(l1EpochCache, L1_MAX_ENTRIES);
  l1EpochCache.set(key, {
    version: nextVersion,
    expiresAt: Date.now() + L1_EPOCH_TTL_MS
  });

  try {
    if (env.KV) {
      await env.KV.put(key, nextVersion, { expirationTtl: 86400 * 7 });
    }
  } catch {
    // Ignore KV write failure; L1 in current isolate is still fresh
  }
}

export interface DomainCacheOptions {
  ttlSeconds?: number;
  skipPaths?: string[];
}

/**
 * 2-tier read-through cache (In-isolate L1 Map + Cloudflare KV L2) with ETag / 304 support
 * and automatic domain epoch invalidation on mutating requests.
 */
export function createDomainCacheMiddleware(
  domain: CacheDomain,
  options: DomainCacheOptions = {}
): MiddlewareHandler<{ Bindings: Env; Variables: AppVariables }> {
  const ttlSeconds = options.ttlSeconds ?? 120;
  const skipPaths = options.skipPaths ?? [];

  return async (c, next) => {
    const method = c.req.method.toUpperCase();
    const path = c.req.path;

    if (skipPaths.some((skip) => path.includes(skip))) {
      return next();
    }

    if (method === 'POST' || method === 'PUT' || method === 'PATCH' || method === 'DELETE') {
      await next();
      const userId = c.get('userId');
      if (userId && c.res && c.res.status < 400) {
        await bumpDomainVersion(c.env, userId, domain);
      }
      return;
    }

    if (method !== 'GET' || c.req.query('nocache') === '1') {
      return next();
    }

    // Auth middleware usually populates userId downstream; if not yet set, skip pre-lookup
    // Note: mount domain cache AFTER authMiddleware or in router after auth runs.
    const userId = c.get('userId');
    if (!userId) {
      await next();
      return;
    }

    const version = await getDomainVersion(c.env, userId, domain);
    const cacheKey = buildNormalizedCacheKey(userId, domain, version, c.req.url);
    const ifNoneMatch = c.req.header('If-None-Match');
    const now = Date.now();

    // 1. Check L1 Isolate Cache
    let cached = l1PayloadCache.get(cacheKey);
    if (cached && cached.expiresAt <= now) {
      l1PayloadCache.delete(cacheKey);
      cached = undefined;
    }

    let source: 'L1' | 'L2' | null = cached ? 'L1' : null;

    // 2. Check L2 Cloudflare KV Cache
    if (!cached && c.env.KV) {
      try {
        const kvVal = await c.env.KV.get<{ body: string; etag: string }>(cacheKey, 'json');
        if (kvVal?.body && kvVal?.etag) {
          cached = {
            body: kvVal.body,
            etag: kvVal.etag,
            expiresAt: now + L1_PAYLOAD_TTL_MS
          };
          pruneL1IfNeeded(l1PayloadCache, L1_MAX_ENTRIES);
          l1PayloadCache.set(cacheKey, cached);
          source = 'L2';
        }
      } catch {
        // Ignore KV error and fall through to D1
      }
    }

    if (cached && source) {
      if (ifNoneMatch && ifNoneMatch === cached.etag) {
        return new Response(null, {
          status: 304,
          headers: {
            ETag: cached.etag,
            'Cache-Control': 'private, no-cache',
            Vary: 'Authorization, Accept-Encoding',
            'X-Cache': `HIT-${source}-304`
          }
        });
      }

      return new Response(cached.body, {
        status: 200,
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
          ETag: cached.etag,
          'Cache-Control': 'private, no-cache',
          Vary: 'Authorization, Accept-Encoding',
          'X-Cache': `HIT-${source}`
        }
      });
    }

    // 3. Cache MISS -> Execute handler
    await next();

    if (!c.res || c.res.status !== 200) {
      return;
    }
    const contentType = c.res.headers.get('Content-Type') || '';
    if (!contentType.includes('application/json')) {
      return;
    }

    try {
      const cloned = c.res.clone();
      const bodyText = await cloned.text();
      if (!bodyText || bodyText.length > 1_500_000) {
        return;
      }

      const etag = computeWeakEtag(bodyText);
      const entry: CachedPayload = {
        body: bodyText,
        etag,
        expiresAt: Date.now() + L1_PAYLOAD_TTL_MS
      };

      pruneL1IfNeeded(l1PayloadCache, L1_MAX_ENTRIES);
      l1PayloadCache.set(cacheKey, entry);

      if (c.env.KV) {
        waitUntilSafe(
          c,
          c.env.KV.put(cacheKey, JSON.stringify({ body: bodyText, etag }), {
            expirationTtl: ttlSeconds
          })
        );
      }

      if (ifNoneMatch && ifNoneMatch === etag) {
        c.res = new Response(null, {
          status: 304,
          headers: {
            ETag: etag,
            'Cache-Control': 'private, no-cache',
            Vary: 'Authorization, Accept-Encoding',
            'X-Cache': 'MISS-304'
          }
        });
        return;
      }

      c.res.headers.set('ETag', etag);
      c.res.headers.set('Cache-Control', 'private, no-cache');
      c.res.headers.set('Vary', 'Authorization, Accept-Encoding');
      c.res.headers.set('X-Cache', 'MISS');
    } catch {
      // Never fail a live response because of cache serialization
    }
  };
}
