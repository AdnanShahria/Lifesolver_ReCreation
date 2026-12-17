import React, { useMemo, useState } from 'react';
import {
  HandCoins,
  ArrowDownLeft,
  ArrowUpRight,
  Trash2,
  Calendar,
  Phone,
  Pencil,
} from 'lucide-react';
import {
  SegmentedControl,
  SegmentedControlItem,
} from '@/components/base/segmented-control/segmented-control';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { cx } from '@/utils/cx';
import type { Loan, LoansResponse } from '../types';
import { formatCurrency, useDeleteLoan } from '../hooks/useFinance';

interface LoansTrackerProps {
  loansData?: LoansResponse;
  isLoading: boolean;
  currency: string;
  onOpenCreateLoanModal: () => void;
  onEditLoan?: (loan: Loan) => void;
  onOpenRepayModal: (loan: Loan) => void;
}

function getInitials(name: string): string {
  const parts = name.trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return '?';
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return `${parts[0][0]}${parts[parts.length - 1][0]}`.toUpperCase();
}

export const LoansTracker: React.FC<LoansTrackerProps> = ({
  loansData,
  isLoading,
  currency,
  onEditLoan,
  onOpenRepayModal,
}) => {
  const deleteLoanMutation = useDeleteLoan();
  const [filterType, setFilterType] = useState<'all' | 'given' | 'taken'>('all');

  const loans = loansData?.loans ?? [];
  const summary = loansData?.summary;

  const { givenLoans, takenLoans, visibleLoans } = useMemo(() => {
    const given: Loan[] = [];
    const taken: Loan[] = [];
    for (const loan of loans) {
      if (loan.type === 'given') given.push(loan);
      else if (loan.type === 'taken') taken.push(loan);
    }
    const visible =
      filterType === 'given' ? given : filterType === 'taken' ? taken : loans;
    return { givenLoans: given, takenLoans: taken, visibleLoans: visible };
  }, [loans, filterType]);

  const handleDelete = async (id: string, person: string) => {
    if (window.confirm(`Delete loan record for "${person}"?`)) {
      await deleteLoanMutation.mutateAsync(id);
    }
  };

  const netDebt = summary?.netDebt ?? 0;

  return (
    <div className="space-y-4">
      {/* ── Compact Single-Strip 3-Metric Glass Summary ── */}
      <SpotlightCard
        spotlightColor="rgba(99, 102, 241, 0.14)"
        className="finance-glass-card rounded-3xl border bg-linear-to-br from-emerald-500/[0.03] via-transparent to-rose-500/[0.03] overflow-hidden"
      >
        <div className="grid grid-cols-3 divide-x divide-separator-border">
          <div className="min-w-0 px-3.5 py-3 sm:px-5 sm:py-4">
            <div className="text-caption-1-medium text-text-secondary">Lent</div>
            <div className="mt-1 font-mono text-body-semibold sm:text-title-3-semibold text-emerald-600 dark:text-emerald-400 tabular-nums truncate">
              <FlipCounter
                value={`+${formatCurrency(summary?.totalReceivable ?? 0, currency)}`}
              />
            </div>
          </div>

          <div className="min-w-0 px-3.5 py-3 sm:px-5 sm:py-4">
            <div className="text-caption-1-medium text-text-secondary">Borrowed</div>
            <div className="mt-1 font-mono text-body-semibold sm:text-title-3-semibold text-rose-600 dark:text-rose-400 tabular-nums truncate">
              <FlipCounter
                value={`-${formatCurrency(summary?.totalPayable ?? 0, currency)}`}
              />
            </div>
          </div>

          <div className="min-w-0 px-3.5 py-3 sm:px-5 sm:py-4">
            <div className="text-caption-1-medium text-text-secondary">Net</div>
            <div
              className={cx(
                'mt-1 font-mono text-body-semibold sm:text-title-3-semibold tabular-nums truncate',
                netDebt <= 0
                  ? 'text-emerald-600 dark:text-emerald-400'
                  : 'text-rose-600 dark:text-rose-400'
              )}
            >
              <FlipCounter value={formatCurrency(netDebt, currency)} />
            </div>
          </div>
        </div>
      </SpotlightCard>

      {/* ── Portfolio Content ── */}
      {isLoading ? (
        <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
          {[0, 1].map((idx) => (
            <div
              key={idx}
              className="h-44 rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card animate-pulse motion-reduce:animate-none space-y-3"
            >
              <div className="flex justify-between">
                <div className="h-4 w-32 rounded-md bg-background-secondary-default" />
                <div className="h-5 w-16 rounded-full bg-background-secondary-default" />
              </div>
              <div className="h-7 w-28 rounded-md bg-background-secondary-default" />
              <div className="h-2 w-full rounded-full bg-background-secondary-default" />
            </div>
          ))}
        </div>
      ) : loans.length === 0 ? (
        <div className="finance-glass-card rounded-3xl border px-5 py-7 text-center space-y-2.5">
          <div className="mx-auto size-10 rounded-2xl bg-background-secondary-default border border-separator-border flex items-center justify-center text-indigo-500">
            <HandCoins className="size-4.5" aria-hidden />
          </div>
          <h3 className="text-body-semibold text-text-primary">No loan records yet</h3>
          <p className="text-caption-1-regular text-text-secondary max-w-xs mx-auto">
            Tap + below to track lent or borrowed funds without skewing cash flow.
          </p>
        </div>
      ) : (
        <div className="space-y-3.5">
          <div className="flex items-center justify-between gap-2">
            <SegmentedControl
              aria-label="Filter loans by direction"
              selectedKeys={[filterType]}
              onSelectionChange={(keys) => {
                const next = Array.from(keys)[0] as 'all' | 'given' | 'taken' | undefined;
                if (next) setFilterType(next);
              }}
            >
              <SegmentedControlItem id="all">All ({loans.length})</SegmentedControlItem>
              <SegmentedControlItem id="given">Lent ({givenLoans.length})</SegmentedControlItem>
              <SegmentedControlItem id="taken">
                Borrowed ({takenLoans.length})
              </SegmentedControlItem>
            </SegmentedControl>
          </div>

          {visibleLoans.length === 0 ? (
            <div className="rounded-2xl border border-separator-border bg-background-primary-default p-6 text-center text-caption-1-regular text-text-secondary shadow-card">
              {filterType === 'given'
                ? 'No money lent out currently.'
                : 'Zero borrowed debt. Completely debt-free.'}
            </div>
          ) : (
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3.5">
              {visibleLoans.map((loan) => (
                <LoanCard
                  key={loan.id}
                  loan={loan}
                  currency={currency}
                  isDeleting={deleteLoanMutation.isPending}
                  onEdit={onEditLoan ? () => onEditLoan(loan) : undefined}
                  onRepay={() => onOpenRepayModal(loan)}
                  onDelete={() => handleDelete(loan.id, loan.personName)}
                />
              ))}
            </div>
          )}
        </div>
      )}
    </div>
  );
};

// ── Sub-component: LoanCard ───────────────────────────────────────

interface LoanCardProps {
  loan: Loan;
  currency: string;
  isDeleting?: boolean;
  onEdit?: () => void;
  onRepay: () => void;
  onDelete: () => void;
}

const LoanCard: React.FC<LoanCardProps> = React.memo(
  ({ loan, currency, isDeleting = false, onEdit, onRepay, onDelete }) => {
    const isSettled = loan.status === 'settled';
    const isOverdue = loan.status === 'overdue';
    const isGiven = loan.type === 'given';
    const progress = Math.min(100, Math.max(0, loan.progressPercent));

    return (
      <article
        className={cx(
          'td-card-interactive finance-glass-card rounded-2xl border p-4 space-y-3',
          isSettled
            ? 'opacity-80'
            : isOverdue
              ? 'border-rose-500/40'
              : 'hover:border-border-button-hover'
        )}
      >
        <div className="flex items-start justify-between gap-3">
          <div className="flex items-start gap-3 min-w-0">
            <span
              aria-hidden="true"
              className={cx(
                'size-9 rounded-xl text-xs font-bold flex items-center justify-center shrink-0 border',
                isGiven
                  ? 'bg-emerald-500/12 text-emerald-700 dark:text-emerald-300 border-emerald-500/20'
                  : 'bg-rose-500/12 text-rose-700 dark:text-rose-300 border-rose-500/20'
              )}
            >
              {getInitials(loan.personName)}
            </span>

            <div className="min-w-0 space-y-1">
              <div className="flex flex-wrap items-center gap-1.5">
                <h3 className="text-body-semibold text-text-primary truncate">
                  {loan.personName}
                </h3>
                <span
                  className={cx(
                    'inline-flex items-center gap-0.5 rounded-full px-2 py-0.5 text-[11px] font-semibold',
                    isGiven
                      ? 'bg-emerald-500/10 text-emerald-700 dark:text-emerald-300'
                      : 'bg-rose-500/10 text-rose-700 dark:text-rose-300'
                  )}
                >
                  {isGiven ? (
                    <ArrowDownLeft className="size-3" />
                  ) : (
                    <ArrowUpRight className="size-3" />
                  )}
                  <span>{isGiven ? 'Lent' : 'Borrowed'}</span>
                </span>
                <span
                  className={cx(
                    'rounded-full px-2 py-0.5 text-[11px] font-semibold',
                    isSettled
                      ? 'bg-status-lime-background text-status-lime-text'
                      : isOverdue
                        ? 'bg-status-rose-background text-status-rose-text'
                        : 'bg-background-secondary-default text-text-secondary border border-separator-border'
                  )}
                >
                  {isSettled ? 'Settled' : isOverdue ? 'Overdue' : 'Active'}
                </span>
              </div>

              {(loan.contactInfo || loan.dueDate) && (
                <div className="flex flex-wrap items-center gap-3 text-caption-1-regular text-text-secondary">
                  {loan.contactInfo && (
                    <span className="inline-flex items-center gap-1 min-w-0">
                      <Phone className="size-3 text-text-tertiary shrink-0" />
                      <span className="truncate">{loan.contactInfo}</span>
                    </span>
                  )}
                  {loan.dueDate && (
                    <span className="inline-flex items-center gap-1 tabular-nums shrink-0">
                      <Calendar className="size-3 text-text-tertiary shrink-0" />
                      <span>Due {loan.dueDate}</span>
                    </span>
                  )}
                </div>
              )}
            </div>
          </div>

          <div className="flex items-center gap-1 shrink-0">
            {onEdit && (
              <button
                type="button"
                onClick={onEdit}
                aria-label={`Edit loan for ${loan.personName}`}
                title={`Edit loan for ${loan.personName}`}
                className="min-h-8 min-w-8 rounded-xl flex items-center justify-center text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer shrink-0"
              >
                <Pencil className="size-3.5" aria-hidden />
              </button>
            )}

            <button
              type="button"
              onClick={onDelete}
              disabled={isDeleting}
              aria-label={`Delete loan for ${loan.personName}`}
              title={`Delete loan for ${loan.personName}`}
              className="min-h-8 min-w-8 rounded-xl flex items-center justify-center text-text-tertiary hover:text-status-rose-text hover:bg-status-rose-background transition-colors cursor-pointer shrink-0 disabled:opacity-50"
            >
              <Trash2 className="size-3.5" />
            </button>
          </div>
        </div>

        {loan.notes && (
          <p className="text-caption-1-regular text-text-secondary bg-background-secondary-default px-3 py-2 rounded-xl border border-separator-border">
            {loan.notes}
          </p>
        )}

        <div className="pt-2.5 border-t border-separator-border space-y-2">
          <div className="flex items-baseline justify-between gap-2">
            <div>
              <div className="text-[11px] font-medium text-text-secondary">Remaining</div>
              <div
                className={cx(
                  'font-mono text-title-3-bold tabular-nums tracking-tight',
                  isSettled
                    ? 'text-text-secondary'
                    : isGiven
                      ? 'text-emerald-600 dark:text-emerald-400'
                      : 'text-rose-600 dark:text-rose-400'
                )}
              >
                {formatCurrency(loan.remainingAmount, currency)}
              </div>
            </div>

            <div className="text-right text-caption-1-regular text-text-secondary tabular-nums space-y-0.5">
              <div>Total {formatCurrency(loan.principalAmount, currency)}</div>
              <div className="text-[11px] text-text-tertiary">
                Repaid {formatCurrency(loan.paidAmount, currency)} ({progress}%)
              </div>
            </div>
          </div>

          <div
            role="progressbar"
            aria-valuenow={progress}
            aria-valuemin={0}
            aria-valuemax={100}
            aria-label={`Repayment progress for ${loan.personName}`}
            className="h-1.5 w-full rounded-full bg-background-secondary-default overflow-hidden"
          >
            <div
              className={cx(
                'h-full rounded-full transition-[width] duration-500 ease-out motion-reduce:transition-none bg-linear-to-r',
                isSettled || isGiven ? 'from-emerald-400 to-teal-500' : 'from-rose-400 to-rose-600'
              )}
              style={{ width: `${progress}%` }}
            />
          </div>
        </div>

        {!isSettled && (
          <div className="pt-0.5">
            <button
              type="button"
              onClick={onRepay}
              className="td-pressable w-full min-h-9.5 px-4 py-1.5 rounded-xl bg-background-secondary-default hover:bg-background-secondary-hover border border-border-button-default text-text-primary text-caption-1-semibold flex items-center justify-center gap-2 transition-colors cursor-pointer"
            >
              <HandCoins className="size-3.5 text-accent-600 dark:text-accent-400 shrink-0" />
              <span>Record Repayment</span>
            </button>
          </div>
        )}
      </article>
    );
  }
);
