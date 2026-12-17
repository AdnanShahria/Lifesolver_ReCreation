import React, { useEffect, useId, useMemo, useState } from 'react';
import {
  AlertCircle,
  Calendar,
  CheckCircle2,
  ChevronDown,
  ChevronUp,
  Clock,
  Pencil,
  Plus,
  Repeat,
  Tag,
  Trash2,
  TrendingDown,
  TrendingUp,
  Zap,
} from 'lucide-react';
import { Button } from '@/components/base/buttons/button';
import { Input } from '@/components/base/input/input';
import {
  Modal,
  ModalBody,
  ModalFooter,
  ModalHeader,
} from '@/components/base/modal/modal';
import { toast } from '@/components/base/toast/toast';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { cx } from '@/utils/cx';
import type { Bill, BillsResponse } from '../types';
import { formatCurrency, useDeleteBill, usePayBill } from '../hooks/useFinance';
import {
  getBillExtendedMeta,
  saveBillExtendedMeta,
  type BillMonthlyPayment,
} from '../utils/financeCustomMeta';

interface BillsListProps {
  billsData?: BillsResponse;
  isLoading: boolean;
  currency: string;
  onOpenCreateBillModal: () => void;
  onEditBill?: (bill: Bill) => void;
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
    toneClass:
      'bg-background-secondary-default text-text-secondary border border-separator-border',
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

function formatMonthLabel(monthKey: string): string {
  const [y, m] = monthKey.split('-').map(Number);
  if (!y || !m) return monthKey;
  return new Date(y, m - 1, 1).toLocaleDateString('en-US', {
    month: 'short',
    year: 'numeric',
  });
}

export const BillsList: React.FC<BillsListProps> = ({
  billsData,
  isLoading,
  currency,
  onEditBill,
}) => {
  const payBillMutation = usePayBill();
  const deleteBillMutation = useDeleteBill();
  const [, setMetaVersion] = useState(0);
  const [categoryFilter, setCategoryFilter] = useState<string>('all');
  const [expandedBillId, setExpandedBillId] = useState<string | null>(null);

  // Month-specific payment logging modal state
  const monthFormId = useId();
  const [monthModalBill, setMonthModalBill] = useState<Bill | null>(null);
  const [monthKey, setMonthKey] = useState(() => new Date().toISOString().slice(0, 7));
  const [monthAmount, setMonthAmount] = useState('');
  const [monthDiscount, setMonthDiscount] = useState('0');
  const [monthNote, setMonthNote] = useState('');

  useEffect(() => {
    const onUpdated = () => setMetaVersion((v) => v + 1);
    window.addEventListener('lifesolver-finance-meta-updated', onUpdated);
    return () => window.removeEventListener('lifesolver-finance-meta-updated', onUpdated);
  }, []);

  const bills = billsData?.bills ?? [];
  const summary = billsData?.summary;
  const overdueCount = summary?.overdueCount ?? 0;

  const billCategories = useMemo(
    () => Array.from(new Set(bills.map((b) => b.category).filter(Boolean))),
    [bills],
  );

  const visibleBills = useMemo(() => {
    if (categoryFilter === 'all') return bills;
    return bills.filter((b) => b.category === categoryFilter);
  }, [bills, categoryFilter]);

  const overallDealsTotals = useMemo(() => {
    let totalPaidAllTime = 0;
    let totalSavedAllTime = 0;
    for (const bill of bills) {
      const meta = getBillExtendedMeta(bill.id).monthlyPayments
        ? getBillExtendedMeta(bill.id)
        : getBillExtendedMeta(bill.name);
      const payments = meta.monthlyPayments ?? [];
      if (payments.length > 0) {
        totalPaidAllTime += payments.reduce((s, p) => s + Number(p.amountPaid || 0), 0);
        totalSavedAllTime += payments.reduce((s, p) => s + Number(p.discountApplied || 0), 0);
      } else if (bill.status === 'paid') {
        totalPaidAllTime += Number(bill.amount || 0);
        totalSavedAllTime += Number(meta.discountAmount || 0);
      }
    }
    return { totalPaidAllTime, totalSavedAllTime };
  }, [bills]);

  const recordPaymentInMeta = (
    bill: Bill,
    payment: BillMonthlyPayment,
  ) => {
    const existing = getBillExtendedMeta(bill.id).startedAt ||
      getBillExtendedMeta(bill.id).monthlyPayments
      ? getBillExtendedMeta(bill.id)
      : getBillExtendedMeta(bill.name);
    const prevList = existing.monthlyPayments ?? [];
    const updated = {
      ...existing,
      startedAt: existing.startedAt || bill.createdAt?.slice(0, 10) || payment.paidDate,
      monthlyPayments: [payment, ...prevList],
    };
    saveBillExtendedMeta(bill.id, updated);
    saveBillExtendedMeta(bill.name, updated);
  };

  const handlePay = async (bill: Bill) => {
    const meta = getBillExtendedMeta(bill.id).accountName
      ? getBillExtendedMeta(bill.id)
      : getBillExtendedMeta(bill.name);
    const discount = Number(meta.discountAmount || 0);
    if (
      window.confirm(
        `Mark "${bill.name}" as paid? This will log a ${formatCurrency(bill.amount, currency)} expense in your ledger and record this month's payment.`,
      )
    ) {
      await payBillMutation.mutateAsync({
        id: bill.id,
        amount: bill.amount,
      });
      const today = new Date().toISOString().slice(0, 10);
      const mk = today.slice(0, 7);
      recordPaymentInMeta(bill, {
        id: `mp_${Date.now()}`,
        monthKey: mk,
        monthLabel: formatMonthLabel(mk),
        paidDate: today,
        amountPaid: bill.amount,
        discountApplied: discount,
      });
      toast.success('Bill payment logged', {
        description: `${bill.name} · ${formatMonthLabel(mk)}`,
      });
    }
  };

  const openMonthLogger = (bill: Bill) => {
    const meta = getBillExtendedMeta(bill.id).discountAmount !== undefined
      ? getBillExtendedMeta(bill.id)
      : getBillExtendedMeta(bill.name);
    setMonthModalBill(bill);
    setMonthKey(new Date().toISOString().slice(0, 7));
    setMonthAmount(String(bill.amount));
    setMonthDiscount(String(meta.discountAmount ?? 0));
    setMonthNote('');
  };

  const handleLogMonthPayment = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!monthModalBill) return;
    const paidNum = parseFloat(monthAmount);
    const discNum = Math.max(0, parseFloat(monthDiscount) || 0);
    if (!Number.isFinite(paidNum) || paidNum <= 0) {
      toast.error('Enter a valid amount paid');
      return;
    }

    const paidDate = `${monthKey}-01`;
    try {
      await payBillMutation.mutateAsync({
        id: monthModalBill.id,
        amount: paidNum,
        date: new Date().toISOString().slice(0, 10),
        note: `${formatMonthLabel(monthKey)}${monthNote.trim() ? ` · ${monthNote.trim()}` : ''}`,
      });
      recordPaymentInMeta(monthModalBill, {
        id: `mp_${Date.now()}`,
        monthKey,
        monthLabel: formatMonthLabel(monthKey),
        paidDate: paidDate.slice(0, 10),
        amountPaid: paidNum,
        discountApplied: discNum,
        note: monthNote.trim() || undefined,
      });
      toast.success('Monthly payment recorded', {
        description: `${monthModalBill.name} · ${formatMonthLabel(monthKey)} (${formatCurrency(paidNum, currency)})`,
      });
      setMonthModalBill(null);
    } catch (err) {
      toast.error('Failed to log monthly payment', {
        description: err instanceof Error ? err.message : 'Please try again.',
      });
    }
  };

  const handleDelete = async (id: string, name: string) => {
    if (window.confirm(`Delete bill/deal reminder for "${name}"?`)) {
      await deleteBillMutation.mutateAsync(id);
    }
  };

  return (
    <div className="space-y-4">
      {/* ── Compact 3-Column Glass Metric Strip ── */}
      <SpotlightCard
        spotlightColor="rgba(244, 63, 94, 0.12)"
        className="finance-glass-card rounded-3xl border bg-linear-to-br from-rose-500/[0.04] via-transparent to-emerald-500/[0.03] overflow-hidden"
      >
        <div className="grid grid-cols-3 divide-x divide-separator-border">
          <div className="min-w-0 px-3 py-3 sm:px-5 sm:py-4">
            <div className="text-[11px] font-medium text-text-secondary truncate">
              Cycle Burn
            </div>
            <div className="mt-1 font-mono text-body-semibold sm:text-title-3-bold text-rose-600 dark:text-rose-400 tabular-nums truncate">
              {formatCurrency(summary?.totalAmount ?? 0, currency)}
            </div>
          </div>

          <div className="min-w-0 px-3 py-3 sm:px-5 sm:py-4">
            <div className="text-[11px] font-medium text-text-secondary truncate">
              Unpaid Due
            </div>
            <div className="mt-1 font-mono text-body-semibold sm:text-title-3-bold text-amber-600 dark:text-amber-400 tabular-nums truncate">
              {formatCurrency(summary?.unpaidAmount ?? 0, currency)}
            </div>
          </div>

          <div className="min-w-0 px-3 py-3 sm:px-5 sm:py-4">
            <div className="text-[11px] font-medium text-text-secondary truncate">
              Overall Paid
            </div>
            <div className="mt-1 font-mono text-body-semibold sm:text-title-3-bold text-emerald-600 dark:text-emerald-400 tabular-nums truncate">
              {formatCurrency(overallDealsTotals.totalPaidAllTime, currency)}
            </div>
          </div>
        </div>
      </SpotlightCard>

      {/* ── Category Filter Bar for Deals / Bills ── */}
      {billCategories.length > 0 && (
        <div className="flex items-center gap-1.5 overflow-x-auto scrollbar-none pb-0.5">
          <button
            type="button"
            onClick={() => setCategoryFilter('all')}
            className={cx(
              'h-7.5 shrink-0 rounded-full px-3 text-caption-1-semibold transition-colors cursor-pointer whitespace-nowrap',
              categoryFilter === 'all'
                ? 'bg-button-primary text-text-white shadow-xs'
                : 'border border-black/10 dark:border-white/12 bg-background-primary-default text-text-secondary hover:text-text-primary',
            )}
          >
            All ({bills.length})
          </button>
          {billCategories.map((cat) => (
            <button
              key={cat}
              type="button"
              onClick={() => setCategoryFilter(cat)}
              className={cx(
                'inline-flex h-7.5 shrink-0 items-center gap-1 rounded-full px-3 text-caption-1-semibold transition-colors cursor-pointer whitespace-nowrap',
                categoryFilter === cat
                  ? 'bg-button-primary text-text-white shadow-xs'
                  : 'border border-black/10 dark:border-white/12 bg-background-primary-default text-text-secondary hover:text-text-primary',
              )}
            >
              <Tag className="size-3" aria-hidden />
              <span>{cat}</span>
            </button>
          ))}
        </div>
      )}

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

      {/* ── Bills & Deals Grid ── */}
      {isLoading ? (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3.5">
          {[0, 1, 2].map((idx) => (
            <div
              key={idx}
              className="h-44 rounded-2xl border border-black/10 dark:border-white/12 bg-background-primary-default p-5 shadow-card animate-pulse motion-reduce:animate-none space-y-4"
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
      ) : visibleBills.length === 0 ? (
        <div className="finance-glass-card rounded-3xl border px-5 py-7 text-center space-y-2.5">
          <div className="mx-auto size-10 rounded-2xl bg-background-secondary-default border border-separator-border flex items-center justify-center text-rose-500">
            <Repeat className="size-4.5" aria-hidden />
          </div>
          <h3 className="text-body-semibold text-text-primary">
            No active bills or deals
          </h3>
          <p className="text-caption-1-regular text-text-secondary max-w-xs mx-auto">
            Tap + below to add recurring utilities, internet, or subscription deals with discounts &amp; duration.
          </p>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3.5">
          {visibleBills.map((bill) => {
            const isPaid = bill.status === 'paid';
            const isOverdue = bill.isOverdue || bill.status === 'overdue';
            const badge = getDueBadge(bill);
            const meta =
              getBillExtendedMeta(bill.id).startedAt ||
              getBillExtendedMeta(bill.id).accountName ||
              getBillExtendedMeta(bill.id).monthlyPayments
                ? getBillExtendedMeta(bill.id)
                : getBillExtendedMeta(bill.name);

            const discount = Number(meta.discountAmount || 0);
            const basePrice = Number(meta.baseAmount || bill.amount + discount);
            const durationMonths = Number(meta.durationMonths || 12);
            const startedAt = meta.startedAt || bill.createdAt?.slice(0, 10) || bill.dueDate;
            const monthlyPayments = meta.monthlyPayments ?? [];
            const paidMonthsCount = monthlyPayments.length > 0 ? monthlyPayments.length : isPaid ? 1 : 0;
            const remainingMonths = Math.max(0, durationMonths - paidMonthsCount);
            const overallPaid =
              monthlyPayments.length > 0
                ? monthlyPayments.reduce((s, p) => s + Number(p.amountPaid || 0), 0)
                : isPaid
                  ? bill.amount
                  : 0;
            const projectedTotal = bill.amount * durationMonths;
            const monthProgress = Math.min(
              100,
              Math.round((paidMonthsCount / Math.max(1, durationMonths)) * 100),
            );
            const priceHistory = meta.priceHistory ?? [];
            const priceDelta =
              priceHistory.length >= 2
                ? priceHistory[priceHistory.length - 1].amount - priceHistory[0].amount
                : 0;
            const isExpanded = expandedBillId === bill.id;

            return (
              <article
                key={bill.id}
                className={cx(
                  'td-card-interactive finance-glass-card rounded-2xl border p-4 sm:p-5 transition-[border-color,box-shadow] flex flex-col justify-between gap-3.5',
                  isOverdue
                    ? 'border-rose-500/45'
                    : 'hover:border-border-button-hover',
                )}
              >
                <div className="space-y-3">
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
                        {meta.accountName && (
                          <>
                            <span aria-hidden="true">·</span>
                            <span className="inline-flex items-center gap-1 rounded-full border border-separator-border bg-background-secondary-default px-2 py-0.5 text-[10px] font-medium text-text-primary">
                              <span
                                className="size-1.5 rounded-full shrink-0"
                                style={{ backgroundColor: meta.accountColor || '#ec4899' }}
                              />
                              <span className="truncate max-w-27.5">{meta.accountName}</span>
                            </span>
                          </>
                        )}
                      </div>
                    </div>

                    <div className="flex items-center gap-1 shrink-0">
                      <span
                        className={cx(
                          'inline-flex items-center gap-1 rounded-full px-2 py-0.5 text-[11px] font-semibold tabular-nums',
                          badge.toneClass,
                        )}
                      >
                        {badge.icon}
                        <span>{badge.label}</span>
                      </span>

                      {onEditBill && (
                        <button
                          type="button"
                          onClick={() => onEditBill(bill)}
                          aria-label={`Edit ${bill.name}`}
                          title={`Edit ${bill.name}`}
                          className="min-h-7.5 min-w-7.5 rounded-xl flex items-center justify-center text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer"
                        >
                          <Pencil className="size-3.5" aria-hidden />
                        </button>
                      )}

                      <button
                        type="button"
                        onClick={() => handleDelete(bill.id, bill.name)}
                        disabled={deleteBillMutation.isPending}
                        aria-label={`Delete ${bill.name}`}
                        title={`Delete ${bill.name}`}
                        className="min-h-7.5 min-w-7.5 rounded-xl flex items-center justify-center text-text-tertiary hover:text-status-rose-text hover:bg-status-rose-background transition-colors cursor-pointer disabled:opacity-50"
                      >
                        <Trash2 className="size-3.5" />
                      </button>
                    </div>
                  </div>

                  {/* Amount, Discount & Price Change */}
                  <div className="pt-2.5 border-t border-separator-border flex items-baseline justify-between gap-2">
                    <div className="space-y-0.5">
                      <div className="flex items-baseline gap-2">
                        <span className="font-mono text-2xl font-bold text-text-primary tabular-nums tracking-tight">
                          {formatCurrency(bill.amount, currency)}
                        </span>
                        {discount > 0 && (
                          <span className="font-mono text-xs text-text-tertiary line-through tabular-nums">
                            {formatCurrency(basePrice, currency)}
                          </span>
                        )}
                      </div>

                      <div className="flex flex-wrap items-center gap-1.5">
                        {discount > 0 && (
                          <span className="inline-flex items-center rounded-full bg-emerald-500/12 px-2 py-0.5 font-mono text-[10px] font-semibold text-emerald-700 dark:text-emerald-300">
                            Discount -{formatCurrency(discount, currency)}
                          </span>
                        )}
                        {priceDelta !== 0 && (
                          <span
                            className={cx(
                              'inline-flex items-center gap-0.5 rounded-full px-2 py-0.5 font-mono text-[10px] font-semibold',
                              priceDelta > 0
                                ? 'bg-rose-500/12 text-rose-700 dark:text-rose-300'
                                : 'bg-emerald-500/12 text-emerald-700 dark:text-emerald-300',
                            )}
                          >
                            {priceDelta > 0 ? (
                              <TrendingUp className="size-2.5" aria-hidden />
                            ) : (
                              <TrendingDown className="size-2.5" aria-hidden />
                            )}
                            <span>
                              {priceDelta > 0 ? '+' : '-'}
                              {formatCurrency(Math.abs(priceDelta), currency)} change
                            </span>
                          </span>
                        )}
                      </div>
                    </div>

                    <div className="text-right shrink-0">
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
                                : 'text-text-tertiary',
                        )}
                      >
                        {getCountdownText(bill)}
                      </div>
                    </div>
                  </div>

                  {/* Deal Timeline, Duration & Overall Totals */}
                  <div className="rounded-xl border border-separator-border bg-background-secondary-default p-2.5 space-y-1.5 text-[11px]">
                    <div className="flex items-center justify-between text-text-secondary">
                      <span>Started {startedAt}</span>
                      <span className="font-mono font-semibold text-text-primary tabular-nums">
                        {paidMonthsCount}/{durationMonths}m ({remainingMonths}m left)
                      </span>
                    </div>

                    <div className="h-1.5 w-full rounded-full bg-background-tertiary-default overflow-hidden">
                      <div
                        className="h-full rounded-full bg-linear-to-r from-rose-400 to-rose-600 transition-[width] duration-300"
                        style={{ width: `${monthProgress}%` }}
                      />
                    </div>

                    <div className="flex items-center justify-between font-mono text-[10.5px] text-text-secondary tabular-nums">
                      <span>Paid: {formatCurrency(overallPaid, currency)}</span>
                      <span>Plan total: {formatCurrency(projectedTotal, currency)}</span>
                    </div>
                  </div>
                </div>

                {/* Expandable Monthly Payments Log */}
                <div className="space-y-2">
                  <div className="flex items-center justify-between gap-2">
                    <button
                      type="button"
                      onClick={() => setExpandedBillId(isExpanded ? null : bill.id)}
                      className="inline-flex items-center gap-1 text-[11px] font-semibold text-text-secondary hover:text-text-primary cursor-pointer"
                    >
                      {isExpanded ? (
                        <ChevronUp className="size-3.5" aria-hidden />
                      ) : (
                        <ChevronDown className="size-3.5" aria-hidden />
                      )}
                      <span>Month Payments ({monthlyPayments.length})</span>
                    </button>

                    <button
                      type="button"
                      onClick={() => openMonthLogger(bill)}
                      className="inline-flex items-center gap-1 rounded-full border border-separator-border bg-background-secondary-default hover:bg-background-secondary-hover px-2.5 py-0.5 text-[11px] font-semibold text-text-primary cursor-pointer"
                    >
                      <Plus className="size-3" aria-hidden />
                      <span>Log Month</span>
                    </button>
                  </div>

                  {isExpanded && (
                    <div className="td-section-collapse space-y-1.5 max-h-36 overflow-y-auto pr-0.5">
                      {monthlyPayments.length === 0 ? (
                        <div className="rounded-xl border border-dashed border-separator-border px-3 py-2 text-[11px] text-text-tertiary text-center">
                          No monthly payments logged yet.
                        </div>
                      ) : (
                        monthlyPayments.map((mp) => (
                          <div
                            key={mp.id}
                            className="flex items-center justify-between gap-2 rounded-xl border border-separator-border bg-background-secondary-default px-2.5 py-1.5 text-[11px]"
                          >
                            <div className="min-w-0">
                              <span className="font-semibold text-text-primary">
                                {mp.monthLabel}
                              </span>
                              {mp.note && (
                                <span className="ml-1.5 text-text-tertiary truncate">
                                  · {mp.note}
                                </span>
                              )}
                            </div>
                            <div className="shrink-0 font-mono font-semibold text-text-primary tabular-nums">
                              {formatCurrency(mp.amountPaid, currency)}
                              {mp.discountApplied ? (
                                <span className="ml-1 text-[10px] text-emerald-600 dark:text-emerald-400">
                                  (-{formatCurrency(mp.discountApplied, currency)})
                                </span>
                              ) : null}
                            </div>
                          </div>
                        ))
                      )}
                    </div>
                  )}
                </div>

                {/* Footer 1-Tap Action */}
                <div className="pt-2.5 border-t border-separator-border">
                  {isPaid ? (
                    <div className="min-h-9.5 rounded-xl bg-background-secondary-default border border-separator-border px-3 py-2 text-xs font-medium text-emerald-600 dark:text-emerald-400 flex items-center justify-center gap-1.5">
                      <CheckCircle2 className="size-3.5 shrink-0" />
                      <span>Expense logged in ledger</span>
                    </div>
                  ) : (
                    <button
                      type="button"
                      onClick={() => handlePay(bill)}
                      disabled={payBillMutation.isPending}
                      className="w-full min-h-9.5 px-4 py-2 rounded-xl bg-emerald-600 hover:bg-emerald-700 active:scale-[0.98] disabled:opacity-60 text-text-white text-xs font-semibold flex items-center justify-center gap-1.5 transition-[background-color,transform] cursor-pointer shadow-xs"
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

      {/* ── Log Payment for Specific Month Modal ── */}
      <Modal
        isOpen={Boolean(monthModalBill)}
        onOpenChange={(open) => {
          if (!open) setMonthModalBill(null);
        }}
        size="sm"
        isDismissable={!payBillMutation.isPending}
      >
        <ModalHeader
          title={`Log Payment · ${monthModalBill?.name ?? ''}`}
          titleClassName="text-text-secondary/75"
        />
        <ModalBody>
          <form id={monthFormId} onSubmit={handleLogMonthPayment} className="space-y-3 py-0.5">
            <div className="space-y-1">
              <label className="text-caption-1-medium text-text-tertiary/75 font-medium">
                Billing Month
              </label>
              <input
                type="month"
                value={monthKey}
                onChange={(e) => setMonthKey(e.target.value)}
                required
                className="h-9.5 w-full rounded-2lg border border-border-button-default bg-background-primary-default px-3 text-body-medium text-text-primary outline-none focus:ring-2 focus:ring-border-focus-ring"
              />
            </div>

            <div className="grid grid-cols-2 gap-2.5">
              <Input
                label={<span className="text-caption-1-medium text-text-tertiary/75 font-medium">Amount Paid</span>}
                type="number"
                inputMode="decimal"
                value={monthAmount}
                onChange={setMonthAmount}
                inputClassName="font-mono font-semibold tabular-nums"
                isRequired
              />
              <Input
                label={<span className="text-caption-1-medium text-text-tertiary/75 font-medium">Discount Applied</span>}
                type="number"
                inputMode="decimal"
                value={monthDiscount}
                onChange={setMonthDiscount}
                inputClassName="font-mono tabular-nums"
              />
            </div>

            <Input
              label={<span className="text-caption-1-medium text-text-tertiary/75 font-medium">Note (optional)</span>}
              placeholder="e.g. Promo code / bundle discount"
              value={monthNote}
              onChange={setMonthNote}
            />
          </form>
        </ModalBody>
        <ModalFooter>
          <Button
            variant="secondary"
            onClick={() => setMonthModalBill(null)}
            disabled={payBillMutation.isPending}
          >
            Cancel
          </Button>
          <Button
            type="submit"
            form={monthFormId}
            variant="primary"
            disabled={payBillMutation.isPending}
            className="text-text-white"
          >
            {payBillMutation.isPending ? 'Saving...' : 'Save Month Payment'}
          </Button>
        </ModalFooter>
      </Modal>
    </div>
  );
};
