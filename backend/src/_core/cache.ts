import type { Context, MiddlewareHandler } from 'hono';
import type { AppVariables, Env } from '../types';

export type CacheDomain = 'planner' | 'finance' | 'mind' | 'focus' | 'assets' | 'profile';

export const ALL_CACHE_DOMAINS: readonly CacheDomain[] = ['planner', 'mind', 'finance', 'focus', 'assets', 'profile'];
export const INTERNAL_BATCH_HEADER = 'X-LS-Internal-Batch';
let internalBatchToken: string | null = null;
export function getInternalBatchToken(): string {
  if (!internalBatchToken) {
    internalBatchToken = crypto.randomUUID();
  }
  return internalBatchToken;
}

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
const L1_EPOCH_TTL_MS = 5_000;

const l1PayloadCache = new Map<string, CachedPayload>();
const l1EpochCache = new Map<string, CachedEpoch>();

function pruneL1IfNeeded<T>(map: Map<string, T>, maxEntries: number) {
  if (map.size < maxEntries) return;
  const oldestKey = map.keys().next().value;
  if (oldestKey !== undefined) {
    map.delete(oldestKey);
  }
}

function getEdgeCache(): Cache | null {
  try {
    if (typeof caches === 'undefined') return null;
    const cfCaches = caches as unknown as { default?: Cache };
    return cfCaches?.default ?? null;
  } catch {
    return null;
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

function buildNormalizedParts(urlStr: string): { pathname: string; query: string } {
  const url = new URL(urlStr);
  const sortedParams = Array.from(url.searchParams.entries())
    .sort(([aKey, aVal], [bKey, bVal]) =>
      aKey === bKey ? aVal.localeCompare(bVal) : aKey.localeCompare(bKey)
    )
    .map(([k, v]) => `${encodeURIComponent(k)}=${encodeURIComponent(v)}`)
    .join('&');
  return { pathname: url.pathname, query: sortedParams };
}

function buildNormalizedCacheKey(
  userId: string,
  domain: CacheDomain,
  version: string,
  urlStr: string
): { l1Key: string; edgeUrl: string } {
  const { pathname, query } = buildNormalizedParts(urlStr);
  const qs = query ? `?${query}` : '';
  const l1Key = `${l1Prefix(userId, domain)}v${version}:${pathname}${qs}`;
  // Synthetic private Cache API key — scoped strictly by userId + domain + epoch version
  const edgeUrl = `https://ls-internal-cache.local/v1/${encodeURIComponent(userId)}/${domain}/${encodeURIComponent(version)}${pathname}${qs}`;
  return { l1Key, edgeUrl };
}

function waitUntilSafe(c: Context, promise: Promise<unknown>) {
  try {
    c.executionCtx.waitUntil(promise.catch(() => {}));
  } catch {
    promise.catch(() => {});
  }
}

export function clearIsolateDomainCache(userId: string, domain: CacheDomain): void {
  const prefix = l1Prefix(userId, domain);
  for (const existingKey of l1PayloadCache.keys()) {
    if (existingKey.startsWith(prefix)) {
      l1PayloadCache.delete(existingKey);
    }
  }
}

export async function getDomainVersion(
  env: Env,
  userId: string,
  domain: CacheDomain,
  opts?: { bypassL1?: boolean }
): Promise<string> {
  const key = epochStorageKey(userId, domain);
  const now = Date.now();
  if (!opts?.bypassL1) {
    const l1 = l1EpochCache.get(key);
    if (l1 && l1.expiresAt > now) {
      return l1.version;
    }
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

export async function getAllDomainVersions(
  env: Env,
  userId: string,
  opts?: { bypassL1?: boolean }
): Promise<Record<CacheDomain, string>> {
  const [planner, mind, finance, focus, assets, profile] = await Promise.all([
    getDomainVersion(env, userId, 'planner', opts),
    getDomainVersion(env, userId, 'mind', opts),
    getDomainVersion(env, userId, 'finance', opts),
    getDomainVersion(env, userId, 'focus', opts),
    getDomainVersion(env, userId, 'assets', opts),
    getDomainVersion(env, userId, 'profile', opts)
  ]);
  return { planner, mind, finance, focus, assets, profile };
}

export async function bumpDomainVersion(
  env: Env,
  userId: string,
  domain: CacheDomain,
  opts?: { skipKvWrite?: boolean }
): Promise<string> {
  const key = epochStorageKey(userId, domain);
  const nextVersion = `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 6)}`;

  clearIsolateDomainCache(userId, domain);

  pruneL1IfNeeded(l1EpochCache, L1_MAX_ENTRIES);
  l1EpochCache.set(key, {
    version: nextVersion,
    expiresAt: Date.now() + L1_EPOCH_TTL_MS
  });

  if (!opts?.skipKvWrite) {
    try {
      if (env.KV) {
        await env.KV.put(key, nextVersion, { expirationTtl: 86400 * 7 });
      }
    } catch {
      // Fail open on KV write quota/error; L1 in current isolate + batch still fresh
    }
  }

  return nextVersion;
}

export interface DomainCacheOptions {
  ttlSeconds?: number;
  skipPaths?: string[];
}

/**
 * 2-tier read-through cache (In-isolate L1 Map + Cloudflare Edge Cache API `caches.default`)
 * with ETag / 304 support and automatic domain epoch invalidation on mutating requests.
 * Zero KV writes are used for GET responses so Free Plan's 1,000 KV writes/day limit is preserved.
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
        const isInternalBatch = c.req.header(INTERNAL_BATCH_HEADER) === getInternalBatchToken();
        await bumpDomainVersion(c.env, userId, domain, { skipKvWrite: isInternalBatch });
      }
      return;
    }

    if (method !== 'GET' || c.req.query('nocache') === '1') {
      return next();
    }

    const userId = c.get('userId');
    if (!userId) {
      await next();
      return;
    }

    const version = await getDomainVersion(c.env, userId, domain);
    const { l1Key, edgeUrl } = buildNormalizedCacheKey(userId, domain, version, c.req.url);
    const ifNoneMatch = c.req.header('If-None-Match');
    const now = Date.now();

    // 1. Check L1 Isolate Cache
    let cached = l1PayloadCache.get(l1Key);
    if (cached && cached.expiresAt <= now) {
      l1PayloadCache.delete(l1Key);
      cached = undefined;
    }

    let source: 'L1' | 'EDGE' | null = cached ? 'L1' : null;

    // 2. Check Tier 2: Cloudflare Edge Cache API (`caches.default`, 0 KV reads/writes)
    if (!cached) {
      const edgeCache = getEdgeCache();
      if (edgeCache) {
        try {
          const matched = await edgeCache.match(edgeUrl);
          if (matched) {
            const bodyText = await matched.text();
            const matchedEtag = matched.headers.get('ETag') || computeWeakEtag(bodyText);
            if (bodyText) {
              cached = {
                body: bodyText,
                etag: matchedEtag,
                expiresAt: now + L1_PAYLOAD_TTL_MS
              };
              pruneL1IfNeeded(l1PayloadCache, L1_MAX_ENTRIES);
              l1PayloadCache.set(l1Key, cached);
              source = 'EDGE';
            }
          }
        } catch {
          // Ignore Edge Cache read error and fall through to D1
        }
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
      l1PayloadCache.set(l1Key, entry);

      const edgeCache = getEdgeCache();
      if (edgeCache) {
        const edgeResponse = new Response(bodyText, {
          status: 200,
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
            ETag: etag,
            'Cache-Control': `public, max-age=${ttlSeconds}`
          }
        });
        waitUntilSafe(c, edgeCache.put(edgeUrl, edgeResponse));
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
