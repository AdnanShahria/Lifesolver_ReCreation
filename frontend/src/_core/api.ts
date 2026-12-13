/**
 * Global API Client with Bearer token injection & 402 interceptor
 */
export class UpgradeRequiredError extends Error {
  constructor(public details: any) {
    super('Upgrade required to access this feature');
    this.name = 'UpgradeRequiredError';
  }
}

const inFlightGets = new Map<string, Promise<unknown>>();

async function parseResponsePayload(response: Response): Promise<any> {
  const text = await response.text();
  if (!text) return null;
  try {
    return JSON.parse(text);
  } catch {
    return { message: text };
  }
}

export const api = {
  async request<T>(endpoint: string, options: RequestInit = {}): Promise<T> {
    const token = localStorage.getItem('ls_token');
    const method = (options.method || 'GET').toUpperCase();
    const canDedupe = method === 'GET' && !options.signal && !options.headers;
    const dedupeKey = canDedupe ? `${token || 'anon'}:${endpoint}` : '';

    if (canDedupe) {
      const existing = inFlightGets.get(dedupeKey);
      if (existing) {
        return existing as Promise<T>;
      }
    }

    const execute = async (): Promise<T> => {
      const headers = new Headers(options.headers || {});

      if (token && !headers.has('Authorization')) {
        headers.set('Authorization', `Bearer ${token}`);
      }
      if (!headers.has('Content-Type') && !(options.body instanceof FormData) && options.body !== undefined) {
        headers.set('Content-Type', 'application/json');
      }

      const response = await fetch(endpoint, {
        ...options,
        headers
      });

      if (response.status === 402) {
        const errorData = await parseResponsePayload(response) || {};
        window.dispatchEvent(new CustomEvent('lifesolver:upgrade_required', { detail: errorData }));
        throw new UpgradeRequiredError(errorData);
      }

      if (response.status === 401 && !endpoint.includes('/api/auth/login')) {
        // Only trigger session termination if an existing token was rejected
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

      return (data?.data !== undefined ? data.data : data) as T;
    };

    if (!canDedupe) {
      return execute();
    }

    const promise = execute().finally(() => {
      inFlightGets.delete(dedupeKey);
    });
    inFlightGets.set(dedupeKey, promise);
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
