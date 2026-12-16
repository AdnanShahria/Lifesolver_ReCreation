import React, { useMemo, useState } from 'react';
import { parseDate } from '@internationalized/date';
import {
  Layers,
  Tag,
  ShoppingBag,
  Utensils,
  Coffee,
  Heart,
  TrendingUp,
  Gift,
  HeartHandshake,
  Home,
  Tv,
  Zap,
  Plane,
  Briefcase,
  DollarSign,
  Smartphone,
  CreditCard,
  Landmark,
  Banknote,
  Wallet,
  Pencil
} from 'lucide-react';
import {
  RiAddLine,
  RiArrowLeftSLine,
  RiArrowRightSLine,
  RiCloseLine,
  RiDeleteBin6Line,
  RiFilter3Line
} from '@remixicon/react';
import { Button } from '@/components/base/buttons/button';
import { DatePicker } from '@/components/base/date-picker/date-picker';
import {
  Drawer,
  DrawerBody,
  DrawerFooter,
  DrawerHeader,
} from '@/components/base/drawer/drawer';
import { SearchField } from '@/components/base/search-field/search-field';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { Select, SelectItem } from '@/components/base/select/select';
import { RollableCalendarStrip } from '@/components/libraries/bencho/RollableCalendarStrip';
import { cx } from '@/utils/cx';
import type { Transaction, FinancialAccount } from '../types';
import { formatCurrency, useDeleteTransaction, useAccounts } from '../hooks/useFinance';
import { CATEGORY_ICON_MAP, getCategoryCustomOverride } from '../utils/categories';

export interface LedgerTableProps {
  transactions: Transaction[];
  isLoading: boolean;
  currency: string;
  isSpecialMode?: boolean;
  onOpenCreateModal: () => void;
  onEditTransaction?: (tx: Transaction) => void;
  isFilterDrawerOpen?: boolean;
  onFilterDrawerOpenChange?: (open: boolean) => void;
  onActiveFiltersChange?: (active: boolean) => void;
}

// ── Category Icon & Pastel Palette Mapping ──────────────────────────
export interface CategoryStyle {
  icon: React.ComponentType<{ className?: string }>;
  lightBg: string;
  darkBg: string;
  color: string;
}

const CUSTOM_COLOR_CLASSES: Record<string, { lightBg: string; darkBg: string }> = {
  '#f43f5e': { lightBg: 'bg-rose-100 text-rose-600 border-rose-200/80', darkBg: 'dark:bg-rose-500/20 dark:text-rose-300 dark:border-rose-500/30' },
  '#f97316': { lightBg: 'bg-orange-100 text-orange-600 border-orange-200/80', darkBg: 'dark:bg-orange-500/20 dark:text-orange-300 dark:border-orange-500/30' },
  '#f59e0b': { lightBg: 'bg-amber-100 text-amber-700 border-amber-200/80', darkBg: 'dark:bg-amber-500/20 dark:text-amber-300 dark:border-amber-500/30' },
  '#10b981': { lightBg: 'bg-emerald-100 text-emerald-700 border-emerald-200/80', darkBg: 'dark:bg-emerald-500/20 dark:text-emerald-300 dark:border-emerald-500/30' },
  '#14b8a6': { lightBg: 'bg-teal-100 text-teal-700 border-teal-200/80', darkBg: 'dark:bg-teal-500/20 dark:text-teal-300 dark:border-teal-500/30' },
  '#06b6d4': { lightBg: 'bg-cyan-100 text-cyan-700 border-cyan-200/80', darkBg: 'dark:bg-cyan-500/20 dark:text-cyan-300 dark:border-cyan-500/30' },
  '#3b82f6': { lightBg: 'bg-blue-100 text-blue-600 border-blue-200/80', darkBg: 'dark:bg-blue-500/20 dark:text-blue-300 dark:border-blue-500/30' },
  '#6366f1': { lightBg: 'bg-indigo-100 text-indigo-600 border-indigo-200/80', darkBg: 'dark:bg-indigo-500/20 dark:text-indigo-300 dark:border-indigo-500/30' },
  '#8b5cf6': { lightBg: 'bg-purple-100 text-purple-600 border-purple-200/80', darkBg: 'dark:bg-purple-500/20 dark:text-purple-300 dark:border-purple-500/30' },
  '#ec4899': { lightBg: 'bg-pink-100 text-pink-600 border-pink-200/80', darkBg: 'dark:bg-pink-500/20 dark:text-pink-300 dark:border-pink-500/30' },
};

export function getCategoryStyle(categoryName: string): CategoryStyle {
  const custom = getCategoryCustomOverride(categoryName);
  if (custom && (custom.color || custom.iconKey)) {
    const customIcon = (custom.iconKey && CATEGORY_ICON_MAP[custom.iconKey]) || Tag;
    const customColor = (custom.color || '#8b5cf6').toLowerCase();
    const tone = CUSTOM_COLOR_CLASSES[customColor] ?? CUSTOM_COLOR_CLASSES['#8b5cf6'];
    return {
      icon: customIcon,
      lightBg: tone.lightBg,
      darkBg: tone.darkBg,
      color: customColor,
    };
  }

  const cat = (categoryName || '').toLowerCase().trim();

  // Shopping & Hardware
  if (cat.includes('shop') || cat.includes('store') || cat.includes('cloth') || cat.includes('mall') || cat.includes('beauty')) {
    return {
      icon: ShoppingBag,
      lightBg: 'bg-rose-100 text-rose-600 border-rose-200/80',
      darkBg: 'dark:bg-rose-500/20 dark:text-rose-300 dark:border-rose-500/30',
      color: '#f43f5e'
    };
  }

  // Food & Dining & Groceries
  if (cat.includes('food') || cat.includes('dine') || cat.includes('dining') || cat.includes('grocer') || cat.includes('restaurant') || cat.includes('supermarket')) {
    return {
      icon: Utensils,
      lightBg: 'bg-orange-100 text-orange-600 border-orange-200/80',
      darkBg: 'dark:bg-orange-500/20 dark:text-orange-300 dark:border-orange-500/30',
      color: '#f97316'
    };
  }

  // Snacks & Coffee
  if (cat.includes('snack') || cat.includes('coffee') || cat.includes('cafe') || cat.includes('tea') || cat.includes('drink')) {
    return {
      icon: Coffee,
      lightBg: 'bg-amber-100 text-amber-700 border-amber-200/80',
      darkBg: 'dark:bg-amber-500/20 dark:text-amber-300 dark:border-amber-500/30',
      color: '#f59e0b'
    };
  }

  // Pets & Animals
  if (cat.includes('pet') || cat.includes('dog') || cat.includes('cat') || cat.includes('vet')) {
    return {
      icon: Heart,
      lightBg: 'bg-yellow-100 text-yellow-700 border-yellow-200/80',
      darkBg: 'dark:bg-yellow-500/20 dark:text-yellow-300 dark:border-yellow-500/30',
      color: '#eab308'
    };
  }

  // Investments & Dividends & Capital
  if (cat.includes('invest') || cat.includes('dividend') || cat.includes('stock') || cat.includes('crypto') || cat.includes('asset') || cat.includes('capital')) {
    return {
      icon: TrendingUp,
      lightBg: 'bg-emerald-100 text-emerald-700 border-emerald-200/80',
      darkBg: 'dark:bg-emerald-500/20 dark:text-emerald-300 dark:border-emerald-500/30',
      color: '#10b981'
    };
  }

  // Gift & Celebrations
  if (cat.includes('gift') || cat.includes('present') || cat.includes('birthday')) {
    return {
      icon: Gift,
      lightBg: 'bg-pink-100 text-pink-600 border-pink-200/80',
      darkBg: 'dark:bg-pink-500/20 dark:text-pink-300 dark:border-pink-500/30',
      color: '#ec4899'
    };
  }

  // Donate & Charity
  if (cat.includes('donate') || cat.includes('charity') || cat.includes('zakat') || cat.includes('help')) {
    return {
      icon: HeartHandshake,
      lightBg: 'bg-fuchsia-100 text-fuchsia-700 border-fuchsia-200/80',
      darkBg: 'dark:bg-fuchsia-500/20 dark:text-fuchsia-300 dark:border-fuchsia-500/30',
      color: '#d946ef'
    };
  }

  // Home & Rent & Living
  if (cat.includes('home') || cat.includes('rent') || cat.includes('house') || cat.includes('living') || cat.includes('mortgage')) {
    return {
      icon: Home,
      lightBg: 'bg-blue-100 text-blue-600 border-blue-200/80',
      darkBg: 'dark:bg-blue-500/20 dark:text-blue-300 dark:border-blue-500/30',
      color: '#3b82f6'
    };
  }

  // Subscriptions & Software & Streaming
  if (
    cat.includes('sub') ||
    cat.includes('soft') ||
    cat.includes('saas') ||
    cat.includes('netflix') ||
    cat.includes('spotify') ||
    cat.includes('entertain') ||
    cat.includes('movie') ||
    cat.includes('stream') ||
    cat.includes('game') ||
    cat.includes('fun')
  ) {
    return {
      icon: Tv,
      lightBg: 'bg-purple-100 text-purple-600 border-purple-200/80',
      darkBg: 'dark:bg-purple-500/20 dark:text-purple-300 dark:border-purple-500/30',
      color: '#8b5cf6'
    };
  }

  // Utilities & Bills & Electricity
  if (cat.includes('util') || cat.includes('elect') || cat.includes('water') || cat.includes('gas') || cat.includes('bill') || cat.includes('internet')) {
    return {
      icon: Zap,
      lightBg: 'bg-cyan-100 text-cyan-700 border-cyan-200/80',
      darkBg: 'dark:bg-cyan-500/20 dark:text-cyan-300 dark:border-cyan-500/30',
      color: '#06b6d4'
    };
  }

  // Travel & Transport & Fuel
  if (cat.includes('travel') || cat.includes('trans') || cat.includes('flight') || cat.includes('uber') || cat.includes('taxi') || cat.includes('fuel') || cat.includes('car')) {
    return {
      icon: Plane,
      lightBg: 'bg-indigo-100 text-indigo-600 border-indigo-200/80',
      darkBg: 'dark:bg-indigo-500/20 dark:text-indigo-300 dark:border-indigo-500/30',
      color: '#6366f1'
    };
  }

  // Freelance & Client Work
  if (cat.includes('free') || cat.includes('client') || cat.includes('project') || cat.includes('contract')) {
    return {
      icon: Briefcase,
      lightBg: 'bg-teal-100 text-teal-700 border-teal-200/80',
      darkBg: 'dark:bg-teal-500/20 dark:text-teal-300 dark:border-teal-500/30',
      color: '#14b8a6'
    };
  }

  // Salary & Wages
  if (cat.includes('salar') || cat.includes('wage') || cat.includes('payroll') || cat.includes('job')) {
    return {
      icon: DollarSign,
      lightBg: 'bg-emerald-100 text-emerald-700 border-emerald-200/80',
      darkBg: 'dark:bg-emerald-500/20 dark:text-emerald-300 dark:border-emerald-500/30',
      color: '#10b981'
    };
  }

  // Miscellaneous / Default fallback
  return {
    icon: Tag,
    lightBg: 'bg-background-tertiary-default text-text-secondary border-separator-border',
    darkBg: '',
    color: '#a1a1aa'
  };
}

// ── Account Chip Badge Helper ──────────────────────────────────────
function getAccountChipStyle(accountName?: string | null) {
  const name = (accountName || '').toLowerCase().trim();

  if (name.includes('bkash')) {
    return {
      label: accountName || 'bKash',
      badgeClass: 'bg-pink-500/10 text-pink-700 dark:text-pink-300 border border-pink-500/20',
      icon: Smartphone
    };
  }
  if (name.includes('paypal')) {
    return {
      label: accountName || 'PayPal',
      badgeClass: 'bg-sky-500/10 text-sky-700 dark:text-sky-300 border border-sky-500/20',
      icon: CreditCard
    };
  }
  if (name.includes('cash')) {
    return {
      label: accountName || 'Cash',
      badgeClass: 'bg-emerald-500/10 text-emerald-700 dark:text-emerald-300 border border-emerald-500/20',
      icon: Banknote
    };
  }
  if (name.includes('chase') || name.includes('bank') || name.includes('check') || name.includes('saving')) {
    return {
      label: accountName || 'Bank',
      badgeClass: 'bg-violet-500/10 text-violet-700 dark:text-violet-300 border border-violet-500/20',
      icon: Landmark
    };
  }

  return {
    label: accountName || 'Cash',
    badgeClass: 'bg-background-secondary-default text-text-secondary border border-separator-border',
    icon: Wallet
  };
}

// ── Daily Date Formatter ('9/1 Thursday') ──────────────────────────
function formatDailyHeader(dateStr: string): string {
  try {
    const parts = dateStr.split('-');
    if (parts.length === 3) {
      const year = parseInt(parts[0], 10);
      const month = parseInt(parts[1], 10) - 1;
      const day = parseInt(parts[2], 10);
      const d = new Date(year, month, day);
      const dayOfWeek = d.toLocaleDateString('en-US', { weekday: 'long' });
      return `${month + 1}/${day} ${dayOfWeek}`;
    }
    const d = new Date(dateStr);
    return `${d.getMonth() + 1}/${d.getDate()} ${d.toLocaleDateString('en-US', { weekday: 'long' })}`;
  } catch {
    return dateStr;
  }
}

function getTodayIso(): string {
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
}

function shiftIsoDate(iso: string, deltaDays: number): string {
  const [y, m, d] = iso.split('-').map(Number);
  const dt = new Date(y, (m || 1) - 1, (d || 1) + deltaDays);
  return `${dt.getFullYear()}-${String(dt.getMonth() + 1).padStart(2, '0')}-${String(dt.getDate()).padStart(2, '0')}`;
}

function shiftMonthKey(monthKey: string, deltaMonths: number): string {
  const [y, m] = monthKey.split('-').map(Number);
  const dt = new Date(y, (m || 1) - 1 + deltaMonths, 1);
  return `${dt.getFullYear()}-${String(dt.getMonth() + 1).padStart(2, '0')}`;
}

function formatMonthLabel(monthKey: string): string {
  const [y, m] = monthKey.split('-').map(Number);
  const dt = new Date(y, (m || 1) - 1, 1);
  return dt.toLocaleDateString('en-US', { month: 'short', year: 'numeric' });
}

function safeParseDateValue(iso: string) {
  try {
    return parseDate(iso);
  } catch {
    return parseDate(getTodayIso());
  }
}

const SOFT_FILTER_LABEL = 'text-caption-1-medium text-text-tertiary/75 font-medium';

export const LedgerTable: React.FC<LedgerTableProps> = ({
  transactions,
  isLoading,
  currency,
  isSpecialMode = false,
  onOpenCreateModal,
  onEditTransaction,
  isFilterDrawerOpen: controlledFilterOpen,
  onFilterDrawerOpenChange,
  onActiveFiltersChange,
}) => {
  const [searchTerm, setSearchTerm] = useState('');
  const [typeFilter, setTypeFilter] = useState<'all' | 'income' | 'expense'>('all');
  const [categoryFilter, setCategoryFilter] = useState<string>('all');
  const [accountFilter, setAccountFilter] = useState<string>('all');
  const [dateFilterMode, setDateFilterMode] = useState<'all' | 'date' | 'month' | 'custom'>('all');
  const [selectedDate, setSelectedDate] = useState<string>(() => getTodayIso());
  const [selectedMonth, setSelectedMonth] = useState<string>(() => getTodayIso().slice(0, 7));
  const [customStartDate, setCustomStartDate] = useState<string>(() => shiftIsoDate(getTodayIso(), -7));
  const [customEndDate, setCustomEndDate] = useState<string>(() => getTodayIso());
  const [internalFilterOpen, setInternalFilterOpen] = useState(false);
  const [expandedTxId, setExpandedTxId] = useState<string | null>(null);

  const isFilterOpen = controlledFilterOpen ?? internalFilterOpen;
  const setIsFilterOpen = (open: boolean) => {
    setInternalFilterOpen(open);
    onFilterDrawerOpenChange?.(open);
  };

  const deleteTransactionMutation = useDeleteTransaction();
  const { data: accountsData } = useAccounts();
  const accounts = accountsData?.accounts ?? [];

  const accountMap = useMemo(() => {
    const map = new Map<string, FinancialAccount>();
    accounts.forEach((acc) => map.set(acc.id, acc));
    return map;
  }, [accounts]);

  const categories = useMemo(() => {
    return Array.from(new Set(transactions.map((t) => t.category))).filter(Boolean);
  }, [transactions]);

  const filtered = useMemo(() => {
    const normalizedSearch = searchTerm.trim().toLowerCase();
    return transactions.filter((tx) => {
      const accName = tx.accountName || (tx.accountId ? accountMap.get(tx.accountId)?.name : '') || '';
      const matchesSearch =
        normalizedSearch === '' ||
        tx.category.toLowerCase().includes(normalizedSearch) ||
        (tx.description && tx.description.toLowerCase().includes(normalizedSearch)) ||
        (tx.payee && tx.payee.toLowerCase().includes(normalizedSearch)) ||
        accName.toLowerCase().includes(normalizedSearch);

      const matchesType = typeFilter === 'all' || tx.type === typeFilter;
      const matchesCategory = categoryFilter === 'all' || tx.category === categoryFilter;
      const matchesAccount = accountFilter === 'all' || tx.accountId === accountFilter || accName === accountFilter;

      const txDate = (tx.date || tx.createdAt?.slice(0, 10) || '').slice(0, 10);
      let matchesDate = true;
      if (dateFilterMode === 'date') {
        matchesDate = txDate === selectedDate;
      } else if (dateFilterMode === 'month') {
        matchesDate = txDate.startsWith(selectedMonth);
      } else if (dateFilterMode === 'custom') {
        const start = customStartDate <= customEndDate ? customStartDate : customEndDate;
        const end = customStartDate <= customEndDate ? customEndDate : customStartDate;
        matchesDate = txDate >= start && txDate <= end;
      }

      return matchesSearch && matchesType && matchesCategory && matchesAccount && matchesDate;
    });
  }, [
    transactions,
    searchTerm,
    typeFilter,
    categoryFilter,
    accountFilter,
    accountMap,
    dateFilterMode,
    selectedDate,
    selectedMonth,
    customStartDate,
    customEndDate,
  ]);

  const dailyGroups = useMemo(() => {
    const map = new Map<
      string,
      { date: string; formattedHeader: string; income: number; expense: number; items: Transaction[] }
    >();

    filtered.forEach((tx) => {
      const dateKey = tx.date || new Date(tx.createdAt).toISOString().slice(0, 10);
      if (!map.has(dateKey)) {
        map.set(dateKey, {
          date: dateKey,
          formattedHeader: formatDailyHeader(dateKey),
          income: 0,
          expense: 0,
          items: []
        });
      }
      const group = map.get(dateKey)!;
      group.items.push(tx);
      if (tx.type === 'income') {
        group.income += tx.amount;
      } else {
        group.expense += tx.amount;
      }
    });

    return Array.from(map.values()).sort((a, b) => b.date.localeCompare(a.date));
  }, [filtered]);

  const handleDelete = async (id: string, e: React.MouseEvent) => {
    e.stopPropagation();
    if (window.confirm('Are you sure you want to delete this transaction record?')) {
      await deleteTransactionMutation.mutateAsync(id);
    }
  };

  const activeFilterCount =
    (typeFilter !== 'all' ? 1 : 0) +
    (categoryFilter !== 'all' ? 1 : 0) +
    (accountFilter !== 'all' ? 1 : 0) +
    (dateFilterMode !== 'all' ? 1 : 0);

  const hasActiveFilters = searchTerm.trim() !== '' || activeFilterCount > 0;

  React.useEffect(() => {
    onActiveFiltersChange?.(activeFilterCount > 0);
  }, [activeFilterCount, onActiveFiltersChange]);

  const resetFilters = () => {
    setSearchTerm('');
    setTypeFilter('all');
    setCategoryFilter('all');
    setAccountFilter('all');
    setDateFilterMode('all');
  };

  const todayIso = useMemo(() => getTodayIso(), []);
  const activeRollerMonth = dateFilterMode === 'date' ? selectedDate.slice(0, 7) : selectedMonth;

  const { totalFilteredExpense, totalFilteredIncome } = useMemo(() => {
    let expense = 0;
    let income = 0;
    for (const tx of filtered) {
      if (tx.type === 'income') income += tx.amount;
      else expense += tx.amount;
    }
    return { totalFilteredExpense: expense, totalFilteredIncome: income };
  }, [filtered]);

  const txDatesSet = useMemo(() => {
    const set = new Set<string>();
    transactions.forEach((tx) => {
      const d = (tx.date || tx.createdAt?.slice(0, 10) || '').slice(0, 10);
      if (d) set.add(d);
    });
    return set;
  }, [transactions]);

  const monthOptions = useMemo(() => {
    const set = new Set<string>();
    const base = getTodayIso().slice(0, 7);
    for (let i = -5; i <= 2; i += 1) {
      set.add(shiftMonthKey(base, i));
    }
    transactions.forEach((tx) => {
      const m = (tx.date || tx.createdAt?.slice(0, 10) || '').slice(0, 7);
      if (m && /^\d{4}-\d{2}$/.test(m)) set.add(m);
    });
    return Array.from(set).sort((a, b) => b.localeCompare(a));
  }, [transactions]);

  return (
    <div className="space-y-2.5">
      {/* ── Rollable Calendar Strip (BoardUI + Bencho + Transitions.dev) ── */}
      <RollableCalendarStrip
        monthKey={activeRollerMonth}
        selectedDate={dateFilterMode === 'date' ? selectedDate : null}
        markedDates={txDatesSet}
        todayIso={todayIso}
        expenseLabel={`-${formatCurrency(totalFilteredExpense, currency)}`}
        incomeLabel={formatCurrency(totalFilteredIncome, currency)}
        onPrevMonth={() => {
          const prev = shiftMonthKey(activeRollerMonth, -1);
          setSelectedMonth(prev);
          if (dateFilterMode === 'date') setSelectedDate(`${prev}-01`);
        }}
        onNextMonth={() => {
          const next = shiftMonthKey(activeRollerMonth, 1);
          setSelectedMonth(next);
          if (dateFilterMode === 'date') setSelectedDate(`${next}-01`);
        }}
        onSelectDate={(iso) => {
          setSelectedMonth(iso.slice(0, 7));
          setSelectedDate(iso);
          setDateFilterMode('date');
        }}
        onClearDate={() => setDateFilterMode('all')}
      />

      {/* ── Desktop Search & Filter Bar (Mobile uses Bottom Action Dock) ── */}
      <div className="hidden sm:flex items-center gap-2 rounded-2xl border border-black/10 dark:border-white/12 bg-background-primary-default p-2 shadow-card">
        <SearchField
          aria-label="Search transactions"
          placeholder="Search payee, category, account..."
          value={searchTerm}
          onChange={setSearchTerm}
          shape="rounded"
          size="small"
          className="min-w-0 flex-1"
        />

        <button
          type="button"
          onClick={() => setIsFilterOpen(true)}
          aria-label="Filter transactions"
          className={cx(
            'td-pressable relative inline-flex h-8 shrink-0 items-center gap-1.5 rounded-xl border px-3 text-caption-1-semibold transition-colors cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring',
            activeFilterCount > 0
              ? 'border-accent-500/40 bg-accent-500/10 text-accent-600 dark:text-accent-300'
              : 'border-separator-border bg-background-secondary-default text-text-secondary hover:text-text-primary'
          )}
        >
          <RiFilter3Line className="size-3.5" aria-hidden />
          <span>Filters</span>
          {activeFilterCount > 0 && (
            <span className="inline-flex size-4 items-center justify-center rounded-full bg-accent-600 text-[10px] font-bold text-text-white tabular-nums">
              {activeFilterCount}
            </span>
          )}
        </button>

        {hasActiveFilters && (
          <button
            type="button"
            onClick={resetFilters}
            className="td-pressable inline-flex size-8 shrink-0 items-center justify-center rounded-xl border border-separator-border bg-background-secondary-default text-text-secondary hover:text-text-primary cursor-pointer"
            title="Reset filters"
            aria-label="Reset filters"
          >
            <RiCloseLine className="size-4" aria-hidden />
          </button>
        )}

        <Button
          variant="primary"
          size="small"
          leadingIcon={RiAddLine}
          onClick={onOpenCreateModal}
          className="text-text-white td-pressable shrink-0"
        >
          {isSpecialMode ? 'Capital Entry' : 'Add'}
        </Button>
      </div>

      {/* ── Filter Drawer (BoardUI Bottom Sheet — Flush Edge-to-Edge on Mobile) ── */}
      <Drawer
        placement="bottom"
        isOpen={isFilterOpen}
        onOpenChange={setIsFilterOpen}
      >
        {({ close }) => (
          <>
            <DrawerHeader
              title="Filter Transactions"
              titleClassName="text-text-secondary/80"
            />
            <DrawerBody>
              <div className="space-y-3.5 py-0.5">
                <SearchField
                  aria-label="Search transactions in filter drawer"
                  placeholder="Search title, payee, category, wallet..."
                  value={searchTerm}
                  onChange={setSearchTerm}
                  shape="rounded"
                  size="small"
                />

                <div className="space-y-2">
                  <div className={SOFT_FILTER_LABEL}>Date Range</div>
                  <SegmentedControl
                    aria-label="Filter transactions by date mode"
                    selectedKeys={[dateFilterMode]}
                    onSelectionChange={(keys) => {
                      const next = Array.from(keys)[0] as 'all' | 'date' | 'month' | 'custom' | undefined;
                      if (next) setDateFilterMode(next);
                    }}
                    className="grid w-full grid-cols-4"
                  >
                    <SegmentedControlItem id="all" className="justify-center">All</SegmentedControlItem>
                    <SegmentedControlItem id="date" className="justify-center">Date</SegmentedControlItem>
                    <SegmentedControlItem id="month" className="justify-center">Month</SegmentedControlItem>
                    <SegmentedControlItem id="custom" className="justify-center">Custom</SegmentedControlItem>
                  </SegmentedControl>

                  {dateFilterMode === 'date' && (
                    <div className="flex items-center justify-between gap-2 rounded-2xl border border-separator-border bg-background-secondary-default p-2.5">
                      <DatePicker
                        aria-label="Pick filter date"
                        value={safeParseDateValue(selectedDate)}
                        onChange={(val) => {
                          if (val) {
                            const iso = val.toString();
                            setSelectedDate(iso);
                            setSelectedMonth(iso.slice(0, 7));
                          }
                        }}
                        className="h-9 flex-1 justify-start"
                      />
                      <button
                        type="button"
                        onClick={() => {
                          const today = getTodayIso();
                          setSelectedDate(today);
                          setSelectedMonth(today.slice(0, 7));
                        }}
                        className="td-pressable h-9 px-3 rounded-xl border border-separator-border bg-background-primary-default text-caption-1-semibold text-text-primary cursor-pointer shrink-0"
                      >
                        Today
                      </button>
                    </div>
                  )}

                  {dateFilterMode === 'month' && (
                    <div className="space-y-2 rounded-2xl border border-separator-border bg-background-secondary-default p-2.5">
                      <div className="flex items-center justify-between gap-2">
                        <button
                          type="button"
                          onClick={() => setSelectedMonth((m) => shiftMonthKey(m, -1))}
                          aria-label="Previous month"
                          className="td-pressable flex size-8 items-center justify-center rounded-xl border border-separator-border bg-background-primary-default text-text-secondary hover:text-text-primary cursor-pointer"
                        >
                          <RiArrowLeftSLine className="size-4" />
                        </button>
                        <span className="font-mono text-body-semibold text-text-primary tabular-nums">
                          {formatMonthLabel(selectedMonth)}
                        </span>
                        <button
                          type="button"
                          onClick={() => setSelectedMonth((m) => shiftMonthKey(m, 1))}
                          aria-label="Next month"
                          className="td-pressable flex size-8 items-center justify-center rounded-xl border border-separator-border bg-background-primary-default text-text-secondary hover:text-text-primary cursor-pointer"
                        >
                          <RiArrowRightSLine className="size-4" />
                        </button>
                      </div>
                      <div className="flex items-center gap-1.5 overflow-x-auto scrollbar-none">
                        {monthOptions.map((mk) => {
                          const active = selectedMonth === mk;
                          return (
                            <button
                              key={mk}
                              type="button"
                              onClick={() => setSelectedMonth(mk)}
                              className={cx(
                                'td-pressable h-7 shrink-0 rounded-full px-2.5 font-mono text-[11px] font-semibold transition-colors cursor-pointer',
                                active
                                  ? 'bg-button-primary text-text-white shadow-xs'
                                  : 'border border-separator-border bg-background-primary-default text-text-secondary hover:text-text-primary'
                              )}
                            >
                              {formatMonthLabel(mk)}
                            </button>
                          );
                        })}
                      </div>
                    </div>
                  )}

                  {dateFilterMode === 'custom' && (
                    <div className="grid grid-cols-2 gap-2 rounded-2xl border border-separator-border bg-background-secondary-default p-2.5">
                      <div className="flex flex-col gap-1 min-w-0">
                        <span className="text-[10px] font-medium text-text-tertiary">From</span>
                        <DatePicker
                          aria-label="Filter start date"
                          value={safeParseDateValue(customStartDate)}
                          onChange={(val) => {
                            if (val) setCustomStartDate(val.toString());
                          }}
                          className="h-9 w-full justify-start px-2 text-xs"
                        />
                      </div>
                      <div className="flex flex-col gap-1 min-w-0">
                        <span className="text-[10px] font-medium text-text-tertiary">To</span>
                        <DatePicker
                          aria-label="Filter end date"
                          value={safeParseDateValue(customEndDate)}
                          onChange={(val) => {
                            if (val) setCustomEndDate(val.toString());
                          }}
                          className="h-9 w-full justify-start px-2 text-xs"
                        />
                      </div>
                    </div>
                  )}
                </div>

                <div className="space-y-1.5">
                  <div className={SOFT_FILTER_LABEL}>Type</div>
                  <SegmentedControl
                    aria-label="Filter transactions by type"
                    selectedKeys={[typeFilter]}
                    onSelectionChange={(keys) => {
                      const next = Array.from(keys)[0] as 'all' | 'income' | 'expense' | undefined;
                      if (next) setTypeFilter(next);
                    }}
                    className="grid w-full grid-cols-3"
                  >
                    <SegmentedControlItem id="all" className="justify-center">All</SegmentedControlItem>
                    <SegmentedControlItem id="income" className="justify-center">Income</SegmentedControlItem>
                    <SegmentedControlItem id="expense" className="justify-center">Expense</SegmentedControlItem>
                  </SegmentedControl>
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                  {categories.length > 0 && (
                    <Select
                      label={<span className={SOFT_FILTER_LABEL}>Category</span>}
                      selectedKey={categoryFilter}
                      onSelectionChange={(key) => {
                        if (key != null) setCategoryFilter(String(key));
                      }}
                      className="w-full"
                      triggerClassName="w-full"
                      popoverClassName="w-(--trigger-width)"
                    >
                      <SelectItem id="all" textValue="All Categories">
                        All Categories
                      </SelectItem>
                      {categories.map((c) => (
                        <SelectItem key={c} id={c} textValue={c}>
                          {c}
                        </SelectItem>
                      ))}
                    </Select>
                  )}

                  {accounts.length > 0 && (
                    <Select
                      label={<span className={SOFT_FILTER_LABEL}>Account</span>}
                      selectedKey={accountFilter}
                      onSelectionChange={(key) => {
                        if (key != null) setAccountFilter(String(key));
                      }}
                      className="w-full"
                      triggerClassName="w-full"
                      popoverClassName="w-(--trigger-width)"
                    >
                      <SelectItem id="all" textValue="All Accounts">
                        All Accounts
                      </SelectItem>
                      {accounts.map((acc) => (
                        <SelectItem key={acc.id} id={acc.id} textValue={acc.name}>
                          {acc.name}
                        </SelectItem>
                      ))}
                    </Select>
                  )}
                </div>
              </div>
            </DrawerBody>
            <DrawerFooter>
              <Button variant="secondary" onClick={resetFilters}>
                Reset
              </Button>
              <Button variant="primary" onClick={close} className="text-text-white">
                Show {filtered.length} entries
              </Button>
            </DrawerFooter>
          </>
        )}
      </Drawer>

      {/* ── Daily Grouped Transaction Stream ── */}
      {isLoading ? (
        <div className="rounded-3xl border border-separator-border bg-background-primary-default p-12 text-center shadow-card">
          <p className="text-body-regular text-text-secondary">Loading daily financial ledger...</p>
        </div>
      ) : dailyGroups.length === 0 ? (
        <div className="rounded-3xl border border-separator-border bg-background-primary-default p-12 text-center shadow-card space-y-3">
          <div className="mx-auto flex size-12 items-center justify-center rounded-2xl border border-separator-border bg-background-secondary-default text-accent-500">
            <Layers className="size-5" aria-hidden />
          </div>
          <div className="text-headline-semibold text-text-primary">No transactions recorded</div>
          <p className="mx-auto max-w-sm text-body-2-regular text-text-secondary">
            {hasActiveFilters
              ? 'No transactions matched your current search or filter criteria.'
              : isSpecialMode
                ? 'Your capital investment vault is empty. Log high-ticket capital expenditures or asset buys here.'
                : 'Start tracking your daily operational cashflow by logging your first income or expense.'}
          </p>
          <div className="pt-1">
            <Button
              variant="secondary"
              leadingIcon={RiAddLine}
              onClick={onOpenCreateModal}
              className="td-pressable"
            >
              Create First Entry
            </Button>
          </div>
        </div>
      ) : (
        <div className="space-y-3">
          {dailyGroups.map((group) => (
            <section
              key={group.date}
              className="td-row-settle space-y-2.5"
            >
              {/* Subtle Centered Small Separator Line */}
              <div className="flex items-center justify-center py-0.5">
                <span
                  aria-hidden
                  className="h-[2px] w-12 rounded-full bg-separator-border"
                />
              </div>

              {/* Compact Transaction Cards (Details + Edit/Delete revealed on click) */}
              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-2.5">
                {group.items.map((tx) => {
                  const isIncome = tx.type === 'income';
                  const categoryStyle = getCategoryStyle(tx.category);
                  const CategoryIcon = categoryStyle.icon;
                  const isExpanded = expandedTxId === tx.id;

                  const accountName =
                    tx.accountName ||
                    (tx.accountId ? accountMap.get(tx.accountId)?.name : null) ||
                    'Cash Wallet';
                  const accountChip = getAccountChipStyle(accountName);
                  const AccountIcon = accountChip.icon;
                  const cleanBillTitle =
                    !tx.payee && tx.description && /^Bill Payment:/i.test(tx.description)
                      ? tx.description.replace(/^Bill Payment:\s*/i, '').trim()
                      : null;
                  const title = tx.payee || cleanBillTitle || tx.category;
                  const subtitleNote = cleanBillTitle ? 'Recurring bill payment' : tx.description;

                  return (
                    <article
                      key={tx.id}
                      onClick={() => setExpandedTxId((prev) => (prev === tx.id ? null : tx.id))}
                      className="td-card-interactive group rounded-2xl border border-black/10 dark:border-white/12 bg-background-primary-default px-3.5 py-2.5 shadow-card hover:border-border-button-hover cursor-pointer"
                    >
                      {/* Default Compact Row: Left = Icon + Title + Category | Right = Amount + Wallet */}
                      <div className="flex items-center justify-between gap-2.5">
                        <div className="flex items-center gap-2.5 min-w-0">
                          <div
                            className={cx(
                              'flex size-9 shrink-0 items-center justify-center rounded-full border',
                              categoryStyle.lightBg,
                              categoryStyle.darkBg
                            )}
                            title={tx.category}
                          >
                            <CategoryIcon className="size-4" aria-hidden />
                          </div>

                          <div className="min-w-0">
                            <h3 className="truncate text-body-semibold text-text-primary capitalize leading-tight">
                              {title}
                            </h3>
                            {tx.category && (
                              <div className="mt-0.5 text-[11px] font-medium text-text-secondary truncate max-w-44">
                                {tx.category}
                              </div>
                            )}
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
                            {isIncome ? '+' : '-'}
                            {formatCurrency(tx.amount, currency)}
                          </div>
                          <div className="mt-0.5 text-[11px] text-text-tertiary truncate max-w-28">
                            {accountChip.label}
                          </div>
                        </div>
                      </div>

                      {/* Expanded Details (Only shown when clicked) */}
                      {isExpanded && (
                        <div className="td-section-collapse mt-2.5 pt-2.5 border-t border-separator-border space-y-2">
                          <div className="flex flex-wrap items-center justify-between gap-2 text-[11px]">
                            <div className="flex items-center gap-1.5 min-w-0">
                              <span
                                className={cx(
                                  'inline-flex shrink-0 items-center gap-1 rounded-full px-2 py-0.5 text-[10.5px] font-medium',
                                  accountChip.badgeClass
                                )}
                              >
                                <AccountIcon className="size-3 shrink-0" aria-hidden />
                                <span>{accountChip.label}</span>
                              </span>

                              {tx.isSpecial === 1 && (
                                <span className="inline-flex shrink-0 items-center rounded-full border border-indigo-500/20 bg-indigo-500/10 px-1.5 py-0.5 font-mono text-[10px] font-medium text-indigo-700 dark:text-indigo-300">
                                  Capital
                                </span>
                              )}
                            </div>

                            {tx.category && (
                              <button
                                type="button"
                                onClick={(e) => {
                                  e.stopPropagation();
                                  setCategoryFilter((prev) =>
                                    prev === tx.category ? 'all' : tx.category
                                  );
                                }}
                                title={`Filter by ${tx.category}`}
                                className="text-[11px] font-medium text-accent-600 dark:text-accent-400 hover:underline cursor-pointer"
                              >
                                Filter: {tx.category}
                              </button>
                            )}
                          </div>

                          {subtitleNote && (
                            <div className="text-[11px] text-text-secondary break-words">
                              {subtitleNote}
                            </div>
                          )}

                          <div className="flex items-center justify-end gap-1.5 pt-0.5">
                            {onEditTransaction && (
                              <button
                                type="button"
                                onClick={(e) => {
                                  e.stopPropagation();
                                  onEditTransaction(tx);
                                }}
                                title="Edit transaction"
                                aria-label={`Edit ${title} transaction`}
                                className="td-pressable inline-flex h-7 items-center gap-1 rounded-lg border border-separator-border bg-background-secondary-default px-2.5 text-[11px] font-medium text-text-primary hover:bg-background-secondary-hover transition-colors cursor-pointer"
                              >
                                <Pencil className="size-3" aria-hidden />
                                <span>Edit</span>
                              </button>
                            )}

                            <button
                              type="button"
                              onClick={(e) => handleDelete(tx.id, e)}
                              title="Delete transaction"
                              aria-label={`Delete ${title} transaction`}
                              className="td-pressable inline-flex h-7 items-center gap-1 rounded-lg border border-rose-500/20 bg-rose-500/8 px-2.5 text-[11px] font-medium text-rose-600 dark:text-rose-400 hover:bg-rose-500/15 transition-colors cursor-pointer"
                            >
                              <RiDeleteBin6Line className="size-3" aria-hidden />
                              <span>Delete</span>
                            </button>
                          </div>
                        </div>
                      )}
                    </article>
                  );
                })}
              </div>
            </section>
          ))}
        </div>
      )}
    </div>
  );
};
