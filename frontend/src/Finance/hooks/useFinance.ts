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
    queryFn: async () => {
      try {
        const res = await api.get<AccountsResponse>('/api/finance/accounts');
        if (res?.accounts && res.accounts.length > 0) return res;
      } catch {
        // Fallback gracefully
      }
      return { accounts: DEFAULT_ACCOUNTS };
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
    onSuccess: () => {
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

  return useQuery({
    queryKey: ['finance', 'ledger', normalizedFilters],
    queryFn: () => api.get<LedgerResponse>(endpoint),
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
    onSuccess: () => {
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
    onSuccess: () => {
      invalidateTransactionDependents(queryClient);
    }
  });
}

export function useDeleteTransaction() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.delete<{ message: string }>(`/api/finance/transactions/${id}`),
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
    queryFn: () => api.get<BudgetsResponse>('/api/finance/budgets'),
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
    onSuccess: () => {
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
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'budgets']]);
    }
  });
}

export function useDeleteBudget() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.delete<{ message: string }>(`/api/finance/budgets/${id}`),
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'budgets']]);
    }
  });
}

// ── Savings Pots Queries & Mutations ──────────────────────────────

export function useSavings(options?: QueryOptions) {
  return useQuery({
    queryKey: ['finance', 'savings'],
    queryFn: () => api.get<SavingsResponse>('/api/finance/savings'),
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
    onSuccess: () => {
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
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'savings']]);
    }
  });
}

// ── Bills & Subscriptions Queries & Mutations ─────────────────────

export function useBills(options?: QueryOptions) {
  return useQuery({
    queryKey: ['finance', 'bills'],
    queryFn: () => api.get<BillsResponse>('/api/finance/bills'),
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
    onSuccess: () => {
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
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'bills']]);
    }
  });
}

export function useDeleteBill() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: (id: string) => api.delete<{ message: string }>(`/api/finance/bills/${id}`),
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'bills']]);
    }
  });
}

// ── Loans & Debt Tracker Queries & Mutations ──────────────────────

export function useLoans(options?: QueryOptions) {
  return useQuery({
    queryKey: ['finance', 'loans'],
    queryFn: () => api.get<LoansResponse>('/api/finance/loans'),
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
    onSuccess: () => {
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
    onSuccess: () => {
      invalidateFinanceKeys(queryClient, [['finance', 'loans']]);
    }
  });
}

// ── Financial Analytics ───────────────────────────────────────────

export function useFinanceAnalytics(options?: QueryOptions) {
  return useQuery({
    queryKey: ['finance', 'analytics'],
    queryFn: () => api.get<FinanceAnalyticsResponse>('/api/finance/analytics'),
    enabled: options?.enabled ?? true,
    staleTime: FINANCE_STALE_TIME
  });
}
