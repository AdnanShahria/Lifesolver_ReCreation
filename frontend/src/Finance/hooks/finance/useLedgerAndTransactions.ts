import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { api } from '../../../_core/api';
import type {
  Transaction,
  LedgerResponse,
} from '../../types';
import {
  FINANCE_STALE_TIME,
  invalidateFinanceKeys,
  makeTempId,
  normalizeLedgerFilters,
  readFinanceCache,
  writeFinanceCache,
  type QueryOptions,
} from './financeCache';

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

export function invalidateTransactionDependents(queryClient: ReturnType<typeof useQueryClient>) {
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
