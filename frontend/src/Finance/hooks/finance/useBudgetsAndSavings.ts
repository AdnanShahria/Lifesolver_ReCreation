import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { api } from '../../../_core/api';
import type {
  Budget,
  BudgetsResponse,
  SavingsPot,
  SavingsResponse,
} from '../../types';
import {
  FINANCE_STALE_TIME,
  invalidateFinanceKeys,
  makeTempId,
  readFinanceCache,
  writeFinanceCache,
  type QueryOptions,
} from './financeCache';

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
