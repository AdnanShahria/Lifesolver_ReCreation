import React, { useEffect, useRef } from 'react';
import { motion } from 'motion/react';
import {
  Sparkles,
  Wallet,
  WalletCards,
  Target,
  PiggyBank,
  CreditCard,
  HandCoins,
  Tags,
  BarChart3,
  Menu,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import type { FinanceTab } from './FinanceSidebar';

export interface FinanceTopNavProps {
  activeTab: FinanceTab;
  onSelectTab: (tab: FinanceTab) => void;
  onOpenMobileSidebar?: () => void;
  overdueBillsCount?: number;
  activeLoansCount?: number;
}

interface TopNavItem {
  id: FinanceTab;
  label: string;
  icon: React.ElementType;
  inactiveIcon: string;
  activePill: string;
  activeText: string;
  activeIcon: string;
}

const TOP_NAV_ITEMS: TopNavItem[] = [
  {
    id: 'overview',
    label: 'Overview',
    icon: Sparkles,
    inactiveIcon: 'text-sky-600/75 dark:text-sky-400/75',
    activePill: 'bg-sky-500/14 border border-sky-500/30 dark:bg-sky-400/18 dark:border-sky-400/35',
    activeText: 'text-sky-700 dark:text-sky-200',
    activeIcon: 'text-sky-600 dark:text-sky-300',
  },
  {
    id: 'ledger',
    label: 'Activity',
    icon: Wallet,
    inactiveIcon: 'text-emerald-600/75 dark:text-emerald-400/75',
    activePill: 'bg-emerald-500/14 border border-emerald-500/30 dark:bg-emerald-400/18 dark:border-emerald-400/35',
    activeText: 'text-emerald-700 dark:text-emerald-200',
    activeIcon: 'text-emerald-600 dark:text-emerald-300',
  },
  {
    id: 'budgets',
    label: 'Budget',
    icon: Target,
    inactiveIcon: 'text-amber-600/75 dark:text-amber-400/75',
    activePill: 'bg-amber-500/14 border border-amber-500/30 dark:bg-amber-400/18 dark:border-amber-400/35',
    activeText: 'text-amber-700 dark:text-amber-200',
    activeIcon: 'text-amber-600 dark:text-amber-300',
  },
  {
    id: 'savings',
    label: 'Pots',
    icon: PiggyBank,
    inactiveIcon: 'text-teal-600/75 dark:text-teal-400/75',
    activePill: 'bg-teal-500/14 border border-teal-500/30 dark:bg-teal-400/18 dark:border-teal-400/35',
    activeText: 'text-teal-700 dark:text-teal-200',
    activeIcon: 'text-teal-600 dark:text-teal-300',
  },
  {
    id: 'bills',
    label: 'Bills',
    icon: CreditCard,
    inactiveIcon: 'text-rose-600/75 dark:text-rose-400/75',
    activePill: 'bg-rose-500/14 border border-rose-500/30 dark:bg-rose-400/18 dark:border-rose-400/35',
    activeText: 'text-rose-700 dark:text-rose-200',
    activeIcon: 'text-rose-600 dark:text-rose-300',
  },
  {
    id: 'analytics',
    label: 'Analytics',
    icon: BarChart3,
    inactiveIcon: 'text-violet-600/75 dark:text-violet-400/75',
    activePill: 'bg-violet-500/14 border border-violet-500/30 dark:bg-violet-400/18 dark:border-violet-400/35',
    activeText: 'text-violet-700 dark:text-violet-200',
    activeIcon: 'text-violet-600 dark:text-violet-300',
  },
  {
    id: 'categories',
    label: 'Categories',
    icon: Tags,
    inactiveIcon: 'text-fuchsia-600/75 dark:text-fuchsia-400/75',
    activePill: 'bg-fuchsia-500/14 border border-fuchsia-500/30 dark:bg-fuchsia-400/18 dark:border-fuchsia-400/35',
    activeText: 'text-fuchsia-700 dark:text-fuchsia-200',
    activeIcon: 'text-fuchsia-600 dark:text-fuchsia-300',
  },
  {
    id: 'wallets',
    label: 'Wallets',
    icon: WalletCards,
    inactiveIcon: 'text-blue-600/75 dark:text-blue-400/75',
    activePill: 'bg-blue-500/14 border border-blue-500/30 dark:bg-blue-400/18 dark:border-blue-400/35',
    activeText: 'text-blue-700 dark:text-blue-200',
    activeIcon: 'text-blue-600 dark:text-blue-300',
  },
  {
    id: 'loans',
    label: 'Loans',
    icon: HandCoins,
    inactiveIcon: 'text-indigo-600/75 dark:text-indigo-400/75',
    activePill: 'bg-indigo-500/14 border border-indigo-500/30 dark:bg-indigo-400/18 dark:border-indigo-400/35',
    activeText: 'text-indigo-700 dark:text-indigo-200',
    activeIcon: 'text-indigo-600 dark:text-indigo-300',
  },
];

/**
 * Floating single-row pill navigation bar with calm, tinted semantic active
 * capsules (high contrast in both Light and Dark modes, zero solid black box).
 */
export const FinanceTopNav: React.FC<FinanceTopNavProps> = ({
  activeTab,
  onSelectTab,
  onOpenMobileSidebar,
  overdueBillsCount = 0,
  activeLoansCount = 0,
}) => {
  const scrollContainerRef = useRef<HTMLDivElement>(null);
  const itemRefs = useRef<Record<string, HTMLButtonElement | null>>({});

  useEffect(() => {
    const activeEl = itemRefs.current[activeTab];
    if (!activeEl) return;

    activeEl.scrollIntoView({
      behavior: 'smooth',
      inline: 'center',
      block: 'nearest',
    });
  }, [activeTab]);

  const handleKeyDown = (e: React.KeyboardEvent, currentIndex: number) => {
    if (e.key === 'ArrowRight') {
      e.preventDefault();
      const next = TOP_NAV_ITEMS[(currentIndex + 1) % TOP_NAV_ITEMS.length];
      onSelectTab(next.id);
    } else if (e.key === 'ArrowLeft') {
      e.preventDefault();
      const prev =
        TOP_NAV_ITEMS[(currentIndex - 1 + TOP_NAV_ITEMS.length) % TOP_NAV_ITEMS.length];
      onSelectTab(prev.id);
    }
  };

  return (
    <nav
      data-tour="finance-nav"
      aria-label="Finance Navigation"
      className="sticky top-2.5 z-30 flex items-center gap-2 pointer-events-none"
    >
      {onOpenMobileSidebar && (
        <button
          type="button"
          onClick={onOpenMobileSidebar}
          aria-label="Open Finance Views"
          title="All Finance Views"
          className="pointer-events-auto lg:hidden inline-flex size-9 shrink-0 items-center justify-center rounded-full border border-white/70 dark:border-white/15 bg-white/68 dark:bg-zinc-900/68 backdrop-blur-2xl ring-1 ring-black/6 dark:ring-white/10 text-text-secondary hover:text-text-primary shadow-[0_8px_24px_rgba(15,23,42,0.1)] td-pressable cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring"
        >
          <Menu className="size-4" aria-hidden />
        </button>
      )}

      <div className="pointer-events-auto relative min-w-0 flex-1 lg:flex-none">
        <div
          ref={scrollContainerRef}
          role="tablist"
          aria-label="Finance sections"
          className={cx(
            'flex items-center gap-1 overflow-x-auto scrollbar-none scroll-smooth',
            'rounded-full border border-white/70 dark:border-white/15 bg-white/68 dark:bg-zinc-900/68 backdrop-blur-2xl ring-1 ring-black/6 dark:ring-white/10 p-1 shadow-[0_8px_28px_rgba(15,23,42,0.1)]',
            'lg:inline-flex'
          )}
        >
          {TOP_NAV_ITEMS.map((item, idx) => {
            const Icon = item.icon;
            const isSelected = activeTab === item.id;
            const badgeCount =
              item.id === 'bills'
                ? overdueBillsCount
                : item.id === 'loans'
                  ? activeLoansCount
                  : 0;

            return (
              <button
                key={item.id}
                ref={(el) => {
                  itemRefs.current[item.id] = el;
                }}
                role="tab"
                type="button"
                aria-selected={isSelected}
                tabIndex={isSelected ? 0 : -1}
                onClick={() => onSelectTab(item.id)}
                onKeyDown={(e) => handleKeyDown(e, idx)}
                className={cx(
                  'relative inline-flex h-8 shrink-0 items-center justify-center gap-1.5 rounded-full px-3.5 text-caption-1-semibold whitespace-nowrap transition-colors duration-150 cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring',
                  isSelected
                    ? item.activeText
                    : 'text-text-secondary hover:text-text-primary'
                )}
              >
                {isSelected && (
                  <motion.span
                    layoutId="finance-top-nav-pill"
                    transition={{ type: 'spring', stiffness: 460, damping: 34 }}
                    className={cx('absolute inset-0 rounded-full shadow-xs', item.activePill)}
                    aria-hidden
                  />
                )}

                <Icon
                  className={cx(
                    'relative z-10 size-3.5 shrink-0 transition-colors',
                    isSelected ? item.activeIcon : item.inactiveIcon
                  )}
                  aria-hidden
                />
                <span className="relative z-10">{item.label}</span>

                {badgeCount > 0 && (
                  <span
                    className={cx(
                      'relative z-10 inline-flex min-w-4 h-4 items-center justify-center rounded-full px-1 font-mono text-[10px] font-bold tabular-nums',
                      item.id === 'bills'
                        ? 'bg-status-rose-background text-status-rose-text'
                        : 'bg-background-secondary-default text-text-secondary'
                    )}
                  >
                    {badgeCount}
                  </span>
                )}
              </button>
            );
          })}
        </div>
      </div>
    </nav>
  );
};
