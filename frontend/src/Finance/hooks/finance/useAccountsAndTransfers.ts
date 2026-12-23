import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { api } from '../../../_core/api';
import type {
  FinancialAccount,
  AccountTransfer,
  CreateAccountInput,
  UpdateAccountInput,
  AdjustBalanceInput,
  TransferInput,
  AccountsResponse,
  TransfersResponse,
} from '../../types';
import {
  FINANCE_STALE_TIME,
  invalidateFinanceKeys,
  makeTempId,
  readFinanceCache,
  writeFinanceCache,
  type QueryOptions,
} from './financeCache';
import { getStoredFinanceCurrency } from './financeCurrency';

export function useAccounts(options?: QueryOptions) {
  return useQuery({
    queryKey: ['finance', 'accounts'],
    initialData: () => readFinanceCache<AccountsResponse>('accounts'),
    queryFn: async () => {
      try {
        const res = await api.get<AccountsResponse>('/api/finance/accounts');
        const safeAccounts = Array.isArray(res?.accounts) ? res.accounts : [];
        const normalized: AccountsResponse = { accounts: safeAccounts };
        writeFinanceCache('accounts', normalized);
        return normalized;
      } catch {
        return readFinanceCache<AccountsResponse>('accounts') ?? { accounts: [] };
      }
    },
    enabled: options?.enabled ?? true,
    staleTime: FINANCE_STALE_TIME
  });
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
