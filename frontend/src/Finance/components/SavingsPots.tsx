import React, { useState } from 'react';
import {
  PiggyBank,
  ArrowDownLeft,
  ArrowUpRight,
  Trash2,
  Calendar,
  ChevronDown,
  ChevronUp,
  Sparkles,
  Pencil,
} from 'lucide-react';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { cx } from '@/utils/cx';
import type { SavingsPot, SavingsResponse } from '../types';
import { formatCurrency, useDeleteSavingsPot } from '../hooks/useFinance';

interface SavingsPotsProps {
  savingsData?: SavingsResponse;
  isLoading: boolean;
  currency: string;
  onOpenCreateSavingsModal: () => void;
  onEditSavingsPot?: (pot: SavingsPot) => void;
  onOpenActionModal: (pot: SavingsPot, action: 'deposit' | 'withdraw') => void;
}

export const SavingsPots: React.FC<SavingsPotsProps> = ({
  savingsData,
  isLoading,
  currency,
  onEditSavingsPot,
  onOpenActionModal,
}) => {
  const [expandedPotId, setExpandedPotId] = useState<string | null>(null);
  const deletePotMutation = useDeleteSavingsPot();

  const pots = savingsData?.savings ?? [];
  const summary = savingsData?.summary;
  const totalSaved = summary?.totalSaved ?? 0;
  const totalTarget = summary?.totalTarget ?? 0;
  const overallProgress = Math.min(100, Math.max(0, summary?.overallProgress ?? 0));
  const activeCount = summary?.activePotsCount ?? pots.length;

  const handleDelete = async (id: string, name: string) => {
    if (window.confirm(`Are you sure you want to delete "${name}" and all its transaction logs?`)) {
      await deletePotMutation.mutateAsync(id);
    }
  };

  const toggleExpand = (id: string) => {
    setExpandedPotId((prev) => (prev === id ? null : id));
  };

  return (
    <div className="grid grid-cols-1 lg:grid-cols-12 gap-5 items-start">
      {/* ── Compact Satin Emerald/Teal Glass Summary Card (Left 4 cols on Laptop) ── */}
      <SpotlightCard
        spotlightColor="rgba(20, 184, 166, 0.16)"
        className="lg:col-span-4 finance-glass-card rounded-3xl border border-teal-500/20 bg-linear-to-br from-teal-500/10 via-transparent to-emerald-500/6 p-5 space-y-4"
      >
        <div className="flex items-start justify-between gap-3">
          <div className="min-w-0">
            <div className="flex items-center gap-2 text-caption-1-medium text-teal-700 dark:text-teal-300">
              <span className="inline-flex size-6 items-center justify-center rounded-lg bg-teal-500/15">
                <PiggyBank className="size-3.5" aria-hidden />
              </span>
              <span>Total Saved</span>
            </div>
            <div className="mt-2 font-mono text-title-1-bold text-text-primary tabular-nums tracking-tight">
              <FlipCounter value={formatCurrency(totalSaved, currency)} />
            </div>
          </div>

          {activeCount > 0 && (
            <span className="rounded-full border border-teal-500/25 bg-teal-500/12 px-2.5 py-0.5 text-[11px] font-semibold text-teal-700 dark:text-teal-300 tabular-nums shrink-0">
              {activeCount} {activeCount === 1 ? 'pot' : 'pots'}
            </span>
          )}
        </div>

        <div className="space-y-2">
          <div className="h-2 w-full rounded-full bg-background-tertiary-default overflow-hidden">
            <div
              className="h-full rounded-full bg-linear-to-r from-teal-500 to-emerald-500 transition-[width] duration-500 ease-out"
              style={{ width: `${overallProgress}%` }}
            />
          </div>

          <div className="flex items-center justify-between text-caption-1-regular text-text-secondary tabular-nums">
            <span>
              Target{' '}
              <strong className="font-mono text-text-primary">
                {formatCurrency(totalTarget, currency)}
              </strong>
            </span>
            <span className="font-mono font-semibold text-teal-600 dark:text-teal-400">
              {overallProgress}% reached
            </span>
          </div>
        </div>
      </SpotlightCard>

      {/* ── Savings Pots Grid (Right 8 cols on Laptop) ── */}
      <div className="lg:col-span-8">
      {isLoading ? (
        <div className="grid grid-cols-1 md:grid-cols-2 gap-3.5">
          {[0, 1].map((idx) => (
            <div
              key={idx}
              className="h-44 rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card animate-pulse motion-reduce:animate-none space-y-3"
            >
              <div className="flex items-center justify-between">
                <div className="h-4 w-32 rounded-md bg-background-secondary-default" />
                <div className="h-5 w-16 rounded-full bg-background-secondary-default" />
              </div>
              <div className="h-7 w-28 rounded-md bg-background-secondary-default" />
              <div className="h-2 w-full rounded-full bg-background-secondary-default" />
            </div>
          ))}
        </div>
      ) : pots.length === 0 ? (
        <div className="finance-glass-card rounded-3xl border px-5 py-7 text-center space-y-2.5">
          <div className="mx-auto size-10 rounded-2xl bg-background-secondary-default border border-separator-border flex items-center justify-center text-emerald-600 dark:text-emerald-400">
            <PiggyBank className="size-4.5" aria-hidden />
          </div>
          <h3 className="text-body-semibold text-text-primary">No savings pots yet</h3>
          <p className="text-caption-1-regular text-text-secondary max-w-xs mx-auto">
            Tap + below to create a dedicated reserve for emergencies, travel, or gear.
          </p>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 gap-3.5">
          {pots.map((pot) => {
            const isExpanded = expandedPotId === pot.id;
            const progress = Math.min(100, Math.max(0, pot.progressPercentage));
            const isFunded = progress >= 100;

            return (
              <article
                key={pot.id}
                className="td-card-interactive finance-glass-card rounded-2xl border p-4 hover:border-border-button-hover flex flex-col justify-between gap-3.5"
              >
                <div className="flex items-start justify-between gap-3">
                  <div className="min-w-0 space-y-1">
                    <div className="flex flex-wrap items-center gap-2">
                      <h3 className="text-body-semibold text-text-primary truncate">
                        {pot.name}
                      </h3>
                      {isFunded && (
                        <span className="inline-flex items-center gap-1 rounded-full bg-emerald-500/12 border border-emerald-500/25 px-2 py-0.5 text-[11px] font-semibold text-emerald-700 dark:text-emerald-300">
                          <Sparkles className="size-3" />
                          <span>Funded</span>
                        </span>
                      )}
                    </div>

                    <div className="flex flex-wrap items-center gap-2 text-caption-1-regular text-text-secondary">
                      <span>{pot.category || 'Savings'}</span>
                      {pot.deadlineDate && (
                        <span className="inline-flex items-center gap-1 rounded-full bg-background-secondary-default border border-separator-border px-2 py-0.5 text-[11px] font-medium tabular-nums">
                          <Calendar className="size-3 text-text-tertiary" />
                          <span>{pot.deadlineDate}</span>
                        </span>
                      )}
                    </div>
                  </div>

                  <div className="flex items-center gap-1 shrink-0">
                    {onEditSavingsPot && (
                      <button
                        type="button"
                        onClick={() => onEditSavingsPot(pot)}
                        aria-label={`Edit ${pot.name}`}
                        title={`Edit ${pot.name}`}
                        className="min-h-8 min-w-8 rounded-xl flex items-center justify-center text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer shrink-0"
                      >
                        <Pencil className="size-3.5" aria-hidden />
                      </button>
                    )}

                    <button
                      type="button"
                      onClick={() => handleDelete(pot.id, pot.name)}
                      disabled={deletePotMutation.isPending}
                      aria-label={`Delete ${pot.name}`}
                      title={`Delete ${pot.name}`}
                      className="min-h-8 min-w-8 rounded-xl flex items-center justify-center text-text-tertiary hover:text-status-rose-text hover:bg-status-rose-background transition-colors cursor-pointer shrink-0 disabled:opacity-50"
                    >
                      <Trash2 className="size-3.5" />
                    </button>
                  </div>
                </div>

                <div className="space-y-2">
                  <div className="flex items-baseline justify-between gap-2">
                    <span className="font-mono text-title-3-bold text-text-primary tabular-nums tracking-tight">
                      {formatCurrency(pot.currentAmount, currency)}
                    </span>
                    <span className="text-caption-1-regular text-text-secondary tabular-nums shrink-0">
                      of {formatCurrency(pot.targetAmount, currency)}
                    </span>
                  </div>

                  <div
                    role="progressbar"
                    aria-valuenow={progress}
                    aria-valuemin={0}
                    aria-valuemax={100}
                    aria-label={`${pot.name} savings progress`}
                    className="h-1.5 w-full rounded-full bg-background-secondary-default overflow-hidden"
                  >
                    <div
                      className="h-full rounded-full bg-emerald-500 transition-[width] duration-500 ease-out motion-reduce:transition-none"
                      style={{ width: `${progress}%` }}
                    />
                  </div>

                  <div className="flex items-center justify-between text-caption-1-regular text-text-secondary tabular-nums">
                    <span className="font-medium">{pot.progressPercentage}% saved</span>
                    <span>
                      {isFunded
                        ? 'Target reached'
                        : `${formatCurrency(pot.remainingTarget, currency)} left`}
                    </span>
                  </div>
                </div>

                <div className="pt-2.5 border-t border-separator-border flex items-center justify-between gap-2">
                  <div className="flex items-center gap-2">
                    <button
                      type="button"
                      onClick={() => onOpenActionModal(pot, 'deposit')}
                      className="td-pressable min-h-9 px-3 py-1 rounded-full bg-emerald-600 hover:bg-emerald-700 text-text-white text-caption-1-semibold inline-flex items-center gap-1 transition-colors cursor-pointer shadow-xs"
                    >
                      <ArrowDownLeft className="size-3.5 shrink-0" />
                      <span>Deposit</span>
                    </button>

                    <button
                      type="button"
                      onClick={() => onOpenActionModal(pot, 'withdraw')}
                      disabled={pot.currentAmount <= 0}
                      className="td-pressable min-h-9 px-3 py-1 rounded-full bg-background-secondary-default hover:bg-background-secondary-hover disabled:opacity-45 disabled:cursor-not-allowed text-text-primary border border-border-button-default text-caption-1-semibold inline-flex items-center gap-1 transition-colors cursor-pointer"
                    >
                      <ArrowUpRight className="size-3.5 shrink-0" />
                      <span>Withdraw</span>
                    </button>
                  </div>

                  {pot.transactions && pot.transactions.length > 0 && (
                    <button
                      type="button"
                      onClick={() => toggleExpand(pot.id)}
                      aria-expanded={isExpanded}
                      className="min-h-9 px-2.5 py-1 rounded-full text-caption-1-medium text-text-secondary hover:text-text-primary hover:bg-background-secondary-default inline-flex items-center gap-1 transition-colors cursor-pointer tabular-nums"
                    >
                      <span>{pot.transactions.length} logs</span>
                      {isExpanded ? (
                        <ChevronUp className="size-3.5" />
                      ) : (
                        <ChevronDown className="size-3.5" />
                      )}
                    </button>
                  )}
                </div>

                {isExpanded && pot.transactions && (
                  <div className="td-section-collapse pt-2.5 border-t border-separator-border space-y-2">
                    <div className="text-[11px] font-semibold uppercase tracking-wider text-text-tertiary">
                      Activity History
                    </div>
                    <div className="max-h-44 overflow-y-auto space-y-1.5 pr-1">
                      {pot.transactions.map((tx) => {
                        const isDeposit = tx.type === 'deposit';
                        return (
                          <div
                            key={tx.id}
                            className="px-3 py-2 rounded-xl bg-background-secondary-default border border-separator-border text-xs flex items-center justify-between gap-2"
                          >
                            <div className="flex items-center gap-2 min-w-0">
                              <span
                                className={cx(
                                  'size-2 rounded-full shrink-0',
                                  isDeposit ? 'bg-emerald-500' : 'bg-rose-500'
                                )}
                              />
                              <span className="text-text-primary truncate font-medium">
                                {tx.description || (isDeposit ? 'Deposit' : 'Withdrawal')}
                              </span>
                              <span className="text-text-tertiary text-[11px] tabular-nums shrink-0">
                                {tx.date}
                              </span>
                            </div>
                            <span
                              className={cx(
                                'font-mono font-semibold tabular-nums shrink-0',
                                isDeposit
                                  ? 'text-emerald-600 dark:text-emerald-400'
                                  : 'text-rose-600 dark:text-rose-400'
                              )}
                            >
                              {isDeposit ? '+' : '-'}
                              {formatCurrency(tx.amount, currency)}
                            </span>
                          </div>
                        );
                      })}
                    </div>
                  </div>
                )}
              </article>
            );
          })}
        </div>
      )}
      </div>
    </div>
  );
};
