import { useQuery, useMutation, useQueryClient } from '@tanstack/react-query';
import { api } from '../../../_core/api';
import type {
  Bill,
  BillsResponse,
  Loan,
  LoansResponse,
  FinanceAnalyticsResponse,
  Transaction,
} from '../../types';
import {
  FINANCE_STALE_TIME,
  invalidateFinanceKeys,
  makeTempId,
  readFinanceCache,
  writeFinanceCache,
  type QueryOptions,
} from './financeCache';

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

