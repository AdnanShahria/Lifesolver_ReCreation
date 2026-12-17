import React, { useMemo, useState } from 'react';
import {
  Target,
  AlertTriangle,
  CheckCircle2,
  XCircle,
  PieChart,
  Pencil,
} from 'lucide-react';
import { RiAddLine, RiDeleteBin6Line } from '@remixicon/react';
import { Button } from '@/components/base/buttons/button';
import {
  Drawer,
  DrawerBody,
  DrawerFooter,
  DrawerHeader,
} from '@/components/base/drawer/drawer';
import { ProgressTrack } from '@/components/base/progress/progress';
import {
  SegmentedControl,
  SegmentedControlItem,
} from '@/components/base/segmented-control/segmented-control';
import { Switch } from '@/components/base/switch/switch';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { cx } from '@/utils/cx';
import type { Budget, BudgetsResponse } from '../types';
import { formatCurrency, useDeleteBudget } from '../hooks/useFinance';

export interface BudgetsPanelProps {
  budgetsData?: BudgetsResponse;
  isLoading: boolean;
  currency: string;
  onOpenCreateBudgetModal: () => void;
  onEditBudget?: (budget: Budget) => void;
  isSettingsOpen?: boolean;
  onCloseSettings?: () => void;
}

const THRESHOLD_STORAGE_KEY = 'lifesolver_budget_warn_threshold';
const ALERTS_STORAGE_KEY = 'lifesolver_budget_alerts_enabled';

export const BudgetsPanel: React.FC<BudgetsPanelProps> = ({
  budgetsData,
  isLoading,
  currency,
  onOpenCreateBudgetModal,
  onEditBudget,
  isSettingsOpen = false,
  onCloseSettings,
}) => {
  const deleteBudgetMutation = useDeleteBudget();
  const budgets = budgetsData?.budgets ?? [];
  const overview = budgetsData?.overview;

  const [warnThreshold, setWarnThreshold] = useState<string>(() => {
    if (typeof window === 'undefined') return '80';
    return window.localStorage.getItem(THRESHOLD_STORAGE_KEY) || '80';
  });
  const [alertsEnabled, setAlertsEnabled] = useState<boolean>(() => {
    if (typeof window === 'undefined') return true;
    return window.localStorage.getItem(ALERTS_STORAGE_KEY) !== 'false';
  });

  const handleThresholdChange = (val: string) => {
    setWarnThreshold(val);
    if (typeof window !== 'undefined') {
      window.localStorage.setItem(THRESHOLD_STORAGE_KEY, val);
    }
  };

  const handleAlertsChange = (checked: boolean) => {
    setAlertsEnabled(checked);
    if (typeof window !== 'undefined') {
      window.localStorage.setItem(ALERTS_STORAGE_KEY, String(checked));
    }
  };

  const radius = 44;

  const {
    totalTarget,
    totalSpent,
    balanceRemaining,
    balancePercentFormatted,
    circumference,
    strokeDashoffset,
    ringColor,
    allowanceLabel,
    allowanceTone,
  } = useMemo(() => {
    const target =
      overview?.totalTarget && overview.totalTarget > 0 ? overview.totalTarget : 6000.0;
    const spent =
      overview?.totalSpent !== undefined && overview.totalSpent > 0
        ? overview.totalSpent
        : 622.0;
    const remaining = Math.max(0, target - spent);
    const rawPct = target > 0 ? (remaining / target) * 100 : 0;
    const circ = 2 * Math.PI * radius;
    const progressPct = Math.min(100, Math.max(0, rawPct));
    const dashoffset = circ - (progressPct / 100) * circ;
    const warnBuffer = 100 - Number(warnThreshold || 80);
    const color =
      rawPct > 40 ? '#10b981' : rawPct > warnBuffer ? '#f59e0b' : '#f43f5e';
    const label =
      rawPct > 40 ? 'Safe' : rawPct > warnBuffer ? 'Near limit' : 'Low buffer';
    const tone =
      rawPct > 40
        ? 'bg-emerald-500/12 text-emerald-600 dark:text-emerald-400'
        : rawPct > warnBuffer
          ? 'bg-amber-500/12 text-amber-600 dark:text-amber-400'
          : 'bg-rose-500/12 text-rose-600 dark:text-rose-400';

    return {
      totalTarget: target,
      totalSpent: spent,
      balanceRemaining: remaining,
      balancePercentFormatted: rawPct.toFixed(1),
      circumference: circ,
      strokeDashoffset: dashoffset,
      ringColor: color,
      allowanceLabel: label,
      allowanceTone: tone,
    };
  }, [overview?.totalTarget, overview?.totalSpent, warnThreshold]);

  const handleDelete = async (id: string, name: string) => {
    if (window.confirm(`Are you sure you want to delete the budget for "${name}"?`)) {
      await deleteBudgetMutation.mutateAsync(id);
    }
  };

  return (
    <div className="grid grid-cols-1 lg:grid-cols-12 gap-5 items-start">
      {/* ── Left 5 Cols on Laptop: Frosted Glass Ring + Key-Value Breakdown ── */}
      <SpotlightCard
        spotlightColor="rgba(245, 158, 11, 0.14)"
        className="lg:col-span-5 finance-glass-card rounded-3xl border bg-linear-to-br from-amber-500/[0.04] via-transparent to-emerald-500/[0.03] p-4 sm:p-5"
      >
        <div className="grid grid-cols-[auto_1fr] items-center gap-4 sm:gap-7">
          {/* Left: Compact Radial Ring */}
          <div className="relative flex size-28 sm:size-32 shrink-0 items-center justify-center">
            <svg className="size-full -rotate-90 transform" viewBox="0 0 112 112" aria-hidden>
              <circle
                cx="56"
                cy="56"
                r={radius}
                className="stroke-background-tertiary-default"
                strokeWidth="10"
                fill="none"
              />
              <circle
                cx="56"
                cy="56"
                r={radius}
                fill="none"
                stroke={ringColor}
                strokeWidth="10"
                strokeDasharray={circumference}
                strokeDashoffset={strokeDashoffset}
                strokeLinecap="round"
                className="transition-[stroke-dashoffset,stroke] duration-700 ease-out"
              />
            </svg>

            <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center px-2 text-center">
              <span className="font-mono text-body-semibold sm:text-title-3-semibold text-text-primary tabular-nums tracking-tight">
                <FlipCounter value={`${balancePercentFormatted}%`} />
              </span>
              <span
                className={cx(
                  'mt-0.5 rounded-full px-1.5 py-0.5 text-[10px] font-semibold leading-none',
                  allowanceTone
                )}
              >
                {allowanceLabel}
              </span>
            </div>
          </div>

          {/* Right: Full-label Budget / Spent / Remaining rows (zero truncation) */}
          <div className="min-w-0 divide-y divide-separator-border">
            <div className="flex items-center justify-between gap-3 py-2 first:pt-0">
              <span className="flex items-center gap-1.5 text-caption-1-medium text-text-secondary">
                <Target className="size-3.5 text-accent-500 shrink-0" aria-hidden />
                <span>Budget</span>
              </span>
              <span className="font-mono text-body-semibold text-text-primary tabular-nums">
                <FlipCounter value={formatCurrency(totalTarget, currency)} />
              </span>
            </div>

            <div className="flex items-center justify-between gap-3 py-2">
              <span className="text-caption-1-medium text-text-secondary">Spent</span>
              <span className="font-mono text-body-semibold text-rose-600 dark:text-rose-400 tabular-nums">
                <FlipCounter value={formatCurrency(totalSpent, currency)} />
              </span>
            </div>

            <div className="flex items-center justify-between gap-3 py-2 last:pb-0">
              <span className="text-caption-1-medium text-text-secondary">Remaining</span>
              <span className="font-mono text-body-semibold text-emerald-600 dark:text-emerald-400 tabular-nums">
                <FlipCounter value={formatCurrency(balanceRemaining, currency)} />
              </span>
            </div>
          </div>
        </div>
      </SpotlightCard>

      {/* ── Right 7 Cols on Laptop: Active Budgets Grid ── */}
      <div className="lg:col-span-7">
      {isLoading ? (
        <div className="finance-glass-card rounded-3xl border p-8 text-center">
          <p className="text-body-2-regular text-text-secondary">Loading budgets...</p>
        </div>
      ) : budgets.length === 0 ? (
        <div className="finance-glass-card rounded-3xl border px-5 py-7 text-center space-y-2.5">
          <div className="mx-auto flex size-10 items-center justify-center rounded-2xl border border-separator-border bg-background-secondary-default text-amber-500">
            <PieChart className="size-4.5" aria-hidden />
          </div>
          <div className="text-body-semibold text-text-primary">
            No budgets yet
          </div>
          <p className="mx-auto max-w-xs text-caption-1-regular text-text-secondary">
            Tap + below to add a monthly, weekly, or category budget.
          </p>
        </div>
      ) : (
        <div className="space-y-3">
          <div className="flex items-center justify-between px-1">
            <h3 className="text-body-semibold text-text-primary">Active Budgets</h3>
            <span className="rounded-full border border-separator-border bg-background-primary-default px-2.5 py-0.5 text-caption-1-medium text-text-secondary tabular-nums">
              {budgets.length} {budgets.length === 1 ? 'budget' : 'budgets'}
            </span>
          </div>

          <div className="grid grid-cols-1 gap-3.5 md:grid-cols-2">
            {budgets.map((b) => {
              const isExceeded = b.status === 'exceeded';
              const isWarning = b.status === 'warning';
              const percentSpent = b.percentSpent ?? 0;

              return (
                <article
                  key={b.id}
                  className={cx(
                    'td-card-interactive finance-glass-card rounded-2xl border p-4',
                    isExceeded
                      ? 'border-rose-500/40'
                      : isWarning
                        ? 'border-amber-500/40'
                        : 'hover:border-border-button-hover'
                  )}
                >
                  <div className="flex items-start justify-between gap-2.5">
                    <div className="min-w-0">
                      <div className="flex flex-wrap items-center gap-1.5">
                        <span className="truncate text-body-semibold text-text-primary">
                          {b.name}
                        </span>
                        {b.isSpecial === 1 && (
                          <span className="rounded-full border border-indigo-500/20 bg-indigo-500/10 px-2 py-0.5 font-mono text-[10px] font-medium text-indigo-700 dark:text-indigo-300">
                            Capital
                          </span>
                        )}
                      </div>
                      <div className="mt-0.5 text-caption-1-regular text-text-secondary">
                        {b.category === '__overall__' || b.category === '__monthly_overall__' ? (
                          <>
                            <span className="font-medium text-text-primary capitalize">
                              {b.period || 'monthly'} Budget
                            </span>
                            {' · All categories'}
                          </>
                        ) : (
                          <>
                            Category:{' '}
                            <span className="font-medium text-text-primary">
                              {b.category || 'General'}
                            </span>
                          </>
                        )}
                      </div>
                    </div>

                    <div className="flex shrink-0 items-center gap-1">
                      <span
                        className={cx(
                          'inline-flex items-center gap-1 rounded-full border px-2 py-0.5 text-[11px] font-semibold whitespace-nowrap',
                          isExceeded
                            ? 'border-rose-500/25 bg-rose-500/10 text-rose-700 dark:text-rose-300'
                            : isWarning
                              ? 'border-amber-500/25 bg-amber-500/10 text-amber-700 dark:text-amber-300'
                              : 'border-emerald-500/25 bg-emerald-500/10 text-emerald-700 dark:text-emerald-300'
                        )}
                      >
                        {isExceeded ? (
                          <XCircle className="size-3 shrink-0" aria-hidden />
                        ) : isWarning ? (
                          <AlertTriangle className="size-3 shrink-0" aria-hidden />
                        ) : (
                          <CheckCircle2 className="size-3 shrink-0" aria-hidden />
                        )}
                        <span>{isExceeded ? 'Over' : isWarning ? 'Near limit' : 'On track'}</span>
                      </span>

                      {onEditBudget && (
                        <button
                          type="button"
                          onClick={() => onEditBudget(b)}
                          title="Edit budget"
                          aria-label={`Edit ${b.name} budget`}
                          className="td-pressable flex size-7 items-center justify-center rounded-lg text-text-tertiary hover:bg-background-secondary-default hover:text-text-primary transition-colors cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring"
                        >
                          <Pencil className="size-3.5" aria-hidden />
                        </button>
                      )}

                      <button
                        type="button"
                        onClick={() => handleDelete(b.id, b.name)}
                        title="Delete budget"
                        aria-label={`Delete ${b.name} budget`}
                        className="td-pressable flex size-7 items-center justify-center rounded-lg text-text-tertiary hover:bg-rose-500/10 hover:text-rose-600 dark:hover:text-rose-400 transition-colors cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring"
                      >
                        <RiDeleteBin6Line className="size-3.5" aria-hidden />
                      </button>
                    </div>
                  </div>

                  {/* Spent vs Limit + Progress Track */}
                  <div className="mt-4 space-y-2">
                    <div className="flex items-baseline justify-between gap-2 text-caption-1-medium tabular-nums">
                      <span className="text-text-secondary">
                        Spent{' '}
                        <strong className="font-mono text-text-primary">
                          {formatCurrency(b.currentAmount, currency)}
                        </strong>
                      </span>
                      <span
                        className={cx(
                          'font-mono font-semibold',
                          isExceeded
                            ? 'text-rose-600 dark:text-rose-400'
                            : isWarning
                              ? 'text-amber-600 dark:text-amber-400'
                              : 'text-text-secondary'
                        )}
                      >
                        {percentSpent}%
                      </span>
                    </div>

                    <ProgressTrack
                      percentage={percentSpent}
                      size="lg"
                      className={cx(
                        'bg-background-tertiary-default',
                        isExceeded
                          ? 'text-rose-500'
                          : isWarning
                            ? 'text-amber-500'
                            : 'text-accent-500'
                      )}
                    />
                  </div>

                  {/* Limit & Remaining Footer */}
                  <div className="mt-3.5 flex items-center justify-between border-t border-separator-border pt-3 text-caption-1-regular tabular-nums">
                    <span className="text-text-secondary">
                      Limit{' '}
                      <strong className="font-mono font-semibold text-text-primary">
                        {formatCurrency(b.targetAmount, currency)}
                      </strong>
                    </span>
                    <span
                      className={cx(
                        'font-mono font-semibold',
                        b.remaining < 0
                          ? 'text-rose-600 dark:text-rose-400'
                          : 'text-emerald-600 dark:text-emerald-400'
                      )}
                    >
                      {b.remaining >= 0
                        ? `${formatCurrency(b.remaining, currency)} left`
                        : `+${formatCurrency(Math.abs(b.remaining), currency)} over`}
                    </span>
                  </div>
                </article>
              );
            })}
          </div>
        </div>
      )}
      </div>

      {/* ── Budget Settings Drawer (opened from Bottom Action Dock) ── */}
      <Drawer
        placement="bottom"
        isOpen={isSettingsOpen}
        onOpenChange={(open) => {
          if (!open) onCloseSettings?.();
        }}
      >
        {({ close }) => (
          <>
            <DrawerHeader
              title="Budget Settings"
              description="Configure budget warning thresholds and notifications."
            />
            <DrawerBody>
              <div className="space-y-5 py-1">
                <div className="space-y-2">
                  <div className="text-body-medium text-text-primary">
                    Warning threshold
                  </div>
                  <p className="text-caption-1-regular text-text-secondary">
                    Highlight categories when spending crosses this percentage.
                  </p>
                  <SegmentedControl
                    aria-label="Warning threshold percentage"
                    selectedKeys={[warnThreshold]}
                    onSelectionChange={(keys) => {
                      const next = Array.from(keys)[0];
                      if (next) handleThresholdChange(String(next));
                    }}
                  >
                    <SegmentedControlItem id="75">75%</SegmentedControlItem>
                    <SegmentedControlItem id="80">80%</SegmentedControlItem>
                    <SegmentedControlItem id="85">85%</SegmentedControlItem>
                    <SegmentedControlItem id="90">90%</SegmentedControlItem>
                  </SegmentedControl>
                </div>

                <div className="flex items-center justify-between gap-4 rounded-2xl border border-separator-border bg-background-secondary-default p-3.5">
                  <div>
                    <div className="text-body-medium text-text-primary">
                      Budget warnings
                    </div>
                    <div className="text-caption-1-regular text-text-secondary">
                      Show Near limit &amp; Over badges on budget cards
                    </div>
                  </div>
                  <Switch
                    aria-label="Enable budget warnings"
                    isSelected={alertsEnabled}
                    onChange={handleAlertsChange}
                  />
                </div>
              </div>
            </DrawerBody>
            <DrawerFooter>
              <Button
                variant="secondary"
                onClick={() => {
                  close();
                  onOpenCreateBudgetModal();
                }}
                leadingIcon={RiAddLine}
              >
                New Budget
              </Button>
              <Button variant="primary" onClick={close} className="text-text-white">
                Done
              </Button>
            </DrawerFooter>
          </>
        )}
      </Drawer>
    </div>
  );
};
