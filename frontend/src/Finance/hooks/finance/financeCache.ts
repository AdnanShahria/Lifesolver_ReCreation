import { useQuery, useQueryClient } from '@tanstack/react-query';
import { api } from '../../../_core/api';
import type {
  AccountsResponse,
  BillsResponse,
  BudgetsResponse,
  LedgerResponse,
  LoansResponse,
  SavingsResponse,
  TransfersResponse,
  FinancialAccount,
  Transaction,
  Budget,
  SavingsPot,
  Bill,
  Loan,
  FinanceAnalyticsResponse,
} from '../../types';
import type { LedgerFilters } from './useLedgerAndTransactions';


export const FINANCE_STALE_TIME = 1000 * 60 * 2; // 2 minutes (mutations invalidate affected keys)

// ── User-Scoped LocalStorage Cache Helpers for Instant Optimistic UI ──
const FINANCE_CACHE_PREFIX = 'lifesolver_finance_cache_v2_';

function getActiveFinanceCacheUserId(): string | null {
  if (typeof window === 'undefined') return null;
  try {
    const ownerId = window.localStorage.getItem('ls_cache_owner_id');
    if (ownerId && ownerId.trim().length > 0) return ownerId.trim();
    const rawUser = window.localStorage.getItem('ls_user');
    if (rawUser) {
      const parsed = JSON.parse(rawUser) as { id?: string };
      if (parsed?.id && typeof parsed.id === 'string' && parsed.id.trim().length > 0) {
        return parsed.id.trim();
      }
    }
  } catch {
    // Ignore storage access errors
  }
  return null;
}

function getScopedFinanceCacheKey(key: string): string | null {
  const uid = getActiveFinanceCacheUserId();
  if (!uid) return null;
  return `${FINANCE_CACHE_PREFIX}${uid}_${key}`;
}

export function readFinanceCache<T>(key: string): T | undefined {
  if (typeof window === 'undefined') return undefined;
  const scopedKey = getScopedFinanceCacheKey(key);
  if (!scopedKey) return undefined;
  try {
    const raw = window.localStorage.getItem(scopedKey);
    if (!raw) return undefined;
    return JSON.parse(raw) as T;
  } catch {
    return undefined;
  }
}

export function writeFinanceCache<T>(key: string, value: T): void {
  if (typeof window === 'undefined') return;
  const scopedKey = getScopedFinanceCacheKey(key);
  if (!scopedKey) return;
  try {
    window.localStorage.setItem(scopedKey, JSON.stringify(value));
  } catch {
    // Ignore storage quota / restricted environment errors
  }
}

export function makeTempId(prefix: string): string {
  return `temp_${prefix}_${Date.now()}_${Math.random().toString(36).slice(2, 7)}`;
}

export interface QueryOptions {
  enabled?: boolean;
}

export interface FinanceBootstrapResponse {
  accounts: AccountsResponse;
  ledger: LedgerResponse;
  budgets: BudgetsResponse;
  savings: SavingsResponse;
  analytics: FinanceAnalyticsResponse;
  bills?: BillsResponse;
  loans?: LoansResponse;
  transfers?: TransfersResponse;
  counts: {
    overdueBillsCount: number;
    activeLoansCount: number;
  };
}

export function normalizeLedgerFilters(filters?: LedgerFilters): LedgerFilters | undefined {
  if (!filters) return undefined;
  const normalized: LedgerFilters = {};
  if (filters.accountId) normalized.accountId = filters.accountId;
  if (filters.isSpecial !== undefined) normalized.isSpecial = filters.isSpecial;
  if (filters.type) normalized.type = filters.type;
  if (filters.category) normalized.category = filters.category;
  if (filters.limit) normalized.limit = filters.limit;
  if (filters.cursor) normalized.cursor = filters.cursor;
  return Object.keys(normalized).length > 0 ? normalized : undefined;
}

export function useFinanceBootstrap(initialLedgerFilters?: LedgerFilters) {
  const queryClient = useQueryClient();
  const normalizedFilters = normalizeLedgerFilters(initialLedgerFilters);

  return useQuery({
    queryKey: ['finance', 'bootstrap'],
    queryFn: async () => {
      const params = new URLSearchParams();
      if (normalizedFilters?.isSpecial !== undefined) {
        params.set('isSpecial', String(normalizedFilters.isSpecial));
      }
      if (normalizedFilters?.accountId) {
        params.set('accountId', normalizedFilters.accountId);
      }
      const qs = params.toString();
      const data = await api.get<FinanceBootstrapResponse>(`/api/finance/bootstrap${qs ? `?${qs}` : ''}`);

      // Hydrate individual React Query caches so child components read locally without extra HTTP calls
      if (data?.accounts) {
        queryClient.setQueryData(['finance', 'accounts'], data.accounts);
      }
      if (data?.ledger) {
        queryClient.setQueryData(['finance', 'ledger', normalizedFilters], data.ledger);
      }
      if (data?.budgets) {
        queryClient.setQueryData(['finance', 'budgets'], data.budgets);
      }
      if (data?.savings) {
        queryClient.setQueryData(['finance', 'savings'], data.savings);
      }
      if (data?.analytics) {
        queryClient.setQueryData(['finance', 'analytics'], data.analytics);
      }
      if (data?.bills) {
        queryClient.setQueryData(['finance', 'bills'], data.bills);
      }
      if (data?.loans) {
        queryClient.setQueryData(['finance', 'loans'], data.loans);
      }
      if (data?.transfers) {
        queryClient.setQueryData(['finance', 'transfers', undefined], data.transfers);
      }

      return data;
    },
    staleTime: FINANCE_STALE_TIME
  });
}


export function invalidateFinanceKeys(
  queryClient: ReturnType<typeof useQueryClient>,
  keys: Array<readonly string[]>
) {
  for (const queryKey of keys) {
    queryClient.invalidateQueries({ queryKey });
  }
  queryClient.invalidateQueries({ queryKey: ['finance', 'bootstrap'], refetchType: 'none' });
}
