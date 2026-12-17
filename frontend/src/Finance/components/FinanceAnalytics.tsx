import React, { useState, useMemo } from 'react';
import {
  BarChart3,
  PieChart as PieIcon,
  ArrowUpRight,
  ArrowDownLeft,
  Percent,
  ChevronDown,
  ChevronUp,
} from 'lucide-react';
import { RiArrowLeftSLine, RiArrowRightSLine } from '@remixicon/react';
import {
  ResponsiveContainer,
  BarChart,
  Bar,
  XAxis,
  YAxis,
  Tooltip,
  CartesianGrid,
} from 'recharts';
import { ButtonGroup, ButtonGroupItem } from '@/components/base/buttons/button-group';
import {
  SegmentedControl,
  SegmentedControlItem,
} from '@/components/base/segmented-control/segmented-control';
import { Select, SelectItem } from '@/components/base/select/select';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { FlipCounter } from '@/components/libraries/obsidian/MagneticButton';
import { cx } from '@/utils/cx';
import type { FinanceAnalyticsResponse, CategoryBreakdown } from '../types';
import { formatCurrency } from '../hooks/useFinance';
import { getCategoryStyle } from './LedgerTable';

export interface FinanceAnalyticsProps {
  analyticsData?: FinanceAnalyticsResponse;
  isLoading: boolean;
  currency: string;
}

const SLICE_COLORS = [
  '#6366f1', // Indigo
  '#06b6d4', // Cyan
  '#10b981', // Emerald
  '#8b5cf6', // Violet
  '#f59e0b', // Amber
  '#0ea5e9', // Sky
  '#14b8a6', // Teal
  '#f43f5e', // Rose
  '#3b82f6', // Blue
  '#64748b', // Slate
];

const GRADIENT_PAIR_MAP: Record<string, [string, string]> = {
  '#6366f1': ['#818cf8', '#7c3aed'],
  '#06b6d4': ['#22d3ee', '#0284c7'],
  '#10b981': ['#34d399', '#0d9488'],
  '#8b5cf6': ['#a78bfa', '#6366f1'],
  '#f59e0b': ['#fbbf24', '#ea580c'],
  '#f97316': ['#fb923c', '#f59e0b'],
  '#0ea5e9': ['#38bdf8', '#2563eb'],
  '#14b8a6': ['#2dd4bf', '#059669'],
  '#f43f5e': ['#fb7185', '#f97316'],
  '#ec4899': ['#f472b6', '#a855f7'],
  '#d946ef': ['#e879f9', '#9333ea'],
  '#eab308': ['#facc15', '#f59e0b'],
  '#3b82f6': ['#60a5fa', '#4f46e5'],
  '#64748b': ['#94a3b8', '#475569'],
};

function getGradientPair(hex: string): [string, string] {
  return GRADIENT_PAIR_MAP[hex.toLowerCase()] ?? [hex, '#6366f1'];
}

function resolveCategoryColor(
  categoryName: string,
  index: number,
  used: Set<string>
): string {
  const styleColor = getCategoryStyle(categoryName).color.toLowerCase();
  if (styleColor !== '#a1a1aa' && !used.has(styleColor)) {
    used.add(styleColor);
    return styleColor;
  }
  for (const candidate of SLICE_COLORS) {
    if (!used.has(candidate)) {
      used.add(candidate);
      return candidate;
    }
  }
  return SLICE_COLORS[index % SLICE_COLORS.length];
}

const DEMO_CATEGORIES: CategoryBreakdown[] = [
  {
    category: 'Shopping',
    currentAmount: 236.0,
    previousAmount: 180.0,
    changePercent: 31.1,
    percentageOfTotal: 37.94,
  },
  {
    category: 'Beauty',
    currentAmount: 136.0,
    previousAmount: 110.0,
    changePercent: 23.6,
    percentageOfTotal: 21.86,
  },
  {
    category: 'Food & Dining',
    currentAmount: 102.0,
    previousAmount: 140.0,
    changePercent: -27.1,
    percentageOfTotal: 16.4,
  },
  {
    category: 'Transport',
    currentAmount: 75.0,
    previousAmount: 60.0,
    changePercent: 25.0,
    percentageOfTotal: 12.06,
  },
  {
    category: 'Entertainment',
    currentAmount: 45.0,
    previousAmount: 50.0,
    changePercent: -10.0,
    percentageOfTotal: 7.23,
  },
  {
    category: 'Pets',
    currentAmount: 28.0,
    previousAmount: 25.0,
    changePercent: 12.0,
    percentageOfTotal: 4.51,
  },
];

interface CashflowTooltipProps {
  active?: boolean;
  payload?: Array<{
    name?: string;
    value?: number | string;
    color?: string;
  }>;
  label?: string;
  currency: string;
}

const CashflowTooltip: React.FC<CashflowTooltipProps> = ({
  active,
  payload,
  label,
  currency,
}) => {
  if (!active || !payload || payload.length === 0) return null;

  return (
    <div className="rounded-xl border border-border-button-default bg-background-primary-default px-3 py-2 shadow-dropdown">
      <div className="mb-1.5 text-caption-1-semibold text-text-primary">{label}</div>
      <div className="space-y-1">
        {payload.map((entry, idx) => (
          <div
            key={entry.name ?? idx}
            className="flex items-center justify-between gap-4 text-caption-1-medium"
          >
            <span className="flex items-center gap-1.5 text-text-secondary">
              <span
                className="size-2 rounded-full shrink-0"
                style={{ backgroundColor: entry.color }}
              />
              <span>{entry.name}</span>
            </span>
            <span className="font-mono font-semibold text-text-primary tabular-nums">
              {formatCurrency(Number(entry.value || 0), currency)}
            </span>
          </div>
        ))}
      </div>
    </div>
  );
};

export const FinanceAnalytics: React.FC<FinanceAnalyticsProps> = ({
  analyticsData,
  isLoading,
  currency,
}) => {
  const mom = analyticsData?.monthOverMonth;
  const cashflow = analyticsData?.cashflowHistory ?? [];

  const [periodMode, setPeriodMode] = useState<'month' | 'year' | 'all'>('month');
  const [categoryView, setCategoryView] = useState<'all' | 'top3' | 'top5'>('top5');
  const [isCategoriesOpen, setIsCategoriesOpen] = useState(true);

  const periods = useMemo(() => {
    const now = new Date();
    if (periodMode === 'year') {
      return [now.getFullYear() - 2, now.getFullYear() - 1, now.getFullYear()].map(String);
    }
    if (periodMode === 'all') {
      return ['All Time'];
    }
    const list: string[] = [];
    for (let i = -4; i <= 1; i++) {
      const d = new Date(now.getFullYear(), now.getMonth() + i, 1);
      list.push(d.toLocaleDateString('en-US', { month: 'short', year: 'numeric' }));
    }
    return list;
  }, [periodMode]);

  const [selectedPeriod, setSelectedPeriod] = useState<string>(() =>
    new Date().toLocaleDateString('en-US', { month: 'short', year: 'numeric' })
  );

  const activePeriod = periods.includes(selectedPeriod)
    ? selectedPeriod
    : periodMode === 'month'
      ? periods[periods.length - 2] ?? periods[0]
      : periods[periods.length - 1] ?? periods[0];

  const handleModeChange = (nextMode: 'month' | 'year' | 'all') => {
    setPeriodMode(nextMode);
    const now = new Date();
    if (nextMode === 'month') {
      setSelectedPeriod(now.toLocaleDateString('en-US', { month: 'short', year: 'numeric' }));
    } else if (nextMode === 'year') {
      setSelectedPeriod(String(now.getFullYear()));
    } else {
      setSelectedPeriod('All Time');
    }
  };

  const activePeriodIndex = periods.indexOf(activePeriod);

  const handlePrevPeriod = () => {
    if (activePeriodIndex > 0) {
      setSelectedPeriod(periods[activePeriodIndex - 1]);
    }
  };

  const handleNextPeriod = () => {
    if (activePeriodIndex < periods.length - 1) {
      setSelectedPeriod(periods[activePeriodIndex + 1]);
    }
  };

  const rawCategories = analyticsData?.categoryBreakdown ?? [];
  const categories: CategoryBreakdown[] = useMemo(() => {
    if (rawCategories.length > 0) return rawCategories;
    return DEMO_CATEGORIES;
  }, [rawCategories]);

  const totalSpend = useMemo(
    () => categories.reduce((sum, c) => sum + c.currentAmount, 0),
    [categories]
  );

  const rankedCategories = useMemo(
    () => [...categories].sort((a, b) => b.currentAmount - a.currentAmount),
    [categories]
  );

  const [activeSliceIndex, setActiveSliceIndex] = useState<number | null>(null);

  const radius = 50;
  const circumference = 2 * Math.PI * radius;

  const donutSlices = useMemo(() => {
    let accumulatedAngle = 0;
    const usedColors = new Set<string>();

    return rankedCategories.map((cat, idx) => {
      const percent = totalSpend > 0 ? (cat.currentAmount / totalSpend) * 100 : 0;
      const strokeLength = (percent / 100) * circumference;
      const strokeDashoffset = -accumulatedAngle;
      accumulatedAngle += strokeLength;
      const color = resolveCategoryColor(cat.category, idx, usedColors);
      const gradient = getGradientPair(color);

      return {
        category: cat.category,
        amount: cat.currentAmount,
        percent: Number(percent.toFixed(1)),
        color,
        gradient,
        strokeLength,
        strokeDashoffset,
      };
    });
  }, [rankedCategories, totalSpend, circumference]);

  const rankedItems = useMemo(() => {
    const limit =
      categoryView === 'top3'
        ? 3
        : categoryView === 'top5'
          ? 5
          : rankedCategories.length;

    return rankedCategories.slice(0, limit).map((cat, index) => {
      const percent = totalSpend > 0 ? (cat.currentAmount / totalSpend) * 100 : 0;
      const slice = donutSlices[index];
      const categoryStyle = getCategoryStyle(cat.category);
      const color = slice?.color ?? categoryStyle.color;
      const gradient = slice?.gradient ?? getGradientPair(color);
      return {
        cat,
        percent,
        color,
        gradient,
        categoryStyle,
        formattedAmount: formatCurrency(cat.currentAmount, currency),
      };
    });
  }, [rankedCategories, categoryView, totalSpend, currency, donutSlices]);

  const activeCategory =
    activeSliceIndex !== null ? donutSlices[activeSliceIndex] : null;
  const categoryCountLabel =
    donutSlices.length === 1 ? '1 category' : `${donutSlices.length} categories`;

  const cashflowTotals = useMemo(() => {
    const totalInflow = cashflow.reduce((sum, p) => sum + (p.income || 0), 0);
    const totalOutflow = cashflow.reduce((sum, p) => sum + (p.expense || 0), 0);
    return {
      totalInflow,
      totalOutflow,
      netFlow: totalInflow - totalOutflow,
    };
  }, [cashflow]);

  return (
    <div className="space-y-4">
      {/* ── Unified Period Bar: Single-Row Granularity Switcher + Stepper ── */}
      <div className="flex flex-nowrap items-center justify-between gap-1.5 sm:gap-2 finance-glass-card rounded-2xl border px-2 py-1.5 sm:px-3 sm:py-2">
        <SegmentedControl
          aria-label="Analytics period granularity"
          selectedKeys={[periodMode]}
          onSelectionChange={(keys) => {
            const next = Array.from(keys)[0] as 'month' | 'year' | 'all' | undefined;
            if (next) handleModeChange(next);
          }}
          className="shrink-0"
        >
          <SegmentedControlItem
            id="month"
            className="px-2 py-0.5 text-[11px] sm:px-2.5 sm:py-1 sm:text-xs"
          >
            Month
          </SegmentedControlItem>
          <SegmentedControlItem
            id="year"
            className="px-2 py-0.5 text-[11px] sm:px-2.5 sm:py-1 sm:text-xs"
          >
            Year
          </SegmentedControlItem>
          <SegmentedControlItem
            id="all"
            className="px-2 py-0.5 text-[11px] sm:px-2.5 sm:py-1 sm:text-xs"
          >
            All
          </SegmentedControlItem>
        </SegmentedControl>

        <ButtonGroup size="small" aria-label="Switch period" className="shrink-0">
          <ButtonGroupItem
            iconOnly
            leadingIcon={RiArrowLeftSLine}
            aria-label="Previous period"
            onClick={handlePrevPeriod}
            disabled={activePeriodIndex <= 0}
            className="h-7 w-7 sm:h-7.5 sm:w-7.5"
          />
          <ButtonGroupItem
            className="h-7 px-2 sm:h-7.5 sm:px-3 font-mono text-[11px] sm:text-caption-1-semibold text-text-primary cursor-default hover:bg-background-primary-default whitespace-nowrap"
            tabIndex={-1}
          >
            {activePeriod}
          </ButtonGroupItem>
          <ButtonGroupItem
            iconOnly
            leadingIcon={RiArrowRightSLine}
            aria-label="Next period"
            onClick={handleNextPeriod}
            disabled={activePeriodIndex >= periods.length - 1}
            className="h-7 w-7 sm:h-7.5 sm:w-7.5"
          />
        </ButtonGroup>
      </div>

      {/* ── Compact 3-Column Velocity Strip (Frosted Glass + Spotlight) ── */}
      <SpotlightCard
        spotlightColor="rgba(139, 92, 246, 0.14)"
        className="finance-glass-card rounded-3xl border bg-linear-to-br from-emerald-500/[0.04] via-transparent to-violet-500/[0.04] overflow-hidden"
      >
        <div className="grid grid-cols-3 divide-x divide-separator-border">
          <div className="min-w-0 px-3 py-3 sm:px-4">
            <div className="flex items-center justify-between gap-1 text-[11px] font-medium text-text-secondary">
              <span className="flex items-center gap-1 truncate">
                <ArrowDownLeft className="size-3 text-emerald-500 shrink-0" aria-hidden />
                <span>Income</span>
              </span>
              <span className="hidden sm:inline font-mono text-[10px] text-emerald-600 dark:text-emerald-400">
                {(mom?.incomeMoMPercent ?? 0) >= 0 ? '+' : ''}
                {mom?.incomeMoMPercent ?? 0}%
              </span>
            </div>
            <div className="mt-1 font-mono text-body-semibold sm:text-title-3-semibold text-text-primary tabular-nums truncate">
              <FlipCounter value={formatCurrency(mom?.currentIncome ?? 0, currency)} />
            </div>
          </div>

          <div className="min-w-0 px-3 py-3 sm:px-4">
            <div className="flex items-center justify-between gap-1 text-[11px] font-medium text-text-secondary">
              <span className="flex items-center gap-1 truncate">
                <ArrowUpRight className="size-3 text-rose-500 shrink-0" aria-hidden />
                <span>Burn</span>
              </span>
              <span className="hidden sm:inline font-mono text-[10px] text-rose-600 dark:text-rose-400">
                {(mom?.expenseMoMPercent ?? 0) >= 0 ? '+' : ''}
                {mom?.expenseMoMPercent ?? 0}%
              </span>
            </div>
            <div className="mt-1 font-mono text-body-semibold sm:text-title-3-semibold text-text-primary tabular-nums truncate">
              <FlipCounter value={formatCurrency(mom?.currentExpense ?? 0, currency)} />
            </div>
          </div>

          <div className="min-w-0 px-3 py-3 sm:px-4">
            <div className="flex items-center justify-between gap-1 text-[11px] font-medium text-text-secondary">
              <span className="flex items-center gap-1 truncate">
                <Percent className="size-3 text-accent-500 shrink-0" aria-hidden />
                <span>Saved</span>
              </span>
              <span className="hidden sm:inline font-mono text-[10px] text-text-tertiary">
                30%+ goal
              </span>
            </div>
            <div className="mt-1 font-mono text-body-semibold sm:text-title-3-semibold text-accent-600 dark:text-accent-400 tabular-nums truncate">
              <FlipCounter value={`${mom?.netSavingsRate ?? 0}%`} />
            </div>
          </div>
        </div>
      </SpotlightCard>

      {/* ── Spending Distribution & Top Categories ── */}
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-12">
        {/* Compact Spending Distribution Card (Left 5 Cols) */}
        <section className="finance-glass-card rounded-3xl border p-4 sm:p-5 lg:col-span-5 space-y-4">
          <div className="flex items-center justify-between gap-2">
            <h3 className="flex items-center gap-2 text-body-semibold text-text-primary">
              <PieIcon className="size-4 text-accent-500" aria-hidden />
              <span>Spending Distribution</span>
            </h3>
            <span className="rounded-full border border-separator-border bg-background-secondary-default px-2.5 py-0.5 font-mono text-[11px] text-text-secondary tabular-nums">
              {categoryCountLabel}
            </span>
          </div>

          {donutSlices.length <= 2 ? (
            /* When 1-2 categories exist, use a crisp horizontal allocation bar instead of a giant empty ring */
            <div className="space-y-3 pt-1">
              <div className="flex items-baseline justify-between gap-2">
                <span className="text-caption-1-medium text-text-secondary">Total Expenses</span>
                <span className="font-mono text-title-2-bold text-text-primary tabular-nums">
                  <FlipCounter value={formatCurrency(totalSpend, currency)} />
                </span>
              </div>

              <div className="flex h-3 w-full overflow-hidden rounded-full bg-background-tertiary-default gap-0.5">
                {donutSlices.map((slice) => (
                  <div
                    key={slice.category}
                    className="h-full first:rounded-l-full last:rounded-r-full transition-[width] duration-500"
                    style={{
                      width: `${Math.max(4, slice.percent)}%`,
                      background: `linear-gradient(90deg, ${slice.gradient[0]}, ${slice.gradient[1]})`,
                    }}
                    title={`${slice.category}: ${slice.percent}%`}
                  />
                ))}
              </div>

              <div className="flex flex-wrap items-center gap-2">
                {donutSlices.map((slice) => (
                  <span
                    key={slice.category}
                    className="inline-flex items-center gap-1.5 rounded-full border border-separator-border bg-background-secondary-default px-2.5 py-1 text-caption-1-medium text-text-primary"
                  >
                    <span
                      className="size-2 rounded-full shrink-0"
                      style={{
                        background: `linear-gradient(135deg, ${slice.gradient[0]}, ${slice.gradient[1]})`,
                      }}
                    />
                    <span>{slice.category}</span>
                    <span className="font-mono text-text-secondary tabular-nums">
                      {slice.percent}%
                    </span>
                  </span>
                ))}
              </div>
            </div>
          ) : (
            /* 3+ categories: Compact horizontal Donut + interactive legend */
            <div className="grid grid-cols-[auto_1fr] items-center gap-4">
              <div className="relative flex size-32 sm:size-36 shrink-0 items-center justify-center">
                <svg
                  className="size-full -rotate-90 transform"
                  viewBox="0 0 130 130"
                  aria-label="Spending distribution donut chart"
                >
                  <defs>
                    {donutSlices.map((slice, index) => (
                      <linearGradient
                        key={`grad-${slice.category}`}
                        id={`analytics-donut-grad-${index}`}
                        x1="0%"
                        y1="0%"
                        x2="100%"
                        y2="100%"
                      >
                        <stop offset="0%" stopColor={slice.gradient[0]} />
                        <stop offset="100%" stopColor={slice.gradient[1]} />
                      </linearGradient>
                    ))}
                  </defs>
                  <circle
                    cx="65"
                    cy="65"
                    r={radius}
                    className="stroke-background-tertiary-default"
                    strokeWidth="15"
                    fill="none"
                  />
                  {donutSlices.map((slice, index) => {
                    const isActive = activeSliceIndex === index;
                    const isDimmed = activeSliceIndex !== null && !isActive;
                    return (
                      <circle
                        key={slice.category}
                        cx="65"
                        cy="65"
                        r={radius}
                        fill="none"
                        stroke={`url(#analytics-donut-grad-${index})`}
                        strokeWidth={isActive ? 19 : 15}
                        strokeDasharray={`${slice.strokeLength} ${circumference}`}
                        strokeDashoffset={slice.strokeDashoffset}
                        strokeLinecap="butt"
                        className={cx(
                          'cursor-pointer transition-[stroke-width,opacity] duration-200',
                          isDimmed ? 'opacity-45' : 'opacity-100'
                        )}
                        onMouseEnter={() => setActiveSliceIndex(index)}
                        onMouseLeave={() => setActiveSliceIndex(null)}
                        onClick={() => setActiveSliceIndex(isActive ? null : index)}
                      />
                    );
                  })}
                </svg>

                <div className="pointer-events-none absolute inset-0 flex flex-col items-center justify-center px-3 text-center">
                  <span className="max-w-19.5 truncate text-[10px] font-medium text-text-secondary">
                    {activeCategory ? activeCategory.category : 'Total'}
                  </span>
                  <span className="font-mono text-body-semibold text-text-primary tabular-nums">
                    {formatCurrency(
                      activeCategory ? activeCategory.amount : totalSpend,
                      currency
                    )}
                  </span>
                  {activeCategory && (
                    <span className="font-mono text-[10px] text-accent-600 dark:text-accent-300">
                      {activeCategory.percent}%
                    </span>
                  )}
                </div>
              </div>

              <div className="min-w-0 space-y-1.5">
                {donutSlices.slice(0, 5).map((slice, i) => {
                  const isSelected = activeSliceIndex === i;
                  return (
                    <button
                      key={slice.category}
                      type="button"
                      onClick={() => setActiveSliceIndex(isSelected ? null : i)}
                      onMouseEnter={() => setActiveSliceIndex(i)}
                      onMouseLeave={() => setActiveSliceIndex(null)}
                      className={cx(
                        'flex w-full items-center justify-between gap-2 rounded-xl px-2 py-1 text-left text-caption-1-medium transition-colors cursor-pointer',
                        isSelected
                          ? 'bg-accent-500/10 text-text-primary'
                          : 'text-text-secondary hover:bg-background-secondary-default hover:text-text-primary'
                      )}
                    >
                      <span className="flex min-w-0 items-center gap-1.5">
                        <span
                          className="size-2 rounded-full shrink-0"
                          style={{
                            background: `linear-gradient(135deg, ${slice.gradient[0]}, ${slice.gradient[1]})`,
                          }}
                        />
                        <span className="truncate">{slice.category}</span>
                      </span>
                      <span className="font-mono text-[11px] text-text-tertiary tabular-nums shrink-0">
                        {slice.percent}%
                      </span>
                    </button>
                  );
                })}
              </div>
            </div>
          )}
        </section>

        {/* Top Categories Breakdown with Filter Dropdown & Collapsible List (Right 7 Cols) */}
        <section className="rounded-3xl border border-separator-border bg-background-primary-default p-4 sm:p-5 shadow-card lg:col-span-7 space-y-3">
          <div className="flex items-center justify-between gap-2">
            <button
              type="button"
              onClick={() => setIsCategoriesOpen((prev) => !prev)}
              aria-expanded={isCategoriesOpen}
              className="flex items-center gap-1.5 text-body-semibold text-text-primary cursor-pointer outline-none"
            >
              <span>Top Categories</span>
              {isCategoriesOpen ? (
                <ChevronUp className="size-4 text-text-tertiary" aria-hidden />
              ) : (
                <ChevronDown className="size-4 text-text-tertiary" aria-hidden />
              )}
            </button>

            <Select
              aria-label="Category breakdown limit"
              selectedKey={categoryView}
              onSelectionChange={(key) => {
                if (key) setCategoryView(String(key) as 'all' | 'top3' | 'top5');
              }}
              size="sm"
              triggerClassName="min-w-24"
            >
              <SelectItem id="top3" textValue="Top 3">
                Top 3
              </SelectItem>
              <SelectItem id="top5" textValue="Top 5">
                Top 5
              </SelectItem>
              <SelectItem id="all" textValue="All">
                All ({rankedCategories.length})
              </SelectItem>
            </Select>
          </div>

          {isCategoriesOpen && (
            <div className="td-section-collapse divide-y divide-separator-border">
              {rankedItems.map(({ cat, percent, gradient, categoryStyle, formattedAmount }, index) => {
                const CategoryIcon = categoryStyle.icon;
                const isHovered = activeSliceIndex === index;

                return (
                  <div
                    key={cat.category}
                    role="button"
                    tabIndex={0}
                    onMouseEnter={() => setActiveSliceIndex(index)}
                    onMouseLeave={() => setActiveSliceIndex(null)}
                    onClick={() => setActiveSliceIndex(isHovered ? null : index)}
                    onKeyDown={(e) => {
                      if (e.key === 'Enter' || e.key === ' ') {
                        e.preventDefault();
                        setActiveSliceIndex(isHovered ? null : index);
                      }
                    }}
                    className={cx(
                      'py-2.5 first:pt-1 last:pb-1 space-y-2 cursor-pointer transition-colors outline-none',
                      isHovered && 'bg-accent-500/4 -mx-2 px-2 rounded-xl'
                    )}
                  >
                    <div className="flex items-center justify-between gap-3">
                      <div className="flex min-w-0 flex-1 items-center gap-2.5">
                        <div
                          className={cx(
                            'flex size-8 shrink-0 items-center justify-center rounded-full border',
                            categoryStyle.lightBg,
                            categoryStyle.darkBg
                          )}
                        >
                          <CategoryIcon className="size-4" aria-hidden />
                        </div>
                        <div className="min-w-0 flex-1">
                          <div className="truncate text-body-medium text-text-primary">
                            {cat.category}
                          </div>
                          <div className="flex items-center gap-2 text-[11px] font-mono text-text-tertiary tabular-nums">
                            <span>{percent.toFixed(1)}%</span>
                            {cat.changePercent !== undefined && cat.changePercent !== 0 && (
                              <span
                                className={cx(
                                  'rounded-full px-1.5 py-0.5 text-[10.5px]',
                                  cat.changePercent <= 0
                                    ? 'bg-emerald-500/12 text-emerald-600 dark:text-emerald-400'
                                    : 'bg-background-tertiary-default text-text-secondary'
                                )}
                              >
                                {cat.changePercent >= 0 ? '+' : ''}
                                {cat.changePercent}% vs last mo
                              </span>
                            )}
                          </div>
                        </div>
                      </div>

                      <div className="shrink-0 font-mono text-body-semibold text-text-primary tabular-nums">
                        {formattedAmount}
                      </div>
                    </div>

                    <div className="h-1.5 w-full overflow-hidden rounded-full bg-background-tertiary-default">
                      <div
                        className="h-full rounded-full transition-[width] duration-500 ease-out"
                        style={{
                          width: `${Math.min(100, Math.max(3, percent))}%`,
                          background: `linear-gradient(90deg, ${gradient[0]}, ${gradient[1]})`,
                        }}
                      />
                    </div>
                  </div>
                );
              })}
            </div>
          )}
        </section>
      </div>

      {/* ── Month-over-Month Cashflow Bar Chart ── */}
      <section className="space-y-3 rounded-3xl border border-separator-border bg-background-primary-default p-4 sm:p-5 shadow-card">
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div className="flex flex-wrap items-center gap-3">
            <h3 className="flex items-center gap-2 text-body-semibold text-text-primary">
              <BarChart3 className="size-4 text-accent-500" aria-hidden />
              <span>Monthly Cashflow</span>
            </h3>
            <div className="flex items-center gap-2 text-[11px] font-mono tabular-nums">
              <span className="rounded-full bg-emerald-500/10 px-2 py-0.5 text-emerald-700 dark:text-emerald-300">
                In {formatCurrency(cashflowTotals.totalInflow, currency)}
              </span>
              <span className="rounded-full bg-rose-500/10 px-2 py-0.5 text-rose-700 dark:text-rose-300">
                Out {formatCurrency(cashflowTotals.totalOutflow, currency)}
              </span>
            </div>
          </div>

          <div className="flex items-center gap-3 text-caption-1-medium">
            <div className="flex items-center gap-1.5">
              <span className="size-2 rounded-full bg-linear-to-r from-emerald-400 to-emerald-600" />
              <span className="text-text-secondary">Inflow</span>
            </div>
            <div className="flex items-center gap-1.5">
              <span className="size-2 rounded-full bg-linear-to-r from-rose-400 to-rose-600" />
              <span className="text-text-secondary">Outflow</span>
            </div>
          </div>
        </div>

        <div className="h-56 w-full sm:h-64">
          {isLoading ? (
            <div className="flex h-full items-center justify-center text-body-2-regular text-text-secondary">
              Loading timeline...
            </div>
          ) : cashflow.length === 0 ? (
            <div className="flex h-full items-center justify-center text-body-2-regular text-text-secondary">
              No historical entries found for the past 6 months.
            </div>
          ) : (
            <ResponsiveContainer width="100%" height="100%">
              <BarChart
                data={cashflow}
                margin={{ top: 8, right: 8, left: -18, bottom: 0 }}
                barCategoryGap="24%"
              >
                <defs>
                  <linearGradient id="cashflowInGrad" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="0%" stopColor="#34d399" />
                    <stop offset="100%" stopColor="#059669" />
                  </linearGradient>
                  <linearGradient id="cashflowOutGrad" x1="0" y1="0" x2="0" y2="1">
                    <stop offset="0%" stopColor="#fb7185" />
                    <stop offset="100%" stopColor="#e11d48" />
                  </linearGradient>
                </defs>
                <CartesianGrid
                  strokeDasharray="3 3"
                  stroke="var(--color-separator-border)"
                  vertical={false}
                />
                <XAxis
                  dataKey="label"
                  tick={{ fill: 'var(--color-text-secondary)', fontSize: 11 }}
                  tickLine={false}
                  axisLine={false}
                />
                <YAxis
                  tick={{ fill: 'var(--color-text-secondary)', fontSize: 11 }}
                  tickLine={false}
                  axisLine={false}
                  tickFormatter={(val) =>
                    `${val >= 1000 ? `${(val / 1000).toFixed(0)}k` : val}`
                  }
                />
                <Tooltip
                  cursor={{ fill: 'var(--color-background-secondary-default)', opacity: 0.6 }}
                  content={<CashflowTooltip currency={currency} />}
                />
                <Bar dataKey="income" name="Inflow" fill="url(#cashflowInGrad)" maxBarSize={36} radius={[6, 6, 0, 0]} />
                <Bar dataKey="expense" name="Outflow" fill="url(#cashflowOutGrad)" maxBarSize={36} radius={[6, 6, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          )}
        </div>
      </section>
    </div>
  );
};
