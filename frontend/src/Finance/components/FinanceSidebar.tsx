import React, { useState } from 'react';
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
  PanelLeftClose,
  PanelLeftOpen,
  X
} from 'lucide-react';
import { cx } from '@/utils/cx';

export type FinanceTab =
  | 'overview'
  | 'ledger'
  | 'wallets'
  | 'budgets'
  | 'savings'
  | 'bills'
  | 'loans'
  | 'categories'
  | 'analytics';

export interface FinanceSidebarProps {
  activeTab: FinanceTab;
  onSelectTab: (tab: FinanceTab) => void;
  overdueBillsCount?: number;
  activeLoansCount?: number;
  isMobileOpen?: boolean;
  onCloseMobile?: () => void;
}

const STORAGE_KEY = 'lifesolver_finance_sidebar_expanded';

interface NavItemConfig {
  id: FinanceTab;
  label: string;
  icon: React.ElementType;
  iconColor: string;
}

const NAV_ITEMS: NavItemConfig[] = [
  { id: 'overview', label: 'Overview', icon: Sparkles, iconColor: 'text-sky-500' },
  { id: 'ledger', label: 'Activity', icon: Wallet, iconColor: 'text-emerald-500' },
  { id: 'budgets', label: 'Budget', icon: Target, iconColor: 'text-amber-500' },
  { id: 'savings', label: 'Pots', icon: PiggyBank, iconColor: 'text-teal-500' },
  { id: 'bills', label: 'Bills', icon: CreditCard, iconColor: 'text-rose-500' },
  { id: 'analytics', label: 'Analytics', icon: BarChart3, iconColor: 'text-violet-500' },
  { id: 'categories', label: 'Categories', icon: Tags, iconColor: 'text-fuchsia-500' },
  { id: 'wallets', label: 'Wallets', icon: WalletCards, iconColor: 'text-blue-500' },
  { id: 'loans', label: 'Loans', icon: HandCoins, iconColor: 'text-indigo-500' }
];

export const FinanceSidebar: React.FC<FinanceSidebarProps> = ({
  activeTab,
  onSelectTab,
  overdueBillsCount = 0,
  activeLoansCount = 0,
  isMobileOpen = false,
  onCloseMobile
}) => {
  const [isExpanded, setIsExpanded] = useState<boolean>(() => {
    if (typeof window === 'undefined') return true;
    const saved = window.localStorage.getItem(STORAGE_KEY);
    if (saved !== null) return saved === 'true';
    return window.innerWidth >= 1024;
  });

  const toggleExpanded = () => {
    setIsExpanded((prev) => {
      const next = !prev;
      if (typeof window !== 'undefined') {
        window.localStorage.setItem(STORAGE_KEY, String(next));
      }
      return next;
    });
  };

  const showExpanded = isExpanded || isMobileOpen;

  return (
    <>
      {isMobileOpen && (
        <div
          onClick={onCloseMobile}
          className="fixed inset-0 bg-black/40 z-30 md:hidden"
        />
      )}

      <aside
        aria-label="Finance Views"
        className={cx(
          'fixed top-0 bottom-0 left-0 z-50 w-[84vw] max-w-xs shrink-0 flex flex-col select-none font-sans bg-background-primary-default text-text-primary border-r border-separator-border transition-[transform,width] duration-200 md:static md:z-20',
          isExpanded ? 'md:w-52 lg:w-60' : 'md:w-14',
          isMobileOpen ? 'translate-x-0' : '-translate-x-full md:translate-x-0'
        )}
      >
        {/* ── Top Header ── */}
        <div className="p-2.5 border-b border-separator-border shrink-0">
          {showExpanded ? (
            <div className="flex items-center justify-between px-1.5 h-8">
              <span className="text-[11px] font-semibold uppercase tracking-wider text-text-tertiary truncate">
                Finance Views
              </span>

              <div className="flex items-center gap-1">
                <button
                  type="button"
                  onClick={toggleExpanded}
                  title="Collapse Finance Sidebar"
                  aria-label="Collapse Finance Sidebar"
                  className="hidden md:flex items-center justify-center size-7 rounded-lg text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer"
                >
                  <PanelLeftClose className="size-4" />
                </button>

                {onCloseMobile && (
                  <button
                    type="button"
                    onClick={onCloseMobile}
                    title="Close Finance Views"
                    aria-label="Close Finance Views"
                    className="md:hidden flex items-center justify-center size-7 rounded-lg text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer"
                  >
                    <X className="size-4" />
                  </button>
                )}
              </div>
            </div>
          ) : (
            <div className="flex justify-center h-8 items-center">
              <button
                type="button"
                onClick={toggleExpanded}
                title="Expand Finance Sidebar"
                aria-label="Expand Finance Sidebar"
                className="flex items-center justify-center size-8 rounded-lg text-text-tertiary hover:text-text-primary hover:bg-background-secondary-default transition-colors cursor-pointer"
              >
                <PanelLeftOpen className="size-4" />
              </button>
            </div>
          )}
        </div>

        {/* ── Vertical Navigation List ── */}
        <nav className="flex-1 overflow-y-auto overflow-x-hidden p-2 space-y-1 custom-scrollbar">
          {NAV_ITEMS.map((item) => {
            const Icon = item.icon;
            const isSelected = activeTab === item.id;
            const badgeCount =
              item.id === 'bills'
                ? overdueBillsCount
                : item.id === 'loans'
                  ? activeLoansCount
                  : 0;
            const isRoseBadge = item.id === 'bills' && overdueBillsCount > 0;
            const tooltipText = badgeCount > 0 ? `${item.label} (${badgeCount})` : item.label;

            return (
              <button
                key={item.id}
                type="button"
                title={!showExpanded ? tooltipText : undefined}
                onClick={() => {
                  onSelectTab(item.id);
                  if (onCloseMobile) onCloseMobile();
                }}
                className={cx(
                  'relative w-full flex items-center rounded-xl text-xs font-medium select-none transition-colors duration-150 cursor-pointer',
                  showExpanded ? 'justify-between px-2.5 py-2.5' : 'justify-center h-10 px-0',
                  isSelected
                    ? 'bg-background-secondary-default text-text-primary border border-border-button-default shadow-card font-semibold'
                    : 'text-text-secondary border border-transparent hover:text-text-primary hover:bg-background-secondary-default/70'
                )}
              >
                <div className={cx('flex items-center min-w-0', showExpanded ? 'gap-2.5' : 'justify-center')}>
                  <Icon
                    className={cx(
                      'shrink-0 size-4',
                      isSelected ? item.iconColor : 'text-text-tertiary'
                    )}
                  />
                  {showExpanded && <span className="truncate">{item.label}</span>}
                </div>

                {showExpanded && badgeCount > 0 && (
                  <span
                    className={cx(
                      'px-1.5 py-0.5 text-[10px] font-mono font-bold tabular-nums rounded-md shrink-0',
                      isRoseBadge
                        ? 'bg-status-rose-background text-status-rose-text'
                        : 'bg-background-primary-default text-text-secondary border border-separator-border'
                    )}
                  >
                    {badgeCount}
                  </span>
                )}

                {!showExpanded && badgeCount > 0 && (
                  <span
                    aria-hidden="true"
                    className={cx(
                      'absolute top-1.5 right-1.5 size-2 rounded-full ring-2 ring-background-primary-default',
                      isRoseBadge ? 'bg-rose-500' : 'bg-cyan-500'
                    )}
                  />
                )}
              </button>
            );
          })}
        </nav>
      </aside>
    </>
  );
};
