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
  Search,
  Sparkles,
  ExternalLink
} from 'lucide-react';
import { DatePicker } from '@/components/base/date-picker/date-picker';
import type {
  LedgerSummary,
  Transaction,
  BudgetsResponse,
  SavingsResponse,
  FinanceAnalyticsResponse
} from '../types';
import { formatCurrency } from '../hooks/useFinance';
import { getCategoryStyle } from './LedgerTable';

interface FinanceOverviewDemoProps {
  summary?: LedgerSummary;
  transactions: Transaction[];
  budgetsData?: BudgetsResponse;
  savingsData?: SavingsResponse;
  analyticsData?: FinanceAnalyticsResponse;
  currency: string;
  theme: 'dark' | 'light';
  hideBalances?: boolean;
  onOpenTransactionModal: (type: 'income' | 'expense', isSpecial?: number) => void;
  onSwitchTab: (tab: 'ledger' | 'budgets' | 'savings' | 'bills' | 'loans' | 'analytics') => void;
}

function toISODateString(date: Date): string {
  const year = date.getFullYear();
  const month = String(date.getMonth() + 1).padStart(2, '0');
  const day = String(date.getDate()).padStart(2, '0');
  return `${year}-${month}-${day}`;
}

export const FinanceOverviewDemo: React.FC<FinanceOverviewDemoProps> = ({
  summary,
  transactions,
  budgetsData,
  savingsData,
  analyticsData: _analyticsData,
  currency,
  theme,
  hideBalances = false,
  onOpenTransactionModal,
  onSwitchTab
}) => {
  const isDark = theme === 'dark';
  const displayMoney = (amount: number) =>
    hideBalances ? '••••••' : formatCurrency(amount, currency);

  // Date Picker State (defaults to Today)
  const [currentDate, setCurrentDate] = useState(() => new Date());
  const [isDatePickerOpen, setIsDatePickerOpen] = useState(false);
  const dateTriggerRef = useRef<HTMLButtonElement>(null);

  const isTodaySelected = currentDate.toDateString() === new Date().toDateString();
  const dateLabel = isTodaySelected
    ? 'Today'
    : currentDate.toLocaleDateString('en-US', {
        month: 'short',
        day: 'numeric'
      });
  const calendarValue = parseDate(toISODateString(currentDate));

  // Real Ledger Metrics from Cloudflare D1 Backend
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

  // Monthly Budget Metrics
  const totalBudgetLimit = budgetsData?.overview?.totalTarget ?? 0;
  const totalBudgetSpent = budgetsData?.overview?.totalSpent ?? 0;
  const budgetDifference = totalBudgetLimit - totalBudgetSpent;
  const budgetOverPercentage =
    totalBudgetLimit > 0 ? Math.round((totalBudgetSpent / totalBudgetLimit) * 100) : 0;

  // Savings Metrics
  const totalSavings = savingsData?.summary?.totalSaved ?? 0;
  const activeSavingsCount = savingsData?.summary?.activePotsCount ?? 0;
  const potsList = savingsData?.savings ?? [];
  const totalSavingsTarget = potsList.reduce((acc, pot) => acc + (pot.targetAmount || 0), 0);
  const savingsPercent =
    totalSavingsTarget > 0 ? Math.min(100, Math.round((totalSavings / totalSavingsTarget) * 100)) : 0;

  // Compact Goals items
  const goals = [
    ...(totalBudgetLimit > 0
      ? [
          {
            id: 'current-budget',
            name: 'Monthly Budget',
            current: totalBudgetSpent,
            target: totalBudgetLimit,
            percent: Math.min(100, budgetOverPercentage),
            color: totalBudgetSpent > totalBudgetLimit ? 'bg-rose-500' : 'bg-violet-500'
          }
        ]
      : []),
    ...potsList.slice(0, 3).map((p) => ({
      id: p.id,
      name: p.name,
      current: p.currentAmount,
      target: p.targetAmount,
      percent: p.targetAmount > 0 ? Math.min(100, Math.round((p.currentAmount / p.targetAmount) * 100)) : 0,
      color: 'bg-emerald-500'
    }))
  ];

  // Recent transactions list (Real database transactions)
  const recentTransactions: Transaction[] = transactions.slice(0, 8);
  const [expandedTxId, setExpandedTxId] = useState<string | null>(null);

  // Copilot insight state
  const [showCopilotInsight, setShowCopilotInsight] = useState(false);

  const cardSurface = isDark
    ? 'bg-[#10131d] border-zinc-800/90 text-white'
    : 'bg-white border-zinc-200 text-zinc-900 shadow-sm';

  return (
    <div className="space-y-3 sm:space-y-5">
      {/* ── Single-Row Date & Action Bar ── */}
      <div className="flex items-center justify-between gap-2">
        <div className="flex items-center">
          <button
            ref={dateTriggerRef}
            type="button"
            onClick={() => setIsDatePickerOpen((prev) => !prev)}
            aria-label="Select date"
            aria-expanded={isDatePickerOpen}
            className={`min-h-[38px] px-3.5 py-1.5 rounded-full border text-xs font-semibold flex items-center gap-1.5 cursor-pointer transition-colors duration-150 ${
              isTodaySelected
                ? isDark
                  ? 'bg-zinc-800/90 border-zinc-700 text-cyan-300 hover:bg-zinc-800'
                  : 'bg-cyan-50 border-cyan-200 text-cyan-700 hover:bg-cyan-100/70'
                : isDark
                  ? 'bg-[#10131d] border-zinc-800 text-zinc-200 hover:border-zinc-700'
                  : 'bg-white border-zinc-200 text-zinc-800 hover:bg-zinc-50'
            }`}
          >
            <Calendar className="w-3.5 h-3.5 shrink-0" />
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
            title="Filter & Analytics"
            aria-label="Filter and Analytics"
            className={`h-9 w-9 rounded-full border flex items-center justify-center cursor-pointer transition-colors duration-150 ${
              isDark
                ? 'bg-[#10131d] border-zinc-800 text-zinc-400 hover:text-white hover:bg-zinc-800'
                : 'bg-white border-zinc-200 text-zinc-600 hover:text-zinc-900 hover:bg-zinc-100'
            }`}
          >
            <SlidersHorizontal className="w-4 h-4" />
          </button>

          <button
            type="button"
            onClick={() => onOpenTransactionModal('expense', 0)}
            title="Add Transaction"
            aria-label="Add Transaction"
            className="h-9 w-9 rounded-full bg-cyan-400 hover:bg-cyan-300 active:scale-[0.97] text-zinc-950 flex items-center justify-center cursor-pointer transition-colors duration-150 shadow-sm shadow-cyan-400/25"
          >
            <Plus className="w-4 h-4 stroke-[2.5]" />
          </button>
        </div>
      </div>

      {/* ── 5-Tile Bento Grid (3 + 2): Income / Expenses / Balance + Monthly Budget / Savings ── */}
      <div className="space-y-2 sm:space-y-3">
        {/* Top Row: Income | Expenses | Balance */}
        <div className="grid grid-cols-3 gap-2 sm:gap-3">
          {/* Income */}
          <div className={`px-2.5 py-3 sm:p-4 rounded-2xl border min-w-0 flex flex-col justify-between ${cardSurface}`}>
            <div className="flex items-center gap-1 min-w-0">
              <div className="w-5 h-5 sm:w-7 sm:h-7 rounded-lg sm:rounded-xl bg-emerald-500/15 border border-emerald-500/25 flex items-center justify-center text-emerald-400 shrink-0">
                <ArrowUpRight className="w-3 h-3 sm:w-4 sm:h-4" />
              </div>
              <span
                className={`text-[11px] sm:text-xs font-semibold tracking-tight ${
                  isDark ? 'text-zinc-400' : 'text-zinc-500'
                }`}
              >
                Income
              </span>
            </div>
            <div className="mt-1.5 sm:mt-2.5 text-base sm:text-2xl font-extrabold font-mono tabular-nums tracking-tight text-emerald-400 truncate">
              {displayMoney(monthlyIncome)}
            </div>
          </div>

          {/* Expenses (with integrated razor-thin Expense-vs-Income ratio bar) */}
          <div className={`px-2.5 py-3 sm:p-4 rounded-2xl border min-w-0 flex flex-col justify-between ${cardSurface}`}>
            <div>
              <div className="flex items-center gap-1 min-w-0">
                <div className="w-5 h-5 sm:w-7 sm:h-7 rounded-lg sm:rounded-xl bg-rose-500/15 border border-rose-500/25 flex items-center justify-center text-rose-400 shrink-0">
                  <ArrowDownLeft className="w-3 h-3 sm:w-4 sm:h-4" />
                </div>
                <span
                  className={`text-[11px] sm:text-xs font-semibold tracking-tight ${
                    isDark ? 'text-zinc-400' : 'text-zinc-500'
                  }`}
                >
                  Spent
                </span>
              </div>
              <div className="mt-1.5 sm:mt-2.5 text-base sm:text-2xl font-extrabold font-mono tabular-nums tracking-tight text-rose-400 truncate">
                {displayMoney(monthlyExpense)}
              </div>
            </div>

            <div
              className={`mt-2 w-full h-1 rounded-full overflow-hidden flex ${
                isDark ? 'bg-zinc-800' : 'bg-zinc-200'
              }`}
              title={`Expenses vs Income: ${expenseBarPercent}%`}
              aria-label={`Expense to income ratio ${expenseBarPercent}%`}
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

          {/* Balance */}
          <div className={`px-2.5 py-3 sm:p-4 rounded-2xl border min-w-0 flex flex-col justify-between ${cardSurface}`}>
            <div className="flex items-center gap-1 min-w-0">
              <div className="w-5 h-5 sm:w-7 sm:h-7 rounded-lg sm:rounded-xl bg-cyan-500/15 border border-cyan-500/25 flex items-center justify-center text-cyan-400 shrink-0">
                <Wallet className="w-3 h-3 sm:w-4 sm:h-4" />
              </div>
              <span
                className={`text-[11px] sm:text-xs font-semibold tracking-tight ${
                  isDark ? 'text-zinc-400' : 'text-zinc-500'
                }`}
              >
                Balance
              </span>
            </div>
            <div
              className={`mt-1.5 sm:mt-2.5 text-base sm:text-2xl font-extrabold font-mono tabular-nums tracking-tight truncate ${
                totalBalance >= 0 ? 'text-cyan-400' : 'text-rose-400'
              }`}
            >
              {displayMoney(totalBalance)}
            </div>
          </div>
        </div>

        {/* Second Row: Monthly Budget | Savings */}
        <div className="grid grid-cols-2 gap-2 sm:gap-3">
          {/* Monthly Budget Card */}
          <button
            type="button"
            onClick={() => onSwitchTab('budgets')}
            className={`p-3 sm:p-4 rounded-2xl border text-left cursor-pointer transition-colors duration-150 ${cardSurface} ${
              isDark ? 'hover:border-zinc-700' : 'hover:border-zinc-300'
            }`}
          >
            <div className="flex items-center justify-between gap-1.5">
              <div className="flex items-center gap-1.5 min-w-0">
                <div className="w-6 h-6 sm:w-7 sm:h-7 rounded-lg sm:rounded-xl bg-amber-500/15 border border-amber-500/25 flex items-center justify-center text-amber-400 shrink-0">
                  <Target className="w-3.5 h-3.5 sm:w-4 sm:h-4" />
                </div>
                <span
                  className={`text-[11px] sm:text-xs font-semibold tracking-tight truncate ${
                    isDark ? 'text-zinc-400' : 'text-zinc-500'
                  }`}
                >
                  Budget
                </span>
              </div>
              <ExternalLink className={`w-3.5 h-3.5 shrink-0 ${isDark ? 'text-zinc-500' : 'text-zinc-400'}`} />
            </div>

            <div
              className={`mt-2 text-base sm:text-xl font-extrabold font-mono tabular-nums tracking-tight truncate ${
                budgetDifference < 0 ? 'text-rose-400' : 'text-amber-400'
              }`}
            >
              {displayMoney(budgetDifference)}
            </div>

            <div className="mt-1.5 space-y-1">
              <div
                className={`flex justify-between gap-1 text-[10px] sm:text-[11px] font-mono tabular-nums ${
                  isDark ? 'text-zinc-400' : 'text-zinc-500'
                }`}
              >
                <span className="truncate">{displayMoney(totalBudgetSpent)}</span>
                <span className="truncate">/ {displayMoney(totalBudgetLimit)}</span>
              </div>
              <div className={`w-full h-1.5 rounded-full overflow-hidden ${isDark ? 'bg-zinc-800' : 'bg-zinc-200'}`}>
                <div
                  className={`h-full rounded-full transition-[width] duration-500 ${
                    totalBudgetSpent > totalBudgetLimit ? 'bg-rose-500' : 'bg-amber-400'
                  }`}
                  style={{ width: `${Math.min(100, budgetOverPercentage)}%` }}
                />
              </div>
            </div>
          </button>

          {/* Savings Card */}
          <button
            type="button"
            onClick={() => onSwitchTab('savings')}
            className={`p-3 sm:p-4 rounded-2xl border text-left cursor-pointer transition-colors duration-150 ${cardSurface} ${
              isDark ? 'hover:border-zinc-700' : 'hover:border-zinc-300'
            }`}
          >
            <div className="flex items-center justify-between gap-1.5">
              <div className="flex items-center gap-1.5 min-w-0">
                <div className="w-6 h-6 sm:w-7 sm:h-7 rounded-lg sm:rounded-xl bg-violet-500/15 border border-violet-500/25 flex items-center justify-center text-violet-400 shrink-0">
                  <PiggyBank className="w-3.5 h-3.5 sm:w-4 sm:h-4" />
                </div>
                <span
                  className={`text-[11px] sm:text-xs font-semibold uppercase tracking-wider truncate ${
                    isDark ? 'text-zinc-400' : 'text-zinc-500'
                  }`}
                >
                  Savings
                </span>
              </div>
              <ExternalLink className={`w-3.5 h-3.5 shrink-0 ${isDark ? 'text-zinc-500' : 'text-zinc-400'}`} />
            </div>

            <div className="mt-2 text-base sm:text-xl font-extrabold font-mono tabular-nums tracking-tight text-violet-400 truncate">
              {displayMoney(totalSavings)}
            </div>

            <div className="mt-1.5 space-y-1">
              <div className={`text-[10px] sm:text-[11px] font-mono truncate ${isDark ? 'text-zinc-400' : 'text-zinc-500'}`}>
                {activeSavingsCount} active {activeSavingsCount === 1 ? 'pot' : 'pots'}
              </div>
              <div className={`w-full h-1.5 rounded-full overflow-hidden ${isDark ? 'bg-zinc-800' : 'bg-zinc-200'}`}>
                <div
                  className="h-full rounded-full bg-violet-500 transition-[width] duration-500"
                  style={{ width: `${savingsPercent}%` }}
                />
              </div>
            </div>
          </button>
        </div>

        {/* Compact Goals Strip (shown only when goals exist to avoid mobile scroll bloat) */}
        {goals.length > 0 && (
          <div className={`p-3 sm:p-4 rounded-2xl border ${cardSurface}`}>
            <div className="flex items-center justify-between mb-2">
              <span
                className={`text-[11px] sm:text-xs font-bold uppercase tracking-wider ${
                  isDark ? 'text-zinc-300' : 'text-zinc-700'
                }`}
              >
                Goals
              </span>
              <span className="text-[10px] font-mono font-bold bg-cyan-500/15 text-cyan-400 border border-cyan-500/30 px-2 py-0.5 rounded-full">
                {goals.length} ACTIVE
              </span>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
              {goals.map((g) => (
                <div key={g.id} className="space-y-1">
                  <div className="flex items-center justify-between gap-2 text-[11px]">
                    <span className={`font-medium truncate ${isDark ? 'text-zinc-300' : 'text-zinc-700'}`}>
                      {g.name}
                    </span>
                    <span className="font-mono tabular-nums text-[10px] text-zinc-400 shrink-0">
                      {displayMoney(g.current)} / {displayMoney(g.target)}
                    </span>
                  </div>
                  <div className={`w-full h-1.5 rounded-full overflow-hidden ${isDark ? 'bg-zinc-800' : 'bg-zinc-200'}`}>
                    <div
                      className={`h-full rounded-full transition-[width] duration-500 ${g.color}`}
                      style={{ width: `${g.percent}%` }}
                    />
                  </div>
                </div>
              ))}
            </div>
          </div>
        )}
      </div>

      {/* ── Tier 3: Recent Transactions (Full Width; Donut Chart moved to Analytics) ── */}
      <div className={`rounded-2xl sm:rounded-3xl p-4 sm:p-6 border ${cardSurface}`}>
        <div className="flex items-center justify-between mb-4">
          <h3 className="text-sm font-bold tracking-tight">Recent Transactions</h3>

          <button
            type="button"
            onClick={() => onSwitchTab('ledger')}
            className="text-xs text-cyan-400 hover:text-cyan-300 font-medium flex items-center space-x-1 cursor-pointer"
          >
            <span>View full ledger</span>
            <ExternalLink className="w-3 h-3" />
          </button>
        </div>

        <div className="space-y-2.5">
          {recentTransactions.length === 0 ? (
            <div className={`py-10 text-center space-y-2 ${isDark ? 'text-zinc-500' : 'text-zinc-400'}`}>
              <Wallet className="w-8 h-8 text-zinc-600 mx-auto" />
              <p className="text-xs">No transactions recorded yet</p>
              <button
                type="button"
                onClick={() => onOpenTransactionModal('expense')}
                className="text-cyan-400 hover:text-cyan-300 text-xs font-semibold cursor-pointer"
              >
                + Add First Transaction
              </button>
            </div>
          ) : (
            recentTransactions.map((tx) => {
              const categoryStyle = getCategoryStyle(tx.category);
              const Icon = categoryStyle.icon;
              const isIncome = tx.type === 'income';
              const isExpanded = expandedTxId === tx.id;
              const txTitle = tx.payee || tx.description || tx.category;

              return (
                <div
                  key={tx.id}
                  className={`flex items-center justify-between p-3 rounded-2xl border transition-colors duration-150 ${
                    isDark
                      ? 'bg-zinc-900/50 border-zinc-800/60 hover:bg-zinc-900 hover:border-zinc-700'
                      : 'bg-zinc-50 border-zinc-200/80 hover:bg-zinc-100 hover:border-zinc-300'
                  }`}
                >
                  <div className="flex items-center space-x-3 min-w-0">
                    <div
                      className={`w-9 h-9 sm:w-10 sm:h-10 rounded-full flex items-center justify-center shrink-0 border ${categoryStyle.lightBg} ${categoryStyle.darkBg}`}
                    >
                      <Icon className="w-4 h-4 sm:w-5 sm:h-5" />
                    </div>

                    <div className="min-w-0">
                      <div className="flex flex-wrap items-center gap-1.5 min-w-0">
                        <button
                          type="button"
                          onClick={() => setExpandedTxId((prev) => (prev === tx.id ? null : tx.id))}
                          aria-expanded={isExpanded}
                          title="Click to toggle category"
                          className={`text-left text-xs font-semibold truncate cursor-pointer transition-colors duration-150 ${
                            isDark
                              ? 'text-zinc-200 hover:text-cyan-300'
                              : 'text-zinc-800 hover:text-cyan-700'
                          }`}
                        >
                          {txTitle}
                        </button>

                        {isExpanded && tx.category && (
                          <span
                            className={`td-badge-enter inline-flex items-center px-2 py-0.5 rounded-full text-[10px] font-semibold border shrink-0 ${categoryStyle.lightBg} ${categoryStyle.darkBg}`}
                          >
                            {tx.category}
                          </span>
                        )}
                      </div>
                      <div className="text-[10px] text-zinc-500 font-mono truncate">
                        {tx.accountName || 'Cash'}
                      </div>
                    </div>
                  </div>

                  <div className="text-right shrink-0 ml-2">
                    <div
                      className={`text-xs font-mono tabular-nums font-bold ${
                        isIncome ? 'text-emerald-400' : isDark ? 'text-zinc-200' : 'text-zinc-900'
                      }`}
                    >
                      {hideBalances ? '••••••' : `${isIncome ? '+' : '-'}${formatCurrency(tx.amount, currency)}`}
                    </div>
                    <div className="text-[10px] text-zinc-500 font-mono">
                      {new Date(tx.date || tx.createdAt).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })}
                    </div>
                  </div>
                </div>
              );
            })
          )}
        </div>
      </div>

    </div>
  );
};
