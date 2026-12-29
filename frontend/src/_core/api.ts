import { broadcastCrossTab } from './offline/crossTabSync';
import {
  enqueueOfflineMutation,
  isOfflineSyncableMutation,
  resolveMutationDomain
} from './offline/syncQueue';

/**
 * Global API Client with Bearer token injection, ETag 304 revalidation,
 * offline mutation outbox queueing, and 402 interceptor.
 */
export class UpgradeRequiredError extends Error {
  constructor(public details: any) {
    super('Upgrade required to access this feature');
    this.name = 'UpgradeRequiredError';
  }
}

interface EtagCacheEntry {
  etag: string;
  data: unknown;
}

const inFlightGets = new Map<string, Promise<unknown>>();
const etagCache = new Map<string, EtagCacheEntry>();
const MAX_ETAG_ENTRIES = 150;

function storeEtagEntry(key: string, etag: string, data: unknown) {
  if (etagCache.size >= MAX_ETAG_ENTRIES) {
    const oldest = etagCache.keys().next().value;
    if (oldest !== undefined) etagCache.delete(oldest);
  }
  etagCache.set(key, { etag, data });
}

export function clearApiEtagCache(): void {
  etagCache.clear();
}

export function clearApiEtagCacheForDomain(domain: 'planner' | 'mind' | 'finance' | 'focus' | 'assets' | 'profile'): void {
  const prefix = domain === 'profile' ? '/api/auth/' : `/api/${domain}`;
  for (const k of etagCache.keys()) {
    if (k.includes(prefix)) {
      etagCache.delete(k);
    }
  }
}

if (typeof window !== 'undefined') {
  window.addEventListener('lifesolver:sync_flushed', (event: Event) => {
    const custom = event as CustomEvent<{ domains?: Array<'planner' | 'mind' | 'finance' | 'focus' | 'assets' | 'profile'> }>;
    if (Array.isArray(custom.detail?.domains)) {
      for (const domain of custom.detail.domains) {
        clearApiEtagCacheForDomain(domain);
      }
    }
  });
}

async function parseResponsePayload(response: Response): Promise<any> {
  const text = await response.text();
  if (!text) return null;
  try {
    return JSON.parse(text);
  } catch {
    return { message: text };
  }
}

function isNetworkFailure(err: unknown): boolean {
  if (typeof navigator !== 'undefined' && !navigator.onLine) return true;
  if (err instanceof TypeError) return true;
  if (err instanceof Error && /network|failed to fetch|load failed|offline/i.test(err.message)) {
    return true;
  }
  return false;
}

function parseRawBodyForQueue(body: RequestInit['body']): unknown {
  if (body === undefined || body === null) return undefined;
  if (typeof body === 'string') {
    try {
      return JSON.parse(body);
    } catch {
      return body;
    }
  }
  return body;
}

export const api = {
  async request<T>(endpoint: string, options: RequestInit = {}): Promise<T> {
    const token = localStorage.getItem('ls_token');
    const method = (options.method || 'GET').toUpperCase();
    const canDedupe = method === 'GET' && !options.signal && !options.headers;
    const cacheKey = `${token || 'anon'}:${endpoint}`;

    if (canDedupe) {
      const existing = inFlightGets.get(cacheKey);
      if (existing) {
        return existing as Promise<T>;
      }
    }

    const execute = async (): Promise<T> => {
      const syncableOffline = isOfflineSyncableMutation(method, endpoint, options.body);
      const parsedBodyForQueue = syncableOffline ? parseRawBodyForQueue(options.body) : undefined;

      // Fast-path offline mutation queueing without waiting for a failed socket
      if (syncableOffline && typeof navigator !== 'undefined' && !navigator.onLine) {
        const domain = resolveMutationDomain(endpoint)!;
        const { optimisticResponse } = await enqueueOfflineMutation({
          method: method as 'POST' | 'PUT' | 'PATCH' | 'DELETE',
          endpoint,
          body: parsedBodyForQueue,
          domain
        });
        return optimisticResponse as T;
      }

      const headers = new Headers(options.headers || {});
      if (token && !headers.has('Authorization')) {
        headers.set('Authorization', `Bearer ${token}`);
      }
      if (!headers.has('Content-Type') && !(options.body instanceof FormData) && options.body !== undefined) {
        headers.set('Content-Type', 'application/json');
      }

      // Attach cached ETag for conditional GET revalidation
      const etagEntry = method === 'GET' ? etagCache.get(cacheKey) : undefined;
      if (etagEntry && !headers.has('If-None-Match')) {
        headers.set('If-None-Match', etagEntry.etag);
      }

      let response: Response;
      try {
        response = await fetch(endpoint, {
          ...options,
          headers
        });
      } catch (err) {
        if (syncableOffline && isNetworkFailure(err)) {
          const domain = resolveMutationDomain(endpoint)!;
          const { optimisticResponse } = await enqueueOfflineMutation({
            method: method as 'POST' | 'PUT' | 'PATCH' | 'DELETE',
            endpoint,
            body: parsedBodyForQueue,
            domain
          });
          return optimisticResponse as T;
        }
        throw err;
      }

      // 304 Not Modified -> return cached parsed payload instantly
      if (response.status === 304 && etagEntry) {
        return etagEntry.data as T;
      }

      if (response.status === 402) {
        const errorData = (await parseResponsePayload(response)) || {};
        window.dispatchEvent(new CustomEvent('lifesolver:upgrade_required', { detail: errorData }));
        throw new UpgradeRequiredError(errorData);
      }

      if (response.status === 401 && !endpoint.includes('/api/auth/login')) {
        if (token) {
          localStorage.removeItem('ls_token');
          window.dispatchEvent(new CustomEvent('lifesolver:unauthorized'));
        }
      }

      const data = await parseResponsePayload(response);
      if (!response.ok || (data && data.ok === false)) {
        const message =
          data?.message ||
          (response.status >= 500
            ? 'Unable to connect to the server. Please make sure the backend service is running and try again.'
            : `Request failed with status ${response.status}`);
        throw new Error(message);
      }

      const resolved = (data?.data !== undefined ? data.data : data) as T;

      if (method === 'GET') {
        const resEtag = response.headers.get('ETag');
        if (resEtag) {
          storeEtagEntry(cacheKey, resEtag, resolved);
        }
      } else {
        // Invalidate local ETag entries and notify sibling tabs for the mutated domain
        const domain = resolveMutationDomain(endpoint);
        if (domain) {
          for (const k of etagCache.keys()) {
            if (k.includes(`/api/${domain}`)) {
              etagCache.delete(k);
            }
          }
          broadcastCrossTab({ type: 'QUERY_INVALIDATE', domains: [domain] });
        }
      }

      return resolved;
    };

    if (!canDedupe) {
      return execute();
    }

    const promise = execute().finally(() => {
      inFlightGets.delete(cacheKey);
    });
    inFlightGets.set(cacheKey, promise);
    return promise;
  },

  get<T>(endpoint: string, options?: RequestInit): Promise<T> {
    return this.request<T>(endpoint, { ...options, method: 'GET' });
  },

  post<T>(endpoint: string, body?: any, options?: RequestInit): Promise<T> {
    return this.request<T>(endpoint, {
      ...options,
      method: 'POST',
      body: body instanceof FormData ? body : JSON.stringify(body)
    });
  },

  put<T>(endpoint: string, body?: any, options?: RequestInit): Promise<T> {
    return this.request<T>(endpoint, {
      ...options,
      method: 'PUT',
      body: body instanceof FormData ? body : JSON.stringify(body)
    });
  },

  patch<T>(endpoint: string, body?: any, options?: RequestInit): Promise<T> {
    return this.request<T>(endpoint, {
      ...options,
      method: 'PATCH',
      body: body instanceof FormData ? body : JSON.stringify(body)
    });
  },

  delete<T>(endpoint: string, options?: RequestInit): Promise<T> {
    return this.request<T>(endpoint, { ...options, method: 'DELETE' });
  }
};
