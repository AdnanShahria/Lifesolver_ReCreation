import React, { useEffect, useRef } from 'react';
import { motion } from 'motion/react';
import {
  Sparkles,
  Wallet,
  Target,
  PiggyBank,
  CreditCard,
  HandCoins,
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
  activePill: string;
  activeIcon: string;
  inactiveIcon: string;
}

const TOP_NAV_ITEMS: TopNavItem[] = [
  {
    id: 'overview',
    label: 'Overview',
    icon: Sparkles,
    activePill: 'bg-cyan-500 text-zinc-950 shadow-sm shadow-cyan-500/25',
    activeIcon: 'text-zinc-950',
    inactiveIcon: 'text-cyan-500',
  },
  {
    id: 'ledger',
    label: 'Ledger',
    icon: Wallet,
    activePill: 'bg-emerald-600 text-white shadow-sm shadow-emerald-600/25',
    activeIcon: 'text-white',
    inactiveIcon: 'text-emerald-500',
  },
  {
    id: 'budgets',
    label: 'Budget',
    icon: Target,
    activePill: 'bg-amber-500 text-zinc-950 shadow-sm shadow-amber-500/25',
    activeIcon: 'text-zinc-950',
    inactiveIcon: 'text-amber-500',
  },
  {
    id: 'savings',
    label: 'Pots',
    icon: PiggyBank,
    activePill: 'bg-teal-600 text-white shadow-sm shadow-teal-600/25',
    activeIcon: 'text-white',
    inactiveIcon: 'text-teal-500',
  },
  {
    id: 'bills',
    label: 'Bills',
    icon: CreditCard,
    activePill: 'bg-rose-600 text-white shadow-sm shadow-rose-600/25',
    activeIcon: 'text-white',
    inactiveIcon: 'text-rose-500',
  },
  {
    id: 'loans',
    label: 'Loans',
    icon: HandCoins,
    activePill: 'bg-indigo-600 text-white shadow-sm shadow-indigo-600/25',
    activeIcon: 'text-white',
    inactiveIcon: 'text-indigo-500',
  },
  {
    id: 'analytics',
    label: 'Analytics',
    icon: BarChart3,
    activePill: 'bg-sky-600 text-white shadow-sm shadow-sky-600/25',
    activeIcon: 'text-white',
    inactiveIcon: 'text-sky-500',
  },
];

/**
 * Single-row center-locking sliding navigation bar for Finance with per-tab
 * signature color coding so each section reads clearly at a glance.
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
    <header className="sticky top-0 z-30 -mx-4 sm:-mx-8 px-3 sm:px-8 py-2.5 bg-background-full/88 backdrop-blur-xl border-b border-separator-border/70">
      <div className="max-w-6xl mx-auto flex items-center gap-2">
        {onOpenMobileSidebar && (
          <button
            type="button"
            onClick={onOpenMobileSidebar}
            aria-label="Open Finance Views"
            title="All Finance Views"
            className="lg:hidden inline-flex size-9 shrink-0 items-center justify-center rounded-full border border-border-button-default bg-background-primary-default text-text-secondary hover:text-text-primary shadow-xs td-pressable cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring"
          >
            <Menu className="size-4" aria-hidden />
          </button>
        )}

        <div className="relative min-w-0 flex-1">
          <div
            ref={scrollContainerRef}
            role="tablist"
            aria-label="Finance sections"
            className={cx(
              'flex items-center gap-1 overflow-x-auto scrollbar-none scroll-smooth',
              'rounded-full border border-border-button-default bg-background-tertiary-default/80 p-1 shadow-xs',
              'lg:inline-flex lg:max-w-full'
            )}
          >
            <span className="w-[14vw] shrink-0 lg:hidden" aria-hidden />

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
                      ? 'font-bold'
                      : 'text-text-secondary hover:text-text-primary'
                  )}
                >
                  {isSelected && (
                    <motion.span
                      layoutId="finance-top-nav-pill"
                      transition={{ type: 'spring', stiffness: 460, damping: 34 }}
                      className={cx('absolute inset-0 rounded-full', item.activePill)}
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
                  <span
                    className={cx(
                      'relative z-10',
                      isSelected &&
                        (item.id === 'overview' || item.id === 'budgets'
                          ? 'text-zinc-950'
                          : 'text-white')
                    )}
                  >
                    {item.label}
                  </span>

                  {badgeCount > 0 && (
                    <span
                      className={cx(
                        'relative z-10 inline-flex min-w-4 h-4 items-center justify-center rounded-full px-1 font-mono text-[10px] font-bold tabular-nums',
                        isSelected
                          ? 'bg-black/20 text-current'
                          : item.id === 'bills'
                            ? 'bg-status-rose-background text-status-rose-text'
                            : 'bg-accent-500/15 text-accent-600 dark:text-accent-300'
                      )}
                    >
                      {badgeCount}
                    </span>
                  )}
                </button>
              );
            })}

            <span className="w-[14vw] shrink-0 lg:hidden" aria-hidden />
          </div>
        </div>
      </div>
    </header>
  );
};
