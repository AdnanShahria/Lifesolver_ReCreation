import React, { useRef, useState } from 'react';
import { parseDate } from '@internationalized/date';
import {
  Wallet,
  Target,
  PiggyBank,
  ArrowUpRight,
  ArrowDownLeft,
  Calendar,
  SlidersHorizontal,
  Plus,
  ExternalLink,
  Pencil,
  Trash2,
} from 'lucide-react';
import { DatePicker } from '@/components/base/date-picker/date-picker';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { cx } from '@/utils/cx';
import type {
  LedgerSummary,
  Transaction,
  BudgetsResponse,
  SavingsResponse,
  FinanceAnalyticsResponse,
} from '../types';
import { formatCurrency, useDeleteTransaction } from '../hooks/useFinance';
import { getCategoryStyle } from './LedgerTable';

interface FinanceOverviewDemoProps {
  accountsSlot?: React.ReactNode;
  summary?: LedgerSummary;
  transactions: Transaction[];
  budgetsData?: BudgetsResponse;
  savingsData?: SavingsResponse;
  analyticsData?: FinanceAnalyticsResponse;
  currency: string;
  theme: 'dark' | 'light';
  hideBalances?: boolean;
  onOpenTransactionModal: (type: 'income' | 'expense', isSpecial?: number) => void;
  onEditTransaction?: (tx: Transaction) => void;
  onSwitchTab: (tab: 'ledger' | 'wallets' | 'budgets' | 'savings' | 'bills' | 'loans' | 'categories' | 'analytics') => void;
}

function toISODateString(date: Date): string {
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

export const FinanceOverviewDemo: React.FC<FinanceOverviewDemoProps> = ({
  accountsSlot,
  summary,
  transactions,
  budgetsData,
  savingsData,
  analyticsData: _analyticsData,
  currency,
  theme: _theme,
  hideBalances = false,
  onOpenTransactionModal,
  onEditTransaction,
  onSwitchTab,
}) => {
  const displayMoney = (amount: number) =>
    hideBalances ? '••••••' : formatCurrency(amount, currency);

  const [currentDate, setCurrentDate] = useState(() => new Date());
  const [isDatePickerOpen, setIsDatePickerOpen] = useState(false);
  const dateTriggerRef = useRef<HTMLButtonElement>(null);

  const isTodaySelected = currentDate.toDateString() === new Date().toDateString();
  const dateLabel = isTodaySelected
    ? 'Today'
    : currentDate.toLocaleDateString('en-US', {
        month: 'short',
        day: 'numeric',
      });
  const calendarValue = parseDate(toISODateString(currentDate));

  const totalBalance = summary?.totalBalance ?? 0;
  const monthlyIncome = summary?.monthlyIncome ?? 0;
  const monthlyExpense = summary?.monthlyExpense ?? 0;
  const hasCashflow = monthlyIncome > 0 || monthlyExpense > 0;
  const expenseBarPercent =
    monthlyIncome > 0
      ? Math.min(100, Math.max(0, Math.round((monthlyExpense / monthlyIncome) * 100)))
      : monthlyExpense > 0
        ? 100
        : 0;
  const incomeBarPercent = hasCashflow ? Math.max(0, 100 - expenseBarPercent) : 0;

  const totalBudgetLimit = budgetsData?.overview?.totalTarget ?? 0;
  const totalBudgetSpent = budgetsData?.overview?.totalSpent ?? 0;
  const budgetDifference = totalBudgetLimit - totalBudgetSpent;
  const budgetOverPercentage =
    totalBudgetLimit > 0 ? Math.round((totalBudgetSpent / totalBudgetLimit) * 100) : 0;

  const totalSavings = savingsData?.summary?.totalSaved ?? 0;
  const activeSavingsCount = savingsData?.summary?.activePotsCount ?? 0;
  const potsList = savingsData?.savings ?? [];
  const totalSavingsTarget = potsList.reduce((acc, pot) => acc + (pot.targetAmount || 0), 0);
  const savingsPercent =
    totalSavingsTarget > 0 ? Math.min(100, Math.round((totalSavings / totalSavingsTarget) * 100)) : 0;

  const goals = [
    ...(totalBudgetLimit > 0
      ? [
          {
            id: 'current-budget',
            name: 'Monthly Budget',
            current: totalBudgetSpent,
            target: totalBudgetLimit,
            percent: Math.min(100, budgetOverPercentage),
            color: totalBudgetSpent > totalBudgetLimit ? 'bg-rose-500' : 'bg-amber-500',
          },
        ]
      : []),
    ...potsList.slice(0, 3).map((p) => ({
      id: p.id,
      name: p.name,
      current: p.currentAmount,
      target: p.targetAmount,
      percent: p.targetAmount > 0 ? Math.min(100, Math.round((p.currentAmount / p.targetAmount) * 100)) : 0,
      color: 'bg-teal-500',
    })),
  ];

  const recentTransactions: Transaction[] = transactions.slice(0, 6);
  const [expandedTxId, setExpandedTxId] = useState<string | null>(null);
  const deleteTransactionMutation = useDeleteTransaction();

  const handleDeleteTx = async (id: string, e: React.MouseEvent) => {
    e.stopPropagation();
    if (window.confirm('Delete this transaction record?')) {
      await deleteTransactionMutation.mutateAsync(id);
      if (expandedTxId === id) setExpandedTxId(null);
    }
  };

  return (
    <div className="space-y-5">
      {/* ── Laptop ~36/64 Bento Split: Left = Accounts Deck (~36%) | Right = Date + KPI Bento (~64%) ── */}
      <div className={cx(
        'grid grid-cols-1 gap-5 items-start',
        accountsSlot ? 'lg:grid-cols-[minmax(0,36fr)_minmax(0,64fr)]' : ''
      )}>
        {accountsSlot && <div data-tour="finance-wallets" className="min-w-0">{accountsSlot}</div>}

        <div className="min-w-0 space-y-3">
          {/* Date & Quick Actions Row */}
          <div className="flex items-center justify-between gap-2">
            <div className="flex items-center">
              <button
                ref={dateTriggerRef}
                type="button"
                onClick={() => setIsDatePickerOpen((prev) => !prev)}
                aria-label="Select date"
                aria-expanded={isDatePickerOpen}
                className="td-pressable finance-glass-pill h-8.5 px-3.5 rounded-full border border-border-button-default text-xs font-semibold text-text-primary flex items-center gap-1.5 cursor-pointer"
              >
                <Calendar className="size-3.5 text-sky-600 dark:text-sky-400 shrink-0" />
                <span>{dateLabel}</span>
              </button>

              <DatePicker
                triggerRef={dateTriggerRef}
                isOpen={isDatePickerOpen}
                onOpenChange={setIsDatePickerOpen}
                value={calendarValue}
                onChange={(nextDate) => {
                  if (nextDate) {
                    setCurrentDate(new Date(nextDate.year, nextDate.month - 1, nextDate.day));
                  }
                }}
                aria-label="Overview date picker"
              />
            </div>

            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={() => onSwitchTab('analytics')}
                title="Analytics"
                aria-label="Open Analytics"
                className="td-pressable finance-glass-pill size-8.5 rounded-full border border-border-button-default text-text-secondary hover:text-text-primary flex items-center justify-center cursor-pointer"
              >
                <SlidersHorizontal className="size-3.5" />
              </button>

              <button
                type="button"
                data-tour="finance-quick-add"
                onClick={() => onOpenTransactionModal('expense', 0)}
                title="Add Transaction"
                aria-label="Add Transaction"
                className="td-pressable size-8.5 rounded-full bg-button-primary hover:bg-button-primary-hover text-text-white flex items-center justify-center cursor-pointer shadow-xs"
              >
                <Plus className="size-4 stroke-[2.5]" />
              </button>
            </div>
          </div>

          {/* Merged 3-Part KPI Card: Income | Spent | Balance (Frosted Ambient Glass + Spotlight) */}
          <SpotlightCard
            spotlightColor="rgba(16, 185, 129, 0.14)"
            className="finance-glass-card rounded-2xl border bg-linear-to-br from-emerald-500/[0.04] via-transparent to-sky-500/[0.04]"
          >
            <div className="grid grid-cols-3 divide-x divide-separator-border">
              <div className="min-w-0 px-3 py-3 sm:px-4 flex flex-col justify-between">
                <div className="flex items-center gap-1.5 min-w-0">
                  <div className="size-5.5 rounded-md bg-emerald-500/12 border border-emerald-500/20 flex items-center justify-center text-emerald-600 dark:text-emerald-400 shrink-0">
                    <ArrowUpRight className="size-3" />
                  </div>
                  <span className="text-[11px] font-semibold text-text-secondary truncate">Income</span>
                </div>
                <div className="mt-1.5 font-mono text-sm sm:text-lg font-bold tabular-nums tracking-tight text-emerald-600 dark:text-emerald-400 truncate">
                  <FlipCounter value={displayMoney(monthlyIncome)} />
                </div>
              </div>

              <div className="min-w-0 px-3 py-3 sm:px-4 flex flex-col justify-between">
                <div>
                  <div className="flex items-center gap-1.5 min-w-0">
                    <div className="size-5.5 rounded-md bg-rose-500/12 border border-rose-500/20 flex items-center justify-center text-rose-600 dark:text-rose-400 shrink-0">
                      <ArrowDownLeft className="size-3" />
                    </div>
                    <span className="text-[11px] font-semibold text-text-secondary truncate">Spent</span>
                  </div>
                  <div className="mt-1.5 font-mono text-sm sm:text-lg font-bold tabular-nums tracking-tight text-rose-600 dark:text-rose-400 truncate">
                    <FlipCounter value={displayMoney(monthlyExpense)} />
                  </div>
                </div>

                <div
                  className="mt-1.5 w-full h-1 rounded-full overflow-hidden flex bg-background-tertiary-default"
                  title={`Expenses vs Income: ${expenseBarPercent}%`}
                >
                  {expenseBarPercent > 0 && (
                    <div
                      className="h-full bg-rose-500 transition-[width] duration-500"
                      style={{ width: `${expenseBarPercent}%` }}
                    />
                  )}
                  {incomeBarPercent > 0 && (
                    <div
                      className="h-full bg-emerald-500 transition-[width] duration-500"
                      style={{ width: `${incomeBarPercent}%` }}
                    />
                  )}
                </div>
              </div>

              <div className="min-w-0 px-3 py-3 sm:px-4 flex flex-col justify-between">
                <div className="flex items-center gap-1.5 min-w-0">
                  <div className="size-5.5 rounded-md bg-sky-500/12 border border-sky-500/20 flex items-center justify-center text-sky-600 dark:text-sky-400 shrink-0">
                    <Wallet className="size-3" />
                  </div>
                  <span className="text-[11px] font-semibold text-text-secondary truncate">Balance</span>
                </div>
                <div
                  className={cx(
                    'mt-1.5 font-mono text-sm sm:text-lg font-bold tabular-nums tracking-tight truncate',
                    totalBalance >= 0
                      ? 'text-text-primary'
                      : 'text-rose-600 dark:text-rose-400'
                  )}
                >
                  <FlipCounter value={displayMoney(totalBalance)} />
                </div>
              </div>
            </div>
          </SpotlightCard>

          {/* Merged 2-Part Card: Budget | Savings (Frosted Ambient Glass + Spotlight) */}
          <SpotlightCard
            spotlightColor="rgba(245, 158, 11, 0.14)"
            className="finance-glass-card rounded-2xl border bg-linear-to-br from-amber-500/[0.04] via-transparent to-teal-500/[0.04]"
          >
            <div className="grid grid-cols-2 divide-x divide-separator-border">
              <button
                type="button"
                onClick={() => onSwitchTab('budgets')}
                className="min-w-0 p-3 sm:p-3.5 text-left hover:bg-background-secondary-default/50 transition-colors cursor-pointer"
              >
                <div className="flex items-center justify-between gap-1.5">
                  <div className="flex items-center gap-1.5 min-w-0">
                    <div className="size-5.5 rounded-md bg-amber-500/12 border border-amber-500/20 flex items-center justify-center text-amber-600 dark:text-amber-400 shrink-0">
                      <Target className="size-3" />
                    </div>
                    <span className="text-caption-1-semibold text-text-secondary truncate">Budget</span>
                  </div>
                  <ExternalLink className="size-3 text-text-tertiary shrink-0" />
                </div>

                <div
                  className={cx(
                    'mt-1.5 font-mono text-base sm:text-xl font-bold tabular-nums tracking-tight truncate',
                    budgetDifference < 0
                      ? 'text-rose-600 dark:text-rose-400'
                      : 'text-text-primary'
                  )}
                >
                  {displayMoney(budgetDifference)}
                </div>

                <div className="mt-1.5 space-y-1">
                  <div className="flex justify-between gap-1 text-[10.5px] font-mono text-text-tertiary tabular-nums">
                    <span className="truncate">{displayMoney(totalBudgetSpent)}</span>
                    <span className="truncate">/ {displayMoney(totalBudgetLimit)}</span>
                  </div>
                  <div className="w-full h-1.5 rounded-full overflow-hidden bg-background-tertiary-default">
                    <div
                      className={cx(
                        'h-full rounded-full transition-[width] duration-500',
                        totalBudgetSpent > totalBudgetLimit ? 'bg-rose-500' : 'bg-amber-500'
                      )}
                      style={{ width: `${Math.min(100, budgetOverPercentage)}%` }}
                    />
                  </div>
                </div>
              </button>

              <button
                type="button"
                onClick={() => onSwitchTab('savings')}
                className="min-w-0 p-3 sm:p-3.5 text-left hover:bg-background-secondary-default/50 transition-colors cursor-pointer"
              >
                <div className="flex items-center justify-between gap-1.5">
                  <div className="flex items-center gap-1.5 min-w-0">
                    <div className="size-5.5 rounded-md bg-teal-500/12 border border-teal-500/20 flex items-center justify-center text-teal-600 dark:text-teal-400 shrink-0">
                      <PiggyBank className="size-3" />
                    </div>
                    <span className="text-caption-1-semibold text-text-secondary truncate">Savings</span>
                  </div>
                  <ExternalLink className="size-3 text-text-tertiary shrink-0" />
                </div>

                <div className="mt-1.5 font-mono text-base sm:text-xl font-bold tabular-nums tracking-tight text-teal-600 dark:text-teal-400 truncate">
                  {displayMoney(totalSavings)}
                </div>

                <div className="mt-1.5 space-y-1">
                  <div className="text-[10.5px] font-mono text-text-tertiary truncate">
                    {activeSavingsCount} active {activeSavingsCount === 1 ? 'pot' : 'pots'}
                  </div>
                  <div className="w-full h-1.5 rounded-full overflow-hidden bg-background-tertiary-default">
                    <div
                      className="h-full rounded-full bg-teal-500 transition-[width] duration-500"
                      style={{ width: `${savingsPercent}%` }}
                    />
                  </div>
                </div>
              </button>
            </div>
          </SpotlightCard>

          {goals.length > 0 && (
            <div className="finance-glass-card rounded-2xl border p-3.5">
              <div className="flex items-center justify-between mb-2">
                <span className="text-caption-1-semibold text-text-secondary">Active Goals</span>
                <span className="font-mono text-[10px] font-semibold text-text-tertiary">
                  {goals.length} active
                </span>
              </div>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                {goals.map((g) => (
                  <div key={g.id} className="space-y-1">
                    <div className="flex items-center justify-between gap-2 text-[11px]">
                      <span className="font-medium text-text-primary truncate">{g.name}</span>
                      <span className="font-mono tabular-nums text-[10px] text-text-tertiary shrink-0">
                        {displayMoney(g.current)} / {displayMoney(g.target)}
                      </span>
                    </div>
                    <div className="w-full h-1.5 rounded-full overflow-hidden bg-background-tertiary-default">
                      <div
                        className={cx('h-full rounded-full transition-[width] duration-500', g.color)}
                        style={{ width: `${g.percent}%` }}
                      />
                    </div>
                  </div>
                ))}
              </div>
            </div>
          )}
        </div>
      </div>

      {/* ── Recent Transactions Bento Card Grid (Clean on both Mobile & Laptop) ── */}
      <section className="space-y-3">
        <div className="flex items-center justify-between px-1">
          <h3 className="text-body-semibold text-text-primary tracking-tight">
            Recent Activity
          </h3>

          <button
            type="button"
            onClick={() => onSwitchTab('ledger')}
            className="text-caption-1-semibold text-accent-600 dark:text-accent-400 hover:underline inline-flex items-center gap-1 cursor-pointer"
          >
            <span>View all</span>
            <ExternalLink className="size-3" />
          </button>
        </div>

        {recentTransactions.length === 0 ? (
          <div className="finance-glass-card rounded-3xl border py-10 text-center space-y-2">
            <Wallet className="size-7 text-text-tertiary mx-auto" />
            <p className="text-caption-1-regular text-text-secondary">No transactions recorded yet</p>
            <button
              type="button"
              onClick={() => onOpenTransactionModal('expense')}
              className="text-caption-1-semibold text-accent-600 dark:text-accent-400 hover:underline cursor-pointer"
            >
              + Add First Transaction
            </button>
          </div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-2.5">
            {recentTransactions.map((tx) => {
              const categoryStyle = getCategoryStyle(tx.category);
              const Icon = categoryStyle.icon;
              const isIncome = tx.type === 'income';
              const isExpanded = expandedTxId === tx.id;
              const cleanBillTitle =
                !tx.payee && tx.description && /^Bill Payment:/i.test(tx.description)
                  ? tx.description.replace(/^Bill Payment:\s*/i, '').trim()
                  : null;
              const txTitle = tx.payee || cleanBillTitle || tx.category;
              const walletLabel = tx.accountName || 'Cash Wallet';

              return (
                <article
                  key={tx.id}
                  onClick={() => setExpandedTxId((prev) => (prev === tx.id ? null : tx.id))}
                  className="td-card-interactive finance-glass-card rounded-2xl border px-3.5 py-2.5 hover:border-border-button-hover cursor-pointer"
                >
                  {/* Compact Default Row: Left = Icon + Title + Category | Right = Amount + Wallet */}
                  <div className="flex items-center justify-between gap-2.5">
                    <div className="flex items-center gap-2.5 min-w-0">
                      <div
                        className={cx(
                          'size-9 rounded-full flex items-center justify-center shrink-0 border',
                          categoryStyle.lightBg,
                          categoryStyle.darkBg
                        )}
                      >
                        <Icon className="size-4" />
                      </div>
                      <div className="min-w-0">
                        <div className="text-body-semibold text-text-primary truncate capitalize leading-tight">
                          {txTitle}
                        </div>
                        <div className="text-[11px] text-text-secondary truncate mt-0.5">
                          {tx.category}
                        </div>
                      </div>
                    </div>

                    <div className="text-right shrink-0">
                      <div
                        className={cx(
                          'font-mono text-body-semibold tabular-nums leading-tight',
                          isIncome
                            ? 'text-emerald-600 dark:text-emerald-400'
                            : 'text-rose-600 dark:text-rose-400'
                        )}
                      >
                        {hideBalances
                          ? '••••••'
                          : `${isIncome ? '+' : '-'}${formatCurrency(tx.amount, currency)}`}
                      </div>
                      <div className="text-[11px] text-text-tertiary truncate max-w-28 mt-0.5">
                        {walletLabel}
                      </div>
                    </div>
                  </div>

                  {/* Expanded Details (revealed only on click, with Edit & Delete in corner) */}
                  {isExpanded && (
                    <div className="td-section-collapse mt-2.5 pt-2.5 border-t border-separator-border space-y-2">
                      <div className="flex items-center justify-between gap-2 text-[11px] text-text-secondary">
                        <div className="flex items-center gap-1.5 min-w-0">
                          <span className="font-mono text-text-tertiary tabular-nums">
                            {tx.date ||
                              new Date(tx.createdAt).toLocaleDateString()}
                          </span>
                          {tx.isSpecial === 1 && (
                            <span className="inline-flex items-center rounded-full border border-indigo-500/20 bg-indigo-500/10 px-1.5 py-0.5 font-mono text-[10px] font-medium text-indigo-700 dark:text-indigo-300">
                              Capital
                            </span>
                          )}
                        </div>
                        {tx.description && (
                          <span className="text-text-secondary truncate max-w-44">
                            {tx.description}
                          </span>
                        )}
                      </div>

                      <div className="flex items-center justify-end gap-1.5">
                        {onEditTransaction && (
                          <button
                            type="button"
                            onClick={(e) => {
                              e.stopPropagation();
                              onEditTransaction(tx);
                            }}
                            className="td-pressable inline-flex items-center gap-1 h-7 px-2.5 rounded-lg border border-separator-border bg-background-secondary-default hover:bg-background-secondary-hover text-[11px] font-medium text-text-primary cursor-pointer"
                          >
                            <Pencil className="size-3" aria-hidden />
                            <span>Edit</span>
                          </button>
                        )}
                        <button
                          type="button"
                          onClick={(e) => handleDeleteTx(tx.id, e)}
                          className="td-pressable inline-flex items-center gap-1 h-7 px-2.5 rounded-lg border border-rose-500/20 bg-rose-500/8 hover:bg-rose-500/15 text-[11px] font-medium text-rose-600 dark:text-rose-400 cursor-pointer"
                        >
                          <Trash2 className="size-3" aria-hidden />
                          <span>Delete</span>
                        </button>
                      </div>
                    </div>
                  )}
                </article>
              );
            })}
          </div>
        )}
      </section>
    </div>
  );
};
