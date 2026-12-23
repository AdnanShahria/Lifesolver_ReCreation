import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Wallet,
  ArrowUpRight,
  ArrowDownLeft,
  ChevronRight,
  Percent,
} from 'lucide-react';
import { useLedger, formatCurrency, useFinanceCurrency } from '../Finance/hooks/useFinance';
import { TransactionModal } from '../Finance/components/modals/TransactionModal';

interface ExecutiveFinanceWidgetProps {
  theme?: 'dark' | 'light';
}

export const ExecutiveFinanceWidget: React.FC<ExecutiveFinanceWidgetProps> = () => {
  const navigate = useNavigate();
  const [currency] = useFinanceCurrency();
  const { data: ledgerData, isLoading } = useLedger();

  const [modalOpen, setModalOpen] = useState(false);
  const [modalType, setModalType] = useState<'income' | 'expense'>('expense');

  const summary = ledgerData?.summary;
  const totalBalance = summary?.totalBalance ?? 0;
  const monthlyIncome = summary?.monthlyIncome ?? 0;
  const monthlyExpense = summary?.monthlyExpense ?? 0;
  const netSavingsRate = summary?.netSavingsRate ?? 0;

  const handleOpenModal = (type: 'income' | 'expense') => {
    setModalType(type);
    setModalOpen(true);
  };

  return (
    <>
      <div className="rounded-2xl p-5 sm:p-6 border border-border-button-default bg-background-primary-default shadow-card relative overflow-hidden transition-colors space-y-5 font-sans">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
          <div className="flex items-center space-x-3">
            <div className="size-10 rounded-xl bg-emerald-500/12 border border-emerald-500/25 flex items-center justify-center text-emerald-500 shrink-0">
              <Wallet className="size-5" />
            </div>
            <div>
              <div className="flex items-center flex-wrap gap-2">
                <span className="text-sm font-bold text-text-primary">
                  Finance &amp; Cashflow
                </span>
                <span className="text-[10px] font-mono px-2 py-0.5 rounded-full bg-emerald-500/12 text-emerald-600 dark:text-emerald-400 border border-emerald-500/25">
                  Live
                </span>
              </div>
              <p className="text-xs text-text-secondary mt-0.5">
                Balances, monthly inflow &amp; outflow, and savings rate from your real transactions.
              </p>
            </div>
          </div>

          <div className="flex flex-wrap items-center gap-2 shrink-0">
            <button
              type="button"
              onClick={() => handleOpenModal('income')}
              className="td-pressable min-h-10 px-3.5 py-2 rounded-xl bg-emerald-500/12 hover:bg-emerald-500/20 text-emerald-600 dark:text-emerald-400 border border-emerald-500/25 text-xs font-semibold flex items-center gap-1.5 cursor-pointer"
            >
              <ArrowDownLeft className="size-3.5" />
              <span>+ Income</span>
            </button>

            <button
              type="button"
              onClick={() => handleOpenModal('expense')}
              className="td-pressable min-h-10 px-3.5 py-2 rounded-xl bg-rose-500/12 hover:bg-rose-500/20 text-rose-600 dark:text-rose-400 border border-rose-500/25 text-xs font-semibold flex items-center gap-1.5 cursor-pointer"
            >
              <ArrowUpRight className="size-3.5" />
              <span>- Expense</span>
            </button>

            <button
              type="button"
              onClick={() => navigate('/finance')}
              className="td-pressable min-h-10 px-4 py-2 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-semibold flex items-center gap-1.5 shadow-xs cursor-pointer"
            >
              <span>Open Finance</span>
              <ChevronRight className="size-4" />
            </button>
          </div>
        </div>

        {/* ── Balance & Metrics Grid ── */}
        <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 pt-4 border-t border-separator-border">
          <div className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-3">
            <div className="text-[11px] font-mono uppercase tracking-wider text-text-secondary">
              Liquid Balance
            </div>
            <div className="text-lg sm:text-xl font-bold font-mono tabular-nums text-text-primary mt-1 truncate">
              {isLoading ? '—' : formatCurrency(totalBalance, currency)}
            </div>
          </div>

          <div className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-3">
            <div className="text-[11px] font-mono uppercase tracking-wider text-text-secondary">
              Monthly Inflow
            </div>
            <div className="text-base sm:text-lg font-bold font-mono tabular-nums text-emerald-600 dark:text-emerald-400 mt-1 truncate">
              {isLoading ? '—' : `+${formatCurrency(monthlyIncome, currency)}`}
            </div>
          </div>

          <div className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-3">
            <div className="text-[11px] font-mono uppercase tracking-wider text-text-secondary">
              Monthly Outflow
            </div>
            <div className="text-base sm:text-lg font-bold font-mono tabular-nums text-rose-600 dark:text-rose-400 mt-1 truncate">
              {isLoading ? '—' : `-${formatCurrency(monthlyExpense, currency)}`}
            </div>
          </div>

          <div className="rounded-xl border border-separator-border bg-background-secondary-default/55 p-3">
            <div className="text-[11px] font-mono uppercase tracking-wider text-text-secondary">
              Savings Rate
            </div>
            <div className="text-base sm:text-lg font-bold font-mono tabular-nums text-accent-600 dark:text-accent-400 mt-1 flex items-center gap-1">
              <Percent className="size-3.5" />
              <span>{isLoading ? '—' : `${netSavingsRate}%`}</span>
            </div>
          </div>
        </div>
      </div>

      <TransactionModal
        isOpen={modalOpen}
        onClose={() => setModalOpen(false)}
        defaultType={modalType}
      />
    </>
  );
};
