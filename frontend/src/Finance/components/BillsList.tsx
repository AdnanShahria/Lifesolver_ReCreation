import React from 'react';
import {
  CreditCard,
  Plus,
  CheckCircle2,
  AlertCircle,
  Clock,
  Trash2,
  Zap,
  Repeat,
  Calendar,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import type { Bill, BillsResponse } from '../types';
import { formatCurrency, usePayBill, useDeleteBill } from '../hooks/useFinance';
import { getBillExtendedMeta } from '../utils/financeCustomMeta';

interface BillsListProps {
  billsData?: BillsResponse;
  isLoading: boolean;
  currency: string;
  onOpenCreateBillModal: () => void;
}

function getDueBadge(bill: Bill): {
  label: string;
  toneClass: string;
  icon: React.ReactNode;
} {
  if (bill.status === 'paid') {
    return {
      label: 'Paid',
      toneClass: 'bg-status-lime-background text-status-lime-text',
      icon: <CheckCircle2 className="size-3 shrink-0" />,
    };
  }
  if (bill.isOverdue || bill.status === 'overdue') {
    return {
      label: 'Overdue',
      toneClass: 'bg-status-rose-background text-status-rose-text',
      icon: <AlertCircle className="size-3 shrink-0" />,
    };
  }
  if (bill.daysRemaining <= 3) {
    return {
      label: 'Due soon',
      toneClass: 'bg-status-yellow-background text-status-yellow-text',
      icon: <Clock className="size-3 shrink-0" />,
    };
  }
  return {
    label: `${bill.daysRemaining}d left`,
    toneClass: 'bg-background-secondary-default text-text-secondary border border-separator-border',
    icon: <Clock className="size-3 shrink-0 text-text-tertiary" />,
  };
}

function getCountdownText(bill: Bill): string {
  if (bill.status === 'paid') return 'Paid for current cycle';
  if (bill.isOverdue) {
    const days = Math.abs(bill.daysRemaining);
    return `${days} ${days === 1 ? 'day' : 'days'} overdue`;
  }
  if (bill.daysRemaining === 0) return 'Due today';
  if (bill.daysRemaining === 1) return 'Due tomorrow';
  return `In ${bill.daysRemaining} days`;
}

export const BillsList: React.FC<BillsListProps> = ({
  billsData,
  isLoading,
  currency,
  onOpenCreateBillModal,
}) => {
  const payBillMutation = usePayBill();
  const deleteBillMutation = useDeleteBill();

  const bills = billsData?.bills ?? [];
  const summary = billsData?.summary;
  const overdueCount = summary?.overdueCount ?? 0;

  const handlePay = async (id: string, name: string, amount: number) => {
    if (
      window.confirm(
        `Mark "${name}" as paid? This will automatically log a ${formatCurrency(amount, currency)} expense in your everyday cash ledger.`
      )
    ) {
      await payBillMutation.mutateAsync(id);
    }
  };

  const handleDelete = async (id: string, name: string) => {
    if (window.confirm(`Delete bill reminder for "${name}"?`)) {
      await deleteBillMutation.mutateAsync(id);
    }
  };

  return (
    <div className="space-y-4">
      {/* ── Compact 2-Column Metric Strip (no duplicate header/buttons) ── */}
      <section className="rounded-3xl border border-separator-border bg-background-primary-default shadow-card overflow-hidden">
        <div className="grid grid-cols-2 divide-x divide-separator-border">
          <div className="min-w-0 px-4 py-3.5 sm:px-5 sm:py-4">
            <div className="text-caption-1-medium text-text-secondary">Monthly Burn</div>
            <div className="mt-1 font-mono text-title-3-bold text-rose-600 dark:text-rose-400 tabular-nums truncate">
              {formatCurrency(summary?.totalAmount ?? 0, currency)}
            </div>
          </div>

          <div className="min-w-0 px-4 py-3.5 sm:px-5 sm:py-4">
            <div className="text-caption-1-medium text-text-secondary">Unpaid Due</div>
            <div className="mt-1 font-mono text-title-3-bold text-amber-600 dark:text-amber-400 tabular-nums truncate">
              {formatCurrency(summary?.unpaidAmount ?? 0, currency)}
            </div>
          </div>
        </div>
      </section>

      {/* ── Overdue Warning Banner ── */}
      {overdueCount > 0 && (
        <div
          role="alert"
          className="rounded-2xl border border-rose-500/30 bg-status-rose-background px-4 py-3 flex items-center gap-3 text-status-rose-text text-xs sm:text-sm"
        >
          <AlertCircle className="size-4.5 shrink-0" />
          <span>
            You have <strong className="font-bold tabular-nums">{overdueCount} overdue</strong>{' '}
            {overdueCount === 1 ? 'bill' : 'bills'}. Mark {overdueCount === 1 ? 'it' : 'them'} paid
            promptly to keep your ledger current.
          </span>
        </div>
      )}

      {/* ── Bills Grid ── */}
      {isLoading ? (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3.5">
          {[0, 1, 2].map((idx) => (
            <div
              key={idx}
              className="h-44 rounded-2xl border border-separator-border bg-background-primary-default p-5 shadow-card animate-pulse motion-reduce:animate-none space-y-4"
            >
              <div className="flex justify-between">
                <div className="h-4 w-28 rounded-md bg-background-secondary-default" />
                <div className="h-5 w-16 rounded-full bg-background-secondary-default" />
              </div>
              <div className="h-7 w-24 rounded-md bg-background-secondary-default" />
              <div className="h-10 w-full rounded-xl bg-background-secondary-default" />
            </div>
          ))}
        </div>
      ) : bills.length === 0 ? (
        <div className="rounded-3xl border border-separator-border bg-background-primary-default px-5 py-7 text-center shadow-card space-y-2.5">
          <div className="mx-auto size-10 rounded-2xl bg-background-secondary-default border border-separator-border flex items-center justify-center text-rose-500">
            <Repeat className="size-4.5" aria-hidden />
          </div>
          <h3 className="text-body-semibold text-text-primary">
            No active bills or subscriptions
          </h3>
          <p className="text-caption-1-regular text-text-secondary max-w-xs mx-auto">
            Tap + below to add recurring utilities, internet, or subscriptions.
          </p>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3.5">
          {bills.map((bill) => {
            const isPaid = bill.status === 'paid';
            const isOverdue = bill.isOverdue || bill.status === 'overdue';
            const badge = getDueBadge(bill);

            return (
              <article
                key={bill.id}
                className={cx(
                  'rounded-2xl border bg-background-primary-default p-4 sm:p-5 shadow-card transition-[border-color,box-shadow] flex flex-col justify-between gap-4',
                  isOverdue
                    ? 'border-rose-500/40'
                    : 'border-separator-border hover:border-border-button-hover',
                  isPaid && 'opacity-85'
                )}
              >
                <div className="space-y-3.5">
                  {/* Card Top */}
                  <div className="flex items-start justify-between gap-2">
                    <div className="min-w-0 space-y-1">
                      <div className="flex flex-wrap items-center gap-1.5">
                        <h3 className="text-base font-semibold text-text-primary truncate">
                          {bill.name}
                        </h3>
                        {bill.autoPay === 1 && (
                          <span className="inline-flex items-center gap-1 rounded-full bg-status-purple-background text-status-purple-text px-2 py-0.5 text-[10px] font-semibold">
                            <Zap className="size-2.5 shrink-0" />
                            <span>Auto-Pay</span>
                          </span>
                        )}
                      </div>

                      <div className="flex flex-wrap items-center gap-1.5 text-xs text-text-secondary">
                        <span className="truncate">{bill.category}</span>
                        <span aria-hidden="true">·</span>
                        <span className="capitalize shrink-0">{bill.recurrencePeriod}</span>
                        {(() => {
                          const meta =
                            getBillExtendedMeta(bill.id).accountName
                              ? getBillExtendedMeta(bill.id)
                              : getBillExtendedMeta(bill.name);
                          if (!meta.accountName) return null;
                          return (
                            <>
                              <span aria-hidden="true">·</span>
                              <span className="inline-flex items-center gap-1 rounded-full border border-separator-border bg-background-secondary-default px-2 py-0.5 text-[10px] font-medium text-text-primary">
                                <span
                                  className="size-1.5 rounded-full shrink-0"
                                  style={{ backgroundColor: meta.accountColor || '#ec4899' }}
                                />
                                <span className="truncate max-w-[110px]">{meta.accountName}</span>
                              </span>
                            </>
                          );
                        })()}
                      </div>
                    </div>

                    <div className="flex items-center gap-1 shrink-0">
                      <span
                        className={cx(
                          'inline-flex items-center gap-1 rounded-full px-2.5 py-0.5 text-[11px] font-semibold tabular-nums',
                          badge.toneClass
                        )}
                      >
                        {badge.icon}
                        <span>{badge.label}</span>
                      </span>

                      <button
                        type="button"
                        onClick={() => handleDelete(bill.id, bill.name)}
                        disabled={deleteBillMutation.isPending}
                        aria-label={`Delete ${bill.name}`}
                        title={`Delete ${bill.name}`}
                        className="min-h-[34px] min-w-[34px] rounded-xl flex items-center justify-center text-text-tertiary hover:text-status-rose-text hover:bg-status-rose-background transition-colors cursor-pointer disabled:opacity-50"
                      >
                        <Trash2 className="size-3.5" />
                      </button>
                    </div>
                  </div>

                  {/* Amount & Due Date */}
                  <div className="pt-3 border-t border-separator-border flex items-baseline justify-between gap-2">
                    <span className="text-2xl font-bold text-text-primary tabular-nums tracking-tight">
                      {formatCurrency(bill.amount, currency)}
                    </span>

                    <div className="text-right">
                      <div className="inline-flex items-center gap-1 text-xs font-medium text-text-secondary tabular-nums">
                        <Calendar className="size-3 text-text-tertiary" />
                        <span>{bill.dueDate}</span>
                      </div>
                      <div
                        className={cx(
                          'text-[11px] font-medium mt-0.5 tabular-nums',
                          isOverdue
                            ? 'text-rose-600 dark:text-rose-400'
                            : isPaid
                              ? 'text-emerald-600 dark:text-emerald-400'
                              : bill.daysRemaining <= 3
                                ? 'text-amber-600 dark:text-amber-400'
                                : 'text-text-tertiary'
                        )}
                      >
                        {getCountdownText(bill)}
                      </div>
                    </div>
                  </div>
                </div>

                {/* Footer 1-Tap Action */}
                <div className="pt-3 border-t border-separator-border">
                  {isPaid ? (
                    <div className="min-h-[40px] rounded-xl bg-background-secondary-default border border-separator-border px-3 py-2 text-xs font-medium text-emerald-600 dark:text-emerald-400 flex items-center justify-center gap-1.5">
                      <CheckCircle2 className="size-3.5 shrink-0" />
                      <span>Expense logged in ledger</span>
                    </div>
                  ) : (
                    <button
                      type="button"
                      onClick={() => handlePay(bill.id, bill.name, bill.amount)}
                      disabled={payBillMutation.isPending}
                      className="w-full min-h-[40px] px-4 py-2 rounded-xl bg-emerald-600 hover:bg-emerald-700 active:scale-[0.98] disabled:opacity-60 text-text-white text-xs font-semibold flex items-center justify-center gap-1.5 transition-[background-color,transform] cursor-pointer shadow-xs"
                    >
                      <CheckCircle2 className="size-4 shrink-0" />
                      <span>Mark Paid</span>
                    </button>
                  )}
                </div>
              </article>
            );
          })}
        </div>
      )}
    </div>
  );
};
