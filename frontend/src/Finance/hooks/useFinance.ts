import { useCallback, useEffect, useState } from 'react';
import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { api } from '../../_core/api';
import type {
  Transaction,
  LedgerResponse,
  BudgetsResponse,
  SavingsResponse,
  BillsResponse,
  LoansResponse,
  FinanceAnalyticsResponse,
  Budget,
  SavingsPot,
  Bill,
  Loan,
  FinancialAccount,
  AccountTransfer,
  CreateAccountInput,
  UpdateAccountInput,
  AdjustBalanceInput,
  TransferInput,
  AccountsResponse,
  TransfersResponse
} from '../types';

// ── Currency Formatter ────────────────────────────────────────────
export function formatCurrency(amount: number, currency?: string): string {
  const resolvedCurrency = currency || getStoredFinanceCurrency();
  const numeric = typeof amount === 'number' && !isNaN(amount) ? amount : 0;
  
  if (resolvedCurrency === 'BDT') {
    return `৳${numeric.toLocaleString('en-US', { minimumFractionDigits: 0, maximumFractionDigits: 2 })}`;
  }
  if (resolvedCurrency === 'EUR') {
    return `€${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
  }
  if (resolvedCurrency === 'INR') {
    return `₹${numeric.toLocaleString('en-US', { minimumFractionDigits: 0, maximumFractionDigits: 2 })}`;
  }
  if (resolvedCurrency === 'GBP') {
    return `£${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
  }
  if (resolvedCurrency === 'CAD') {
    return `CA$${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
  }
  if (resolvedCurrency === 'AUD') {
    return `A$${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
  }
  if (resolvedCurrency === 'JPY') {
    return `¥${numeric.toLocaleString('en-US', { minimumFractionDigits: 0, maximumFractionDigits: 0 })}`;
  }
  if (resolvedCurrency === 'BTC') {
    return `₿${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 8 })}`;
  }
  if (resolvedCurrency === 'ETH') {
    return `Ξ${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 6 })}`;
  }

  return `$${numeric.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;
}

// ── Persisted Finance Currency Preference ─────────────────────────
export type FinanceCurrency = 'BDT' | 'USD' | 'EUR' | 'INR' | 'GBP';

export const FINANCE_CURRENCY_STORAGE_KEY = 'lifesolver_finance_currency';

const FINANCE_CURRENCY_EVENT = 'lifesolver:currency-change';
const VALID_FINANCE_CURRENCIES: readonly FinanceCurrency[] = ['BDT', 'USD', 'EUR', 'INR', 'GBP'];

function isValidFinanceCurrency(value: unknown): value is FinanceCurrency {
  return typeof value === 'string' && (VALID_FINANCE_CURRENCIES as readonly string[]).includes(value);
}

export function getStoredFinanceCurrency(): FinanceCurrency {
  if (typeof window === 'undefined') return 'BDT';
  try {
    const saved = window.localStorage.getItem(FINANCE_CURRENCY_STORAGE_KEY);
    if (isValidFinanceCurrency(saved)) {
      return saved;
    }
  } catch {
    // Ignore storage access errors in restricted environments
  }
  return 'BDT';
}

export function setStoredFinanceCurrency(curr: FinanceCurrency): void {
  if (typeof window === 'undefined') return;
  try {
    window.localStorage.setItem(FINANCE_CURRENCY_STORAGE_KEY, curr);
  } catch {
    // Ignore storage access errors in restricted environments
  }
  window.dispatchEvent(new CustomEvent<FinanceCurrency>(FINANCE_CURRENCY_EVENT, { detail: curr }));
}

export function useFinanceCurrency(): [FinanceCurrency, (curr: FinanceCurrency) => void] {
  const [currency, setCurrencyState] = useState<FinanceCurrency>(() => getStoredFinanceCurrency());

  useEffect(() => {
    if (typeof window === 'undefined') return;

    const handleCurrencyChange = (event: Event) => {
      const customEvent = event as CustomEvent<FinanceCurrency>;
      if (isValidFinanceCurrency(customEvent.detail)) {
        setCurrencyState(customEvent.detail);
      } else {
        setCurrencyState(getStoredFinanceCurrency());
      }
    };

    const handleStorage = (event: StorageEvent) => {
      if (event.key === FINANCE_CURRENCY_STORAGE_KEY) {
        setCurrencyState(getStoredFinanceCurrency());
      }
    };

    window.addEventListener(FINANCE_CURRENCY_EVENT, handleCurrencyChange);
    window.addEventListener('storage', handleStorage);
    return () => {
      window.removeEventListener(FINANCE_CURRENCY_EVENT, handleCurrencyChange);
      window.removeEventListener('storage', handleStorage);
    };
  }, []);

  const updateCurrency = useCallback((curr: FinanceCurrency) => {
    setCurrencyState(curr);
    setStoredFinanceCurrency(curr);
  }, []);

  return [currency, updateCurrency];
}

// ── Financial Accounts Queries & Mutations ────────────────────────

export const DEFAULT_ACCOUNTS: FinancialAccount[] = [
  { id: 'acc_bkash', userId: '', name: 'bKash Personal', type: 'mobile_wallet', subtype: 'bkash', currency: 'BDT', currentBalance: 42500, initialBalance: 12500, color: '#ec4899', icon: 'Smartphone', isActive: 1, excludeFromNetWorth: 0, createdAt: '' },
  { id: 'acc_nagad', userId: '', name: 'Nagad Wallet', type: 'mobile_wallet', subtype: 'nagad', currency: 'BDT', currentBalance: 18500, initialBalance: 18500, color: '#f97316', icon: 'Smartphone', isActive: 1, excludeFromNetWorth: 0, createdAt: '' },
  { id: 'acc_paypal', userId: '', name: 'PayPal USD', type: 'online_wallet', subtype: 'paypal', currency: 'USD', currentBalance: 1420, initialBalance: 1420, color: '#0a84ff', icon: 'Globe', isActive: 1, excludeFromNetWorth: 0, createdAt: '' },
  { id: 'acc_chase', userId: '', name: 'Chase Checking', type: 'bank', subtype: 'bank', currency: 'USD', currentBalance: 3420.5, initialBalance: 3200, color: '#3b82f6', icon: 'Building2', isActive: 1, excludeFromNetWorth: 0, createdAt: '' },
  { id: 'acc_cash', userId: '', name: 'Cash Vault', type: 'cash', subtype: 'cash', currency: 'BDT', currentBalance: 12000, initialBalance: 650, color: '#10b981', icon: 'Banknote', isActive: 1, excludeFromNetWorth: 0, createdAt: '' },
  { id: 'acc_crypto', userId: '', name: 'Binance Crypto', type: 'crypto', subtype: 'crypto', currency: 'BTC', currentBalance: 0.24, initialBalance: 0.24, color: '#8b5cf6', icon: 'Coins', isActive: 1, excludeFromNetWorth: 0, createdAt: '' }
];

export const FINANCE_STALE_TIME = 1000 * 60 * 2; // 2 minutes (mutations invalidate affected keys)

// ── LocalStorage Cache Helpers for Instant Optimistic UI ──────────
const FINANCE_CACHE_PREFIX = 'lifesolver_finance_cache_v1_';

function readFinanceCache<T>(key: string): T | undefined {
  if (typeof window === 'undefined') return undefined;
  try {
    const raw = window.localStorage.getItem(`${FINANCE_CACHE_PREFIX}${key}`);
    if (!raw) return undefined;
    return JSON.parse(raw) as T;
  } catch {
    return undefined;
  }
}

function writeFinanceCache<T>(key: string, value: T): void {
  if (typeof window === 'undefined') return;
  try {
    window.localStorage.setItem(`${FINANCE_CACHE_PREFIX}${key}`, JSON.stringify(value));
  } catch {
    // Ignore storage quota / restricted environment errors
  }
}

function makeTempId(prefix: string): string {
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

export function useAccounts(options?: QueryOptions) {
  return useQuery({
    queryKey: ['finance', 'accounts'],
    initialData: () => readFinanceCache<AccountsResponse>('accounts'),
    queryFn: async () => {
      try {
        const res = await api.get<AccountsResponse>('/api/finance/accounts');
        if (res?.accounts && res.accounts.length > 0) {
          writeFinanceCache('accounts', res);
          return res;
        }
      } catch {
        // Fallback gracefully
      }
      const fallback = { accounts: DEFAULT_ACCOUNTS };
      writeFinanceCache('accounts', fallback);
      return fallback;
    },
    enabled: options?.enabled ?? true,
    staleTime: FINANCE_STALE_TIME
  });
}

function invalidateFinanceKeys(
  queryClient: ReturnType<typeof useQueryClient>,
  keys: Array<readonly string[]>
) {
  for (const queryKey of keys) {
    queryClient.invalidateQueries({ queryKey });
  }
  queryClient.invalidateQueries({ queryKey: ['finance', 'bootstrap'], refetchType: 'none' });
}

export function useCreateAccount() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (data: CreateAccountInput) =>
      api.post<{ account: FinancialAccount; message: string }>('/api/finance/accounts', data),
    onMutate: async (newAccount) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'accounts'] });
      const previous = queryClient.getQueryData<AccountsResponse>(['finance', 'accounts']);
      const tempId = makeTempId('acc');
      const optimisticAccount: FinancialAccount = {
        id: tempId,
        userId: '',
        name: newAccount.name,
        type: newAccount.type,
        subtype: newAccount.subtype ?? null,
        currency: newAccount.currency ?? getStoredFinanceCurrency(),
        currentBalance: newAccount.initialBalance ?? 0,
        initialBalance: newAccount.initialBalance ?? 0,
        color: newAccount.color ?? '#3b82f6',
        icon: newAccount.icon ?? 'Wallet',
        isActive: 1,
        excludeFromNetWorth: newAccount.excludeFromNetWorth ? 1 : 0,
        createdAt: new Date().toISOString()
      };
      const next: AccountsResponse = {
        accounts: [...(previous?.accounts ?? []), optimisticAccount]
      };
      queryClient.setQueryData(['finance', 'accounts'], next);
      writeFinanceCache('accounts', next);
      return { previous, tempId };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'accounts'], context.previous);
        writeFinanceCache('accounts', context.previous);
      }
    },
    onSuccess: (res, _vars, context) => {
      if (res?.account && context?.tempId) {
        const current = queryClient.getQueryData<AccountsResponse>(['finance', 'accounts']);
        if (current) {
          const updated: AccountsResponse = {
            accounts: current.accounts.map((a) => (a.id === context.tempId ? res.account : a))
          };
          queryClient.setQueryData(['finance', 'accounts'], updated);
          writeFinanceCache('accounts', updated);
        }
      }
      invalidateFinanceKeys(queryClient, [
        ['finance', 'accounts'],
        ['finance', 'ledger'],
        ['finance', 'analytics']
      ]);
    }
  });
}

export function useUpdateAccount() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({
      id,
      ...data
    }: { id: string } & UpdateAccountInput) =>
      api.put<{ account: FinancialAccount; message: string }>(`/api/finance/accounts/${id}`, data),
    onMutate: async ({ id, ...data }) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'accounts'] });
      const previous = queryClient.getQueryData<AccountsResponse>(['finance', 'accounts']);
      if (previous) {
        const next: AccountsResponse = {
          accounts: previous.accounts.map((a) =>
            a.id === id
              ? {
                  ...a,
                  ...data,
                  excludeFromNetWorth:
                    data.excludeFromNetWorth !== undefined
                      ? data.excludeFromNetWorth
                        ? 1
                        : 0
                      : a.excludeFromNetWorth
                }
              : a
          )
        };
        queryClient.setQueryData(['finance', 'accounts'], next);
        writeFinanceCache('accounts', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'accounts'], context.previous);
        writeFinanceCache('accounts', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [
        ['finance', 'accounts'],
        ['finance', 'ledger'],
        ['finance', 'analytics']
      ]);
    }
  });
}

export function useDeleteAccount() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) =>
      api.delete<{ message: string }>(`/api/finance/accounts/${id}`),
    onMutate: async (id) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'accounts'] });
      const previous = queryClient.getQueryData<AccountsResponse>(['finance', 'accounts']);
      if (previous) {
        const next: AccountsResponse = {
          accounts: previous.accounts.filter((a) => a.id !== id)
        };
        queryClient.setQueryData(['finance', 'accounts'], next);
        writeFinanceCache('accounts', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'accounts'], context.previous);
        writeFinanceCache('accounts', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [
        ['finance', 'accounts'],
        ['finance', 'ledger'],
        ['finance', 'analytics']
      ]);
    }
  });
}

export function useAdjustAccountBalance() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (data: AdjustBalanceInput) =>
      api.post<{ account: FinancialAccount; message: string }>(
        `/api/finance/accounts/${data.accountId}/adjust`,
        data
      ),
    onMutate: async (data) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'accounts'] });
      const previous = queryClient.getQueryData<AccountsResponse>(['finance', 'accounts']);
      if (previous) {
        const next: AccountsResponse = {
          accounts: previous.accounts.map((a) =>
            a.id === data.accountId ? { ...a, currentBalance: data.newBalance } : a
          )
        };
        queryClient.setQueryData(['finance', 'accounts'], next);
        writeFinanceCache('accounts', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'accounts'], context.previous);
        writeFinanceCache('accounts', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [
        ['finance', 'accounts'],
        ['finance', 'ledger'],
        ['finance', 'analytics']
      ]);
    }
  });
}

// ── Account Transfers Queries & Mutations ─────────────────────────

export interface TransferFilters {
  fromAccountId?: string;
  toAccountId?: string;
  limit?: number;
}

export function useTransfers(filters?: TransferFilters, options?: QueryOptions) {
  const queryParams = new URLSearchParams();
  if (filters?.fromAccountId) queryParams.set('fromAccountId', filters.fromAccountId);
  if (filters?.toAccountId) queryParams.set('toAccountId', filters.toAccountId);
  if (filters?.limit) queryParams.set('limit', String(filters.limit));

  const qs = queryParams.toString();
  const endpoint = `/api/finance/transfers${qs ? `?${qs}` : ''}`;

  return useQuery({
    queryKey: ['finance', 'transfers', filters],
    queryFn: () => api.get<TransfersResponse>(endpoint),
    enabled: options?.enabled ?? true,
    staleTime: FINANCE_STALE_TIME
  });
}

export function useCreateTransfer() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (data: TransferInput) =>
      api.post<{ transfer: AccountTransfer; message: string }>('/api/finance/transfers', data),
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [
        ['finance', 'accounts'],
        ['finance', 'transfers'],
        ['finance', 'ledger'],
        ['finance', 'analytics']
      ]);
    }
  });
}

export function useDeleteTransfer() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) =>
      api.delete<{ message: string }>(`/api/finance/transfers/${id}`),
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [
        ['finance', 'accounts'],
        ['finance', 'transfers'],
        ['finance', 'ledger'],
        ['finance', 'analytics']
      ]);
    }
  });
}

// ── Ledger Queries & Mutations ────────────────────────────────────

export interface LedgerFilters {
  accountId?: string;
  isSpecial?: number | 'all';
  type?: 'income' | 'expense';
  category?: string;
  limit?: number;
  cursor?: string;
}

export function useLedger(filters?: LedgerFilters, options?: QueryOptions) {
  const normalizedFilters = normalizeLedgerFilters(filters);
  const queryParams = new URLSearchParams();
  if (normalizedFilters?.accountId) queryParams.set('accountId', normalizedFilters.accountId);
  if (normalizedFilters?.isSpecial !== undefined) queryParams.set('isSpecial', String(normalizedFilters.isSpecial));
  if (normalizedFilters?.type) queryParams.set('type', normalizedFilters.type);
  if (normalizedFilters?.category) queryParams.set('category', normalizedFilters.category);
  if (normalizedFilters?.limit) queryParams.set('limit', String(normalizedFilters.limit));
  if (normalizedFilters?.cursor) queryParams.set('cursor', normalizedFilters.cursor);

  const qs = queryParams.toString();
  const endpoint = `/api/finance/ledger${qs ? `?${qs}` : ''}`;
  const cacheKey = `ledger_${qs || 'all'}`;

  return useQuery({
    queryKey: ['finance', 'ledger', normalizedFilters],
    initialData: () => readFinanceCache<LedgerResponse>(cacheKey),
    queryFn: async () => {
      const res = await api.get<LedgerResponse>(endpoint);
      writeFinanceCache(cacheKey, res);
      return res;
    },
    enabled: options?.enabled ?? true,
    staleTime: FINANCE_STALE_TIME
  });
}

// Alias for flexibility across components
export const useTransactions = useLedger;

function invalidateTransactionDependents(queryClient: ReturnType<typeof useQueryClient>) {
  invalidateFinanceKeys(queryClient, [
    ['finance', 'accounts'],
    ['finance', 'ledger'],
    ['finance', 'budgets'],
    ['finance', 'analytics']
  ]);
}

export function useCreateTransaction() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (data: {
      type: 'income' | 'expense';
      amount: number;
      category: string;
      description?: string;
      date?: string;
      isSpecial?: number;
      budgetId?: string | null;
      accountId?: string | null;
      accountName?: string | null;
      accountColor?: string | null;
      payee?: string | null;
      tags?: string[];
    }) => api.post<{ transaction: Transaction; message: string }>('/api/finance/transactions', data),
    onMutate: async (newTx) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'ledger'] });
      const previousQueries = queryClient.getQueriesData<LedgerResponse>({ queryKey: ['finance', 'ledger'] });
      const tempId = makeTempId('tx');
      const optimisticTx = {
        id: tempId,
        userId: '',
        type: newTx.type,
        amount: newTx.amount,
        category: newTx.category,
        description: newTx.description ?? '',
        date: newTx.date ?? new Date().toISOString().slice(0, 10),
        isSpecial: newTx.isSpecial ?? 0,
        budgetId: newTx.budgetId ?? null,
        accountId: newTx.accountId ?? null,
        accountName: newTx.accountName ?? null,
        accountColor: newTx.accountColor ?? null,
        payee: newTx.payee ?? null,
        tags: newTx.tags ?? [],
        createdAt: new Date().toISOString()
      } as unknown as Transaction;

      queryClient.setQueriesData<LedgerResponse>({ queryKey: ['finance', 'ledger'] }, (old) => {
        if (!old) return old;
        const next: LedgerResponse = {
          ...old,
          transactions: [optimisticTx, ...(old.transactions ?? [])]
        };
        return next;
      });

      const cachedAll = readFinanceCache<LedgerResponse>('ledger_all');
      if (cachedAll) {
        writeFinanceCache('ledger_all', {
          ...cachedAll,
          transactions: [optimisticTx, ...(cachedAll.transactions ?? [])]
        });
      }

      return { previousQueries, tempId };
    },
    onError: (_err, _vars, context) => {
      if (context?.previousQueries) {
        for (const [key, data] of context.previousQueries) {
          queryClient.setQueryData(key, data);
        }
      }
    },
    onSuccess: (res, _vars, context) => {
      if (res?.transaction && context?.tempId) {
        queryClient.setQueriesData<LedgerResponse>({ queryKey: ['finance', 'ledger'] }, (old) => {
          if (!old) return old;
          return {
            ...old,
            transactions: old.transactions.map((t) => (t.id === context.tempId ? res.transaction : t))
          };
        });
      }
      invalidateTransactionDependents(queryClient);
    }
  });
}

export function useUpdateTransaction() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({
      id,
      ...data
    }: {
      id: string;
      type?: 'income' | 'expense';
      amount?: number;
      category?: string;
      description?: string;
      date?: string;
      isSpecial?: number;
      budgetId?: string | null;
      accountId?: string | null;
      accountName?: string | null;
      accountColor?: string | null;
      payee?: string | null;
      tags?: string[];
    }) => api.put<{ transaction: Transaction; message: string }>(`/api/finance/transactions/${id}`, data),
    onMutate: async ({ id, ...data }) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'ledger'] });
      const previousQueries = queryClient.getQueriesData<LedgerResponse>({ queryKey: ['finance', 'ledger'] });
      queryClient.setQueriesData<LedgerResponse>({ queryKey: ['finance', 'ledger'] }, (old) => {
        if (!old) return old;
        return {
          ...old,
          transactions: old.transactions.map((t) => (t.id === id ? ({ ...t, ...data } as Transaction) : t))
        };
      });
      return { previousQueries };
    },
    onError: (_err, _vars, context) => {
      if (context?.previousQueries) {
        for (const [key, data] of context.previousQueries) {
          queryClient.setQueryData(key, data);
        }
      }
    },
    onSuccess: () => {
      invalidateTransactionDependents(queryClient);
    }
  });
}

export function useDeleteTransaction() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.delete<{ message: string }>(`/api/finance/transactions/${id}`),
    onMutate: async (id) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'ledger'] });
      const previousQueries = queryClient.getQueriesData<LedgerResponse>({ queryKey: ['finance', 'ledger'] });
      queryClient.setQueriesData<LedgerResponse>({ queryKey: ['finance', 'ledger'] }, (old) => {
        if (!old) return old;
        return {
          ...old,
          transactions: old.transactions.filter((t) => t.id !== id)
        };
      });
      return { previousQueries };
    },
    onError: (_err, _vars, context) => {
      if (context?.previousQueries) {
        for (const [key, data] of context.previousQueries) {
          queryClient.setQueryData(key, data);
        }
      }
    },
    onSuccess: () => {
      invalidateTransactionDependents(queryClient);
    }
  });
}

export function useRenameCategory() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (data: { oldName: string; newName: string }) =>
      api.post<{ message: string; oldName: string; newName: string }>(
        '/api/finance/categories/rename',
        data
      ),
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [
        ['finance', 'ledger'],
        ['finance', 'budgets'],
        ['finance', 'bills'],
        ['finance', 'analytics']
      ]);
    }
  });
}

// ── Budgets Queries & Mutations ───────────────────────────────────

export function useBudgets(options?: QueryOptions) {
  return useQuery({
    queryKey: ['finance', 'budgets'],
    initialData: () => readFinanceCache<BudgetsResponse>('budgets'),
    queryFn: async () => {
      const res = await api.get<BudgetsResponse>('/api/finance/budgets');
      writeFinanceCache('budgets', res);
      return res;
    },
    enabled: options?.enabled ?? true,
    staleTime: FINANCE_STALE_TIME
  });
}

export function useCreateBudget() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (data: {
      name: string;
      targetAmount: number;
      category: string;
      period?: 'weekly' | 'monthly' | 'yearly';
      startDate?: string;
      endDate?: string | null;
      durationDays?: number;
      warningThreshold?: number;
      rollover?: boolean | number;
      notes?: string | null;
      isSpecial?: number;
    }) => api.post<{ budget: Budget; message: string }>('/api/finance/budgets', data),
    onMutate: async (newBudget) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'budgets'] });
      const previous = queryClient.getQueryData<BudgetsResponse>(['finance', 'budgets']);
      const tempId = makeTempId('budget');
      const optimisticBudget = {
        id: tempId,
        userId: '',
        name: newBudget.name,
        targetAmount: newBudget.targetAmount,
        spentAmount: 0,
        category: newBudget.category,
        period: newBudget.period ?? 'monthly',
        startDate: newBudget.startDate ?? new Date().toISOString().slice(0, 10),
        endDate: newBudget.endDate ?? null,
        durationDays: newBudget.durationDays ?? 30,
        warningThreshold: newBudget.warningThreshold ?? 80,
        rollover: typeof newBudget.rollover === 'boolean' ? (newBudget.rollover ? 1 : 0) : (newBudget.rollover ?? 0),
        notes: newBudget.notes ?? null,
        isSpecial: newBudget.isSpecial ?? 0,
        createdAt: new Date().toISOString()
      } as unknown as Budget;
      const next: BudgetsResponse = {
        ...(previous ?? ({ overview: { totalBudgeted: 0, totalSpent: 0, remaining: 0, activeCount: 0 } } as unknown as BudgetsResponse)),
        budgets: [optimisticBudget, ...(previous?.budgets ?? [])]
      };
      queryClient.setQueryData(['finance', 'budgets'], next);
      writeFinanceCache('budgets', next);
      return { previous, tempId };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'budgets'], context.previous);
        writeFinanceCache('budgets', context.previous);
      }
    },
    onSuccess: (res, _vars, context) => {
      if (res?.budget && context?.tempId) {
        const current = queryClient.getQueryData<BudgetsResponse>(['finance', 'budgets']);
        if (current) {
          const updated: BudgetsResponse = {
            ...current,
            budgets: current.budgets.map((b) => (b.id === context.tempId ? res.budget : b))
          };
          queryClient.setQueryData(['finance', 'budgets'], updated);
          writeFinanceCache('budgets', updated);
        }
      }
      invalidateFinanceKeys(queryClient, [['finance', 'budgets']]);
    }
  });
}

export function useUpdateBudget() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({
      id,
      ...data
    }: {
      id: string;
      name?: string;
      targetAmount?: number;
      category?: string;
      period?: 'weekly' | 'monthly' | 'yearly';
      startDate?: string;
      endDate?: string | null;
      durationDays?: number;
      warningThreshold?: number;
      rollover?: boolean | number;
      notes?: string | null;
      isSpecial?: number;
    }) => api.put<{ budget: Budget; message: string }>(`/api/finance/budgets/${id}`, data),
    onMutate: async ({ id, ...data }) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'budgets'] });
      const previous = queryClient.getQueryData<BudgetsResponse>(['finance', 'budgets']);
      if (previous) {
        const next: BudgetsResponse = {
          ...previous,
          budgets: previous.budgets.map((b) => (b.id === id ? ({ ...b, ...data } as Budget) : b))
        };
        queryClient.setQueryData(['finance', 'budgets'], next);
        writeFinanceCache('budgets', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'budgets'], context.previous);
        writeFinanceCache('budgets', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'budgets']]);
    }
  });
}

export function useDeleteBudget() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.delete<{ message: string }>(`/api/finance/budgets/${id}`),
    onMutate: async (id) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'budgets'] });
      const previous = queryClient.getQueryData<BudgetsResponse>(['finance', 'budgets']);
      if (previous) {
        const next: BudgetsResponse = {
          ...previous,
          budgets: previous.budgets.filter((b) => b.id !== id)
        };
        queryClient.setQueryData(['finance', 'budgets'], next);
        writeFinanceCache('budgets', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'budgets'], context.previous);
        writeFinanceCache('budgets', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'budgets']]);
    }
  });
}

// ── Savings Pots Queries & Mutations ──────────────────────────────

export function useSavings(options?: QueryOptions) {
  return useQuery({
    queryKey: ['finance', 'savings'],
    initialData: () => readFinanceCache<SavingsResponse>('savings'),
    queryFn: async () => {
      const res = await api.get<SavingsResponse>('/api/finance/savings');
      writeFinanceCache('savings', res);
      return res;
    },
    enabled: options?.enabled ?? true,
    staleTime: FINANCE_STALE_TIME
  });
}

export function useCreateSavingsPot() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (data: {
      name: string;
      targetAmount: number;
      category?: string;
      deadlineDate?: string | null;
      isSpecial?: number;
    }) => api.post<{ pot: SavingsPot; message: string }>('/api/finance/savings', data),
    onMutate: async (newPot) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'savings'] });
      const previous = queryClient.getQueryData<SavingsResponse>(['finance', 'savings']);
      const tempId = makeTempId('pot');
      const optimisticPot = {
        id: tempId,
        userId: '',
        name: newPot.name,
        targetAmount: newPot.targetAmount,
        currentAmount: 0,
        category: newPot.category ?? 'General',
        deadlineDate: newPot.deadlineDate ?? null,
        isSpecial: newPot.isSpecial ?? 0,
        createdAt: new Date().toISOString()
      } as unknown as SavingsPot;
      const next: SavingsResponse = {
        ...(previous ?? ({ summary: { totalSaved: 0, totalTarget: 0, totalRemaining: 0 } } as unknown as SavingsResponse)),
        savings: [optimisticPot, ...(previous?.savings ?? [])]
      };
      queryClient.setQueryData(['finance', 'savings'], next);
      writeFinanceCache('savings', next);
      return { previous, tempId };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'savings'], context.previous);
        writeFinanceCache('savings', context.previous);
      }
    },
    onSuccess: (res, _vars, context) => {
      if (res?.pot && context?.tempId) {
        const current = queryClient.getQueryData<SavingsResponse>(['finance', 'savings']);
        if (current) {
          const updated: SavingsResponse = {
            ...current,
            savings: current.savings.map((p) => (p.id === context.tempId ? res.pot : p))
          };
          queryClient.setQueryData(['finance', 'savings'], updated);
          writeFinanceCache('savings', updated);
        }
      }
      invalidateFinanceKeys(queryClient, [['finance', 'savings']]);
    }
  });
}

export function useUpdateSavingsPot() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({
      id,
      ...data
    }: {
      id: string;
      name?: string;
      targetAmount?: number;
      category?: string;
      deadlineDate?: string | null;
      isSpecial?: number;
    }) => api.put<{ pot: SavingsPot; message: string }>(`/api/finance/savings/${id}`, data),
    onMutate: async ({ id, ...data }) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'savings'] });
      const previous = queryClient.getQueryData<SavingsResponse>(['finance', 'savings']);
      if (previous) {
        const next: SavingsResponse = {
          ...previous,
          savings: previous.savings.map((p) => (p.id === id ? ({ ...p, ...data } as SavingsPot) : p))
        };
        queryClient.setQueryData(['finance', 'savings'], next);
        writeFinanceCache('savings', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'savings'], context.previous);
        writeFinanceCache('savings', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'savings']]);
    }
  });
}

export function useDepositSavings() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({
      id,
      amount,
      description,
      logToLedger
    }: {
      id: string;
      amount: number;
      description?: string;
      logToLedger?: boolean;
    }) => api.post<{ pot: SavingsPot; message: string }>(`/api/finance/savings/${id}/deposit`, {
      amount,
      description,
      logToLedger
    }),
    onMutate: async ({ id, amount }) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'savings'] });
      const previous = queryClient.getQueryData<SavingsResponse>(['finance', 'savings']);
      if (previous) {
        const next: SavingsResponse = {
          ...previous,
          savings: previous.savings.map((p) =>
            p.id === id ? { ...p, currentAmount: (p.currentAmount ?? 0) + amount } : p
          )
        };
        queryClient.setQueryData(['finance', 'savings'], next);
        writeFinanceCache('savings', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'savings'], context.previous);
        writeFinanceCache('savings', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [
        ['finance', 'savings'],
        ['finance', 'ledger'],
        ['finance', 'analytics']
      ]);
    }
  });
}

export function useWithdrawSavings() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({
      id,
      amount,
      description,
      logToLedger
    }: {
      id: string;
      amount: number;
      description?: string;
      logToLedger?: boolean;
    }) => api.post<{ pot: SavingsPot; message: string }>(`/api/finance/savings/${id}/withdraw`, {
      amount,
      description,
      logToLedger
    }),
    onMutate: async ({ id, amount }) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'savings'] });
      const previous = queryClient.getQueryData<SavingsResponse>(['finance', 'savings']);
      if (previous) {
        const next: SavingsResponse = {
          ...previous,
          savings: previous.savings.map((p) =>
            p.id === id ? { ...p, currentAmount: Math.max(0, (p.currentAmount ?? 0) - amount) } : p
          )
        };
        queryClient.setQueryData(['finance', 'savings'], next);
        writeFinanceCache('savings', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'savings'], context.previous);
        writeFinanceCache('savings', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [
        ['finance', 'savings'],
        ['finance', 'ledger'],
        ['finance', 'analytics']
      ]);
    }
  });
}

export function useDeleteSavingsPot() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.delete<{ message: string }>(`/api/finance/savings/${id}`),
    onMutate: async (id) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'savings'] });
      const previous = queryClient.getQueryData<SavingsResponse>(['finance', 'savings']);
      if (previous) {
        const next: SavingsResponse = {
          ...previous,
          savings: previous.savings.filter((p) => p.id !== id)
        };
        queryClient.setQueryData(['finance', 'savings'], next);
        writeFinanceCache('savings', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'savings'], context.previous);
        writeFinanceCache('savings', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'savings']]);
    }
  });
}

// ── Bills & Subscriptions Queries & Mutations ─────────────────────

export function useBills(options?: QueryOptions) {
  return useQuery({
    queryKey: ['finance', 'bills'],
    initialData: () => readFinanceCache<BillsResponse>('bills'),
    queryFn: async () => {
      const res = await api.get<BillsResponse>('/api/finance/bills');
      writeFinanceCache('bills', res);
      return res;
    },
    enabled: options?.enabled ?? true,
    staleTime: FINANCE_STALE_TIME
  });
}

export function useCreateBill() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (data: {
      name: string;
      amount: number;
      baseAmount?: number | null;
      discountAmount?: number;
      accountId?: string | null;
      category?: string;
      recurrencePeriod?: 'monthly' | 'yearly' | 'weekly';
      dueDate: string;
      startedAt?: string | null;
      durationMonths?: number;
      reminderDays?: number;
      autoPay?: boolean | number;
      notes?: string | null;
      priceHistory?: Array<{ date: string; amount: number; note?: string }>;
    }) => api.post<{ bill: Bill; message: string }>('/api/finance/bills', data),
    onMutate: async (newBill) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'bills'] });
      const previous = queryClient.getQueryData<BillsResponse>(['finance', 'bills']);
      const tempId = makeTempId('bill');
      const optimisticBill = {
        id: tempId,
        userId: '',
        name: newBill.name,
        amount: newBill.amount,
        baseAmount: newBill.baseAmount ?? newBill.amount,
        discountAmount: newBill.discountAmount ?? 0,
        accountId: newBill.accountId ?? null,
        category: newBill.category ?? 'Bills & Utilities',
        recurrencePeriod: newBill.recurrencePeriod ?? 'monthly',
        dueDate: newBill.dueDate,
        startedAt: newBill.startedAt ?? null,
        durationMonths: newBill.durationMonths ?? 12,
        reminderDays: newBill.reminderDays ?? 3,
        autoPay: typeof newBill.autoPay === 'boolean' ? (newBill.autoPay ? 1 : 0) : (newBill.autoPay ?? 0),
        notes: newBill.notes ?? null,
        status: 'unpaid',
        createdAt: new Date().toISOString()
      } as unknown as Bill;
      const next: BillsResponse = {
        ...(previous ?? ({ summary: { totalMonthly: 0, upcomingCount: 0, overdueCount: 0, paidThisMonth: 0 } } as unknown as BillsResponse)),
        bills: [optimisticBill, ...(previous?.bills ?? [])]
      };
      queryClient.setQueryData(['finance', 'bills'], next);
      writeFinanceCache('bills', next);
      return { previous, tempId };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'bills'], context.previous);
        writeFinanceCache('bills', context.previous);
      }
    },
    onSuccess: (res, _vars, context) => {
      if (res?.bill && context?.tempId) {
        const current = queryClient.getQueryData<BillsResponse>(['finance', 'bills']);
        if (current) {
          const updated: BillsResponse = {
            ...current,
            bills: current.bills.map((b) => (b.id === context.tempId ? res.bill : b))
          };
          queryClient.setQueryData(['finance', 'bills'], updated);
          writeFinanceCache('bills', updated);
        }
      }
      invalidateFinanceKeys(queryClient, [['finance', 'bills']]);
    }
  });
}

export function usePayBill() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (input: string | { id: string; amount?: number; date?: string; note?: string; accountId?: string | null; monthKey?: string; monthLabel?: string; discountApplied?: number }) => {
      if (typeof input === 'string') {
        return api.post<{ bill: Bill; transaction: Transaction; message: string }>(`/api/finance/bills/${input}/pay`);
      }
      const { id, ...body } = input;
      return api.post<{ bill: Bill; transaction: Transaction; message: string }>(`/api/finance/bills/${id}/pay`, body);
    },
    onMutate: async (input) => {
      const id = typeof input === 'string' ? input : input.id;
      await queryClient.cancelQueries({ queryKey: ['finance', 'bills'] });
      const previous = queryClient.getQueryData<BillsResponse>(['finance', 'bills']);
      if (previous) {
        const next: BillsResponse = {
          ...previous,
          bills: previous.bills.map((b) => (b.id === id ? { ...b, status: 'paid' as const } : b))
        };
        queryClient.setQueryData(['finance', 'bills'], next);
        writeFinanceCache('bills', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'bills'], context.previous);
        writeFinanceCache('bills', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [
        ['finance', 'bills'],
        ['finance', 'accounts'],
        ['finance', 'ledger'],
        ['finance', 'analytics']
      ]);
    }
  });
}

export function useUpdateBill() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({
      id,
      ...data
    }: {
      id: string;
      name?: string;
      amount?: number;
      baseAmount?: number | null;
      discountAmount?: number;
      accountId?: string | null;
      category?: string;
      recurrencePeriod?: 'monthly' | 'yearly' | 'weekly';
      dueDate?: string;
      startedAt?: string | null;
      durationMonths?: number;
      reminderDays?: number;
      autoPay?: boolean | number;
      notes?: string | null;
      priceHistory?: Array<{ date: string; amount: number; note?: string }>;
      status?: 'paid' | 'unpaid' | 'overdue';
    }) => api.put<{ bill: Bill; message: string }>(`/api/finance/bills/${id}`, data),
    onMutate: async ({ id, ...data }) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'bills'] });
      const previous = queryClient.getQueryData<BillsResponse>(['finance', 'bills']);
      if (previous) {
        const next: BillsResponse = {
          ...previous,
          bills: previous.bills.map((b) => (b.id === id ? ({ ...b, ...data } as Bill) : b))
        };
        queryClient.setQueryData(['finance', 'bills'], next);
        writeFinanceCache('bills', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'bills'], context.previous);
        writeFinanceCache('bills', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'bills']]);
    }
  });
}

export function useDeleteBill() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.delete<{ message: string }>(`/api/finance/bills/${id}`),
    onMutate: async (id) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'bills'] });
      const previous = queryClient.getQueryData<BillsResponse>(['finance', 'bills']);
      if (previous) {
        const next: BillsResponse = {
          ...previous,
          bills: previous.bills.filter((b) => b.id !== id)
        };
        queryClient.setQueryData(['finance', 'bills'], next);
        writeFinanceCache('bills', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'bills'], context.previous);
        writeFinanceCache('bills', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'bills']]);
    }
  });
}

// ── Loans & Debt Tracker Queries & Mutations ──────────────────────

export function useLoans(options?: QueryOptions) {
  return useQuery({
    queryKey: ['finance', 'loans'],
    initialData: () => readFinanceCache<LoansResponse>('loans'),
    queryFn: async () => {
      const res = await api.get<LoansResponse>('/api/finance/loans');
      writeFinanceCache('loans', res);
      return res;
    },
    enabled: options?.enabled ?? true,
    staleTime: FINANCE_STALE_TIME
  });
}

export function useCreateLoan() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (data: {
      type: 'given' | 'taken';
      personName: string;
      contactInfo?: string | null;
      principalAmount: number;
      interestRate?: number;
      accountId?: string | null;
      installmentSchedule?: 'one_time' | 'weekly' | 'monthly';
      priority?: 'normal' | 'urgent';
      dueDate?: string | null;
      notes?: string | null;
    }) => api.post<{ loan: Loan; message: string }>('/api/finance/loans', data),
    onMutate: async (newLoan) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'loans'] });
      const previous = queryClient.getQueryData<LoansResponse>(['finance', 'loans']);
      const tempId = makeTempId('loan');
      const optimisticLoan = {
        id: tempId,
        userId: '',
        type: newLoan.type,
        personName: newLoan.personName,
        contactInfo: newLoan.contactInfo ?? null,
        principalAmount: newLoan.principalAmount,
        remainingAmount: newLoan.principalAmount,
        interestRate: newLoan.interestRate ?? 0,
        accountId: newLoan.accountId ?? null,
        installmentSchedule: newLoan.installmentSchedule ?? 'one_time',
        priority: newLoan.priority ?? 'normal',
        dueDate: newLoan.dueDate ?? null,
        notes: newLoan.notes ?? null,
        status: 'active',
        createdAt: new Date().toISOString()
      } as unknown as Loan;
      const next: LoansResponse = {
        ...(previous ?? ({ summary: { totalGiven: 0, totalTaken: 0, netPosition: 0, activeCount: 0 } } as unknown as LoansResponse)),
        loans: [optimisticLoan, ...(previous?.loans ?? [])]
      };
      queryClient.setQueryData(['finance', 'loans'], next);
      writeFinanceCache('loans', next);
      return { previous, tempId };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'loans'], context.previous);
        writeFinanceCache('loans', context.previous);
      }
    },
    onSuccess: (res, _vars, context) => {
      if (res?.loan && context?.tempId) {
        const current = queryClient.getQueryData<LoansResponse>(['finance', 'loans']);
        if (current) {
          const updated: LoansResponse = {
            ...current,
            loans: current.loans.map((l) => (l.id === context.tempId ? res.loan : l))
          };
          queryClient.setQueryData(['finance', 'loans'], updated);
          writeFinanceCache('loans', updated);
        }
      }
      invalidateFinanceKeys(queryClient, [['finance', 'loans']]);
    }
  });
}

export function useUpdateLoan() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({
      id,
      ...data
    }: {
      id: string;
      type?: 'given' | 'taken';
      personName?: string;
      contactInfo?: string | null;
      principalAmount?: number;
      interestRate?: number;
      accountId?: string | null;
      installmentSchedule?: 'one_time' | 'weekly' | 'monthly';
      priority?: 'normal' | 'urgent';
      dueDate?: string | null;
      notes?: string | null;
      status?: 'active' | 'settled' | 'overdue';
    }) => api.put<{ loan: Loan; message: string }>(`/api/finance/loans/${id}`, data),
    onMutate: async ({ id, ...data }) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'loans'] });
      const previous = queryClient.getQueryData<LoansResponse>(['finance', 'loans']);
      if (previous) {
        const next: LoansResponse = {
          ...previous,
          loans: previous.loans.map((l) => (l.id === id ? ({ ...l, ...data } as Loan) : l))
        };
        queryClient.setQueryData(['finance', 'loans'], next);
        writeFinanceCache('loans', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'loans'], context.previous);
        writeFinanceCache('loans', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'loans']]);
    }
  });
}

export function useRepayLoan() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: ({
      id,
      repaymentAmount,
      accountId,
      note,
      logToLedger
    }: {
      id: string;
      repaymentAmount: number;
      accountId?: string | null;
      note?: string | null;
      logToLedger?: boolean;
    }) => api.post<{ loan: Loan; transaction?: Transaction | null; message: string }>(`/api/finance/loans/${id}/repay`, {
      repaymentAmount,
      accountId,
      note,
      logToLedger
    }),
    onMutate: async ({ id, repaymentAmount }) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'loans'] });
      const previous = queryClient.getQueryData<LoansResponse>(['finance', 'loans']);
      if (previous) {
        const next: LoansResponse = {
          ...previous,
          loans: previous.loans.map((l) => {
            if (l.id !== id) return l;
            const remaining = Math.max(0, (l.remainingAmount ?? l.principalAmount) - repaymentAmount);
            return {
              ...l,
              remainingAmount: remaining,
              status: remaining <= 0 ? ('settled' as const) : l.status
            };
          })
        };
        queryClient.setQueryData(['finance', 'loans'], next);
        writeFinanceCache('loans', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'loans'], context.previous);
        writeFinanceCache('loans', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [
        ['finance', 'loans'],
        ['finance', 'accounts'],
        ['finance', 'ledger'],
        ['finance', 'analytics']
      ]);
    }
  });
}

export function useDeleteLoan() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.delete<{ message: string }>(`/api/finance/loans/${id}`),
    onMutate: async (id) => {
      await queryClient.cancelQueries({ queryKey: ['finance', 'loans'] });
      const previous = queryClient.getQueryData<LoansResponse>(['finance', 'loans']);
      if (previous) {
        const next: LoansResponse = {
          ...previous,
          loans: previous.loans.filter((l) => l.id !== id)
        };
        queryClient.setQueryData(['finance', 'loans'], next);
        writeFinanceCache('loans', next);
      }
      return { previous };
    },
    onError: (_err, _vars, context) => {
      if (context?.previous) {
        queryClient.setQueryData(['finance', 'loans'], context.previous);
        writeFinanceCache('loans', context.previous);
      }
    },
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'loans']]);
    }
  });
}

// ── Financial Analytics ───────────────────────────────────────────

export function useFinanceAnalytics(options?: QueryOptions) {
  return useQuery({
    queryKey: ['finance', 'analytics'],
    initialData: () => readFinanceCache<FinanceAnalyticsResponse>('analytics'),
    queryFn: async () => {
      const res = await api.get<FinanceAnalyticsResponse>('/api/finance/analytics');
      writeFinanceCache('analytics', res);
      return res;
    },
    enabled: options?.enabled ?? true,
    staleTime: FINANCE_STALE_TIME
  });
}
