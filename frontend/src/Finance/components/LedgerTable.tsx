import React, { useState, useMemo } from 'react';
import {
  Search,
  Calendar,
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
  Wallet
} from 'lucide-react';
import { RiAddLine, RiCloseLine, RiDeleteBin6Line, RiFilter3Line } from '@remixicon/react';
import { Button } from '@/components/base/buttons/button';
import {
  Drawer,
  DrawerBody,
  DrawerFooter,
  DrawerHeader,
} from '@/components/base/drawer/drawer';
import { SearchField } from '@/components/base/search-field/search-field';
import { SegmentedControl, SegmentedControlItem } from '@/components/base/segmented-control/segmented-control';
import { Select, SelectItem } from '@/components/base/select/select';
import { cx } from '@/utils/cx';
import type { Transaction, FinancialAccount } from '../types';
import { formatCurrency, useDeleteTransaction, useAccounts } from '../hooks/useFinance';

export interface LedgerTableProps {
  transactions: Transaction[];
  isLoading: boolean;
  currency: string;
  isSpecialMode?: boolean;
  onOpenCreateModal: () => void;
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

export function getCategoryStyle(categoryName: string): CategoryStyle {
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

export const LedgerTable: React.FC<LedgerTableProps> = ({
  transactions,
  isLoading,
  currency,
  isSpecialMode = false,
  onOpenCreateModal,
  isFilterDrawerOpen: controlledFilterOpen,
  onFilterDrawerOpenChange,
  onActiveFiltersChange,
}) => {
  const [searchTerm, setSearchTerm] = useState('');
  const [typeFilter, setTypeFilter] = useState<'all' | 'income' | 'expense'>('all');
  const [categoryFilter, setCategoryFilter] = useState<string>('all');
  const [accountFilter, setAccountFilter] = useState<string>('all');
  const [internalFilterOpen, setInternalFilterOpen] = useState(false);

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

      return matchesSearch && matchesType && matchesCategory && matchesAccount;
    });
  }, [transactions, searchTerm, typeFilter, categoryFilter, accountFilter, accountMap]);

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
    (accountFilter !== 'all' ? 1 : 0);

  const hasActiveFilters = searchTerm.trim() !== '' || activeFilterCount > 0;

  React.useEffect(() => {
    onActiveFiltersChange?.(activeFilterCount > 0);
  }, [activeFilterCount, onActiveFiltersChange]);

  const resetFilters = () => {
    setSearchTerm('');
    setTypeFilter('all');
    setCategoryFilter('all');
    setAccountFilter('all');
  };

  return (
    <div className="space-y-3.5">
      {/* ── Desktop Search & Filter Bar (Mobile uses Bottom Action Dock) ── */}
      <div className="hidden sm:flex items-center gap-2 rounded-2xl border border-separator-border bg-background-primary-default p-2 shadow-card">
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

      {/* Compact active-filter pill on mobile when filters are applied */}
      {hasActiveFilters && (
        <div className="sm:hidden flex items-center justify-between gap-2 rounded-2xl border border-accent-500/30 bg-accent-500/8 px-3 py-2 text-caption-1-medium text-text-primary">
          <span className="truncate">
            Filtered ({filtered.length} {filtered.length === 1 ? 'entry' : 'entries'})
          </span>
          <button
            type="button"
            onClick={resetFilters}
            className="shrink-0 font-semibold text-accent-600 dark:text-accent-400 cursor-pointer"
          >
            Reset
          </button>
        </div>
      )}

      {/* ── Filter Drawer (BoardUI Drawer) ── */}
      <Drawer
        placement="bottom"
        isOpen={isFilterOpen}
        onOpenChange={setIsFilterOpen}
      >
        {({ close }) => (
          <>
            <DrawerHeader
              title="Filter Transactions"
              description="Narrow your ledger by type, category, or account."
            />
            <DrawerBody>
              <div className="space-y-4 py-1">
                <div className="space-y-1.5">
                  <div className="text-caption-1-semibold text-text-primary">Type</div>
                  <SegmentedControl
                    aria-label="Filter transactions by type"
                    selectedKeys={[typeFilter]}
                    onSelectionChange={(keys) => {
                      const next = Array.from(keys)[0] as 'all' | 'income' | 'expense' | undefined;
                      if (next) setTypeFilter(next);
                    }}
                  >
                    <SegmentedControlItem id="all">All</SegmentedControlItem>
                    <SegmentedControlItem id="income">Income</SegmentedControlItem>
                    <SegmentedControlItem id="expense">Expense</SegmentedControlItem>
                  </SegmentedControl>
                </div>

                {categories.length > 0 && (
                  <Select
                    label="Category"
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
                    label="Account"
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
        <div className="space-y-4">
          {dailyGroups.map((group) => (
            <section
              key={group.date}
              className="td-row-settle rounded-3xl border border-separator-border bg-background-primary-default shadow-card overflow-hidden"
            >
              {/* Crisp Sticky Date Header */}
              <div className="sticky top-0 z-10 flex flex-wrap items-center justify-between gap-2 border-b border-separator-border bg-background-secondary-default px-4 py-2.5 sm:px-5">
                <div className="flex items-center gap-2 text-body-semibold text-text-primary">
                  <Calendar className="size-4 text-accent-500 shrink-0" aria-hidden />
                  <span>{group.formattedHeader}</span>
                </div>

                {/* Tabular Expenses / Income Pills */}
                <div className="flex flex-wrap items-center gap-2">
                  {group.expense > 0 && (
                    <span className="inline-flex items-center gap-1.5 rounded-full border border-rose-500/20 bg-rose-500/10 px-2.5 py-0.5 text-caption-1-medium text-rose-700 dark:text-rose-300 tabular-nums">
                      <span className="opacity-80">Expenses</span>
                      <span className="font-mono font-semibold">
                        -{formatCurrency(group.expense, currency)}
                      </span>
                    </span>
                  )}

                  {group.income > 0 && (
                    <span className="inline-flex items-center gap-1.5 rounded-full border border-emerald-500/20 bg-emerald-500/10 px-2.5 py-0.5 text-caption-1-medium text-emerald-700 dark:text-emerald-300 tabular-nums">
                      <span className="opacity-80">Income</span>
                      <span className="font-mono font-semibold">
                        +{formatCurrency(group.income, currency)}
                      </span>
                    </span>
                  )}

                  {group.expense === 0 && group.income === 0 && (
                    <span className="rounded-full border border-separator-border bg-background-primary-default px-2.5 py-0.5 text-caption-1-medium text-text-tertiary tabular-nums">
                      Net: {formatCurrency(0, currency)}
                    </span>
                  )}
                </div>
              </div>

              {/* Daily Transaction Rows */}
              <div className="divide-y divide-separator-border">
                {group.items.map((tx) => {
                  const isIncome = tx.type === 'income';
                  const categoryStyle = getCategoryStyle(tx.category);
                  const CategoryIcon = categoryStyle.icon;

                  const accountName =
                    tx.accountName ||
                    (tx.accountId ? accountMap.get(tx.accountId)?.name : null) ||
                    'Cash';
                  const accountChip = getAccountChipStyle(accountName);
                  const AccountIcon = accountChip.icon;
                  const cleanBillTitle =
                    !tx.payee && tx.description && /^Bill Payment:/i.test(tx.description)
                      ? tx.description.replace(/^Bill Payment:\s*/i, '').trim()
                      : null;
                  const title = tx.payee || cleanBillTitle || tx.category;
                  const subtitleNote = cleanBillTitle ? 'Bill Payment' : tx.description;

                  return (
                    <div
                      key={tx.id}
                      className="group flex items-center justify-between gap-2.5 px-3.5 py-3 sm:px-5 sm:py-3.5 transition-colors duration-150 hover:bg-background-secondary-default/60"
                    >
                      {/* Left: Pastel Category Circle + Title + Single-line Category Chip + Account Pill */}
                      <div className="flex min-w-0 flex-1 items-center gap-3">
                        <div
                          className={cx(
                            'flex size-10 shrink-0 items-center justify-center rounded-full border transition-transform duration-150 group-hover:scale-105',
                            categoryStyle.lightBg,
                            categoryStyle.darkBg
                          )}
                          title={tx.category}
                        >
                          <CategoryIcon className="size-4.5" aria-hidden />
                        </div>

                        <div className="min-w-0 flex-1">
                          <div className="flex items-center gap-1.5 min-w-0">
                            <span className="truncate text-body-semibold text-text-primary capitalize">
                              {title}
                            </span>

                            {tx.category && (
                              <button
                                type="button"
                                onClick={() =>
                                  setCategoryFilter((prev) =>
                                    prev === tx.category ? 'all' : tx.category
                                  )
                                }
                                title={`Filter by ${tx.category}`}
                                className={cx(
                                  'td-pressable inline-flex max-w-[132px] shrink-0 items-center rounded-full border px-2 py-0.5 text-[11px] font-medium whitespace-nowrap transition-colors cursor-pointer',
                                  categoryFilter === tx.category
                                    ? 'border-accent-500/40 bg-accent-500/10 text-accent-600 dark:text-accent-300'
                                    : 'border-separator-border bg-background-secondary-default text-text-secondary hover:text-text-primary'
                                )}
                              >
                                <span className="truncate">{tx.category}</span>
                              </button>
                            )}

                            {tx.isSpecial === 1 && (
                              <span className="inline-flex shrink-0 items-center rounded-full border border-indigo-500/20 bg-indigo-500/10 px-2 py-0.5 font-mono text-[10px] font-medium text-indigo-700 dark:text-indigo-300">
                                Capital
                              </span>
                            )}
                          </div>

                          {/* Subline: Account Pill + Optional Note */}
                          <div className="mt-1 flex items-center gap-1.5 min-w-0">
                            <span
                              className={cx(
                                'inline-flex shrink-0 items-center gap-1 rounded-full px-2 py-0.5 text-[11px] font-medium',
                                accountChip.badgeClass
                              )}
                              title={`Account: ${accountChip.label}`}
                            >
                              <AccountIcon className="size-3 shrink-0" aria-hidden />
                              <span>{accountChip.label}</span>
                            </span>

                            {subtitleNote && (
                              <>
                                <span className="text-text-tertiary shrink-0" aria-hidden>
                                  ·
                                </span>
                                <span className="truncate text-caption-1-regular text-text-secondary">
                                  {subtitleNote}
                                </span>
                              </>
                            )}
                          </div>
                        </div>
                      </div>

                      {/* Right: Tabular Signed Amount & Subtle Hover-Reveal Delete */}
                      <div className="flex shrink-0 items-center gap-1.5 sm:gap-2.5">
                        <span
                          className={cx(
                            'font-mono text-body-semibold sm:text-headline-semibold tabular-nums',
                            isIncome
                              ? 'text-emerald-600 dark:text-emerald-400'
                              : 'text-rose-600 dark:text-rose-400'
                          )}
                        >
                          {isIncome ? '+' : '-'}
                          {formatCurrency(tx.amount, currency)}
                        </span>

                        <button
                          type="button"
                          onClick={(e) => handleDelete(tx.id, e)}
                          title="Delete transaction"
                          aria-label={`Delete ${title} transaction`}
                          className={cx(
                            'td-pressable flex size-8 items-center justify-center rounded-xl text-text-tertiary cursor-pointer',
                            'opacity-100 sm:opacity-0 sm:group-hover:opacity-100 sm:focus-visible:opacity-100',
                            'transition-[opacity,color,background-color] duration-150',
                            'hover:bg-rose-500/10 hover:text-rose-600 dark:hover:text-rose-400',
                            'outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring'
                          )}
                        >
                          <RiDeleteBin6Line className="size-4" aria-hidden />
                        </button>
                      </div>
                    </div>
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
