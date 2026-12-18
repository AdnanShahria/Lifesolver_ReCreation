import { QueryClient } from '@tanstack/react-query';
import { subscribeCrossTab } from './offline/crossTabSync';

export const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      networkMode: 'offlineFirst',
      staleTime: 1000 * 60 * 5, // 5 minutes
      gcTime: 1000 * 60 * 60 * 24 * 30, // 30 days (persisted in IndexedDB)
      retry: (failureCount, error: any) => {
        if (typeof navigator !== 'undefined' && !navigator.onLine) return false;
        if (error?.name === 'UpgradeRequiredError') return false;
        return failureCount < 1;
      },
      refetchOnWindowFocus: false,
      refetchOnReconnect: true
    },
    mutations: {
      networkMode: 'always'
    }
  }
});

function invalidateDomains(domains: string[]) {
  for (const domain of domains) {
    if (domain === 'planner') {
      queryClient.invalidateQueries({ queryKey: ['planner'] });
    } else if (domain === 'mind') {
      queryClient.invalidateQueries({ queryKey: ['mind'] });
    } else if (domain === 'finance') {
      queryClient.invalidateQueries({ queryKey: ['finance'] });
    }
  }
}

if (typeof window !== 'undefined') {
  window.addEventListener('lifesolver:sync_flushed', (event: Event) => {
    const custom = event as CustomEvent<{ domains?: string[] }>;
    if (Array.isArray(custom.detail?.domains)) {
      invalidateDomains(custom.detail.domains);
    }
  });

  subscribeCrossTab((msg) => {
    if (msg.type === 'QUERY_INVALIDATE' && Array.isArray(msg.domains)) {
      invalidateDomains(msg.domains);
    }
  });
}
