import React from 'react';
import { motion, AnimatePresence } from 'motion/react';
import {
  RiAddLine,
  RiFilter3Line,
  RiMenuLine,
  RiSearchLine,
  RiSettings3Line,
} from '@remixicon/react';
import { cx } from '@/utils/cx';
import type { FinanceTab } from './FinanceSidebar';

export interface FinanceActionDockProps {
  activeTab: FinanceTab;
  ledgerSubMode?: 'regular' | 'special';
  onChangeLedgerSubMode?: (mode: 'regular' | 'special') => void;
  ledgerFilterActive?: boolean;
  onOpenMobileSidebar?: () => void;
  onOpenSearch: () => void;
  onAddTransaction: () => void;
  onAddWallet?: () => void;
  onOpenLedgerFilters: () => void;
  onOpenBudgetSettings: () => void;
  onAddBudget: () => void;
  onAddSavingsPot: () => void;
  onAddBill: () => void;
  onAddLoan: () => void;
  onAddCategory?: () => void;
}

interface DockButtonConfig {
  id: string;
  label: string;
  icon: React.ComponentType<{ className?: string; 'aria-hidden'?: boolean | 'true' | 'false' }>;
  onClick: () => void;
  variant?: 'primary' | 'secondary';
  primaryColorClass?: string;
  dot?: boolean;
}

/**
 * Floating secondary dock positioned cleanly above the mobile bottom navigation
 * bar. Houses Regular/Capital switching on Ledger, universal Search across all
 * Finance tabs, and screen-specific primary/settings icon actions.
 */
export const FinanceActionDock: React.FC<FinanceActionDockProps> = ({
  activeTab,
  ledgerSubMode = 'regular',
  onChangeLedgerSubMode,
  ledgerFilterActive = false,
  onOpenMobileSidebar,
  onOpenSearch,
  onAddTransaction,
  onAddWallet,
  onOpenLedgerFilters,
  onOpenBudgetSettings,
  onAddBudget,
  onAddSavingsPot,
  onAddBill,
  onAddLoan,
  onAddCategory,
}) => {
  const actions: DockButtonConfig[] = (() => {
    switch (activeTab) {
      case 'overview':
        return [
          {
            id: 'overview-search',
            label: 'Search Finance',
            icon: RiSearchLine,
            onClick: onOpenSearch,
            variant: 'secondary',
          },
          {
            id: 'overview-add',
            label: 'Add transaction',
            icon: RiAddLine,
            onClick: onAddTransaction,
            variant: 'primary',
            primaryColorClass: 'bg-cyan-500 hover:bg-cyan-400 text-zinc-950',
          },
        ];
      case 'ledger':
        return [
          {
            id: 'ledger-search',
            label: 'Search Finance',
            icon: RiSearchLine,
            onClick: onOpenSearch,
            variant: 'secondary',
          },
          {
            id: 'ledger-filter',
            label: 'Filter transactions',
            icon: RiFilter3Line,
            onClick: onOpenLedgerFilters,
            variant: 'secondary',
            dot: ledgerFilterActive,
          },
          {
            id: 'ledger-add',
            label: 'Add transaction',
            icon: RiAddLine,
            onClick: onAddTransaction,
            variant: 'primary',
            primaryColorClass: 'bg-emerald-600 hover:bg-emerald-500 text-white',
          },
        ];
      case 'wallets':
        return [
          {
            id: 'wallets-search',
            label: 'Search Wallets & Finance',
            icon: RiSearchLine,
            onClick: onOpenSearch,
            variant: 'secondary',
          },
          ...(onAddWallet
            ? [
                {
                  id: 'wallets-add',
                  label: 'New wallet',
                  icon: RiAddLine,
                  onClick: onAddWallet,
                  variant: 'primary' as const,
                  primaryColorClass: 'bg-blue-600 hover:bg-blue-500 text-white',
                },
              ]
            : []),
        ];
      case 'budgets':
        return [
          {
            id: 'budget-search',
            label: 'Search Budgets & Finance',
            icon: RiSearchLine,
            onClick: onOpenSearch,
            variant: 'secondary',
          },
          {
            id: 'budget-settings',
            label: 'Budget settings',
            icon: RiSettings3Line,
            onClick: onOpenBudgetSettings,
            variant: 'secondary',
          },
          {
            id: 'budget-add',
            label: 'New budget',
            icon: RiAddLine,
            onClick: onAddBudget,
            variant: 'primary',
            primaryColorClass: 'bg-amber-500 hover:bg-amber-400 text-zinc-950',
          },
        ];
      case 'savings':
        return [
          {
            id: 'savings-search',
            label: 'Search Pots & Finance',
            icon: RiSearchLine,
            onClick: onOpenSearch,
            variant: 'secondary',
          },
          {
            id: 'savings-add',
            label: 'New pot',
            icon: RiAddLine,
            onClick: onAddSavingsPot,
            variant: 'primary',
            primaryColorClass: 'bg-teal-600 hover:bg-teal-500 text-white',
          },
        ];
      case 'bills':
        return [
          {
            id: 'bills-search',
            label: 'Search Bills & Finance',
            icon: RiSearchLine,
            onClick: onOpenSearch,
            variant: 'secondary',
          },
          {
            id: 'bills-add',
            label: 'New bill',
            icon: RiAddLine,
            onClick: onAddBill,
            variant: 'primary',
            primaryColorClass: 'bg-rose-600 hover:bg-rose-500 text-white',
          },
        ];
      case 'loans':
        return [
          {
            id: 'loans-search',
            label: 'Search Loans & Finance',
            icon: RiSearchLine,
            onClick: onOpenSearch,
            variant: 'secondary',
          },
          {
            id: 'loans-add',
            label: 'New loan',
            icon: RiAddLine,
            onClick: onAddLoan,
            variant: 'primary',
            primaryColorClass: 'bg-indigo-600 hover:bg-indigo-500 text-white',
          },
        ];
      case 'categories':
        return [
          {
            id: 'categories-search',
            label: 'Search Finance',
            icon: RiSearchLine,
            onClick: onOpenSearch,
            variant: 'secondary',
          },
          ...(onAddCategory
            ? [
                {
                  id: 'categories-add',
                  label: 'New category',
                  icon: RiAddLine,
                  onClick: onAddCategory,
                  variant: 'primary' as const,
                  primaryColorClass: 'bg-fuchsia-600 hover:bg-fuchsia-500 text-white',
                },
              ]
            : []),
        ];
      case 'analytics':
        return [
          {
            id: 'analytics-search',
            label: 'Search Finance',
            icon: RiSearchLine,
            onClick: onOpenSearch,
            variant: 'secondary',
          },
        ];
      default:
        return [];
    }
  })();

  return (
    <div className="fixed bottom-17 inset-x-3 z-30 flex items-center justify-between gap-2 pointer-events-none md:bottom-5 lg:inset-x-auto lg:left-1/2 lg:-translate-x-1/2 lg:justify-center">
      {/* ── Far-Left: Mobile/Tablet Finance Views Sidebar Button ── */}
      {onOpenMobileSidebar && (
        <button
          type="button"
          onClick={onOpenMobileSidebar}
          aria-label="Open Finance Views Menu"
          title="Finance Views"
          className="lg:hidden pointer-events-auto inline-flex size-10 shrink-0 items-center justify-center rounded-full border border-white/75 dark:border-white/15 bg-white/74 dark:bg-zinc-900/74 backdrop-blur-2xl ring-1 ring-black/6 dark:ring-white/10 text-text-primary shadow-[0_10px_28px_rgba(15,23,42,0.14)] td-pressable cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring"
        >
          <RiMenuLine className="size-4.5" aria-hidden />
        </button>
      )}

      {/* ── Far-Right (Mobile/Tablet) / Centered (Desktop): Secondary Glass Action Dock ── */}
      <AnimatePresence mode="wait">
        {actions.length > 0 && (
          <motion.div
            key={activeTab}
            initial={{ opacity: 0, y: 10, scale: 0.96 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: 8, scale: 0.96 }}
            transition={{ duration: 0.12, ease: 'easeOut' }}
            className="pointer-events-auto ml-auto lg:ml-0 max-w-full min-w-0"
          >
            <div
              role="toolbar"
              aria-label="Quick actions"
              className="inline-flex max-w-full items-center gap-1 sm:gap-1.5 rounded-full border border-white/75 dark:border-white/15 bg-white/74 dark:bg-zinc-900/74 p-1 sm:p-1.5 shadow-[0_12px_32px_rgba(15,23,42,0.14)] ring-1 ring-black/6 dark:ring-white/10 backdrop-blur-2xl overflow-x-auto scrollbar-none"
            >
              {/* Secondary Ledger Mode Switcher (Regular | Capital) */}
              {activeTab === 'ledger' && onChangeLedgerSubMode && (
                <div className="inline-flex items-center rounded-full border border-separator-border bg-background-secondary-default p-0.5 mr-0.5 shrink-0">
                  <button
                    type="button"
                    onClick={() => onChangeLedgerSubMode('regular')}
                    className={cx(
                      'h-7.5 sm:h-8 px-2.5 sm:px-3 rounded-full text-[11px] sm:text-caption-1-semibold transition-colors cursor-pointer whitespace-nowrap',
                      ledgerSubMode === 'regular'
                        ? 'bg-emerald-600 text-white shadow-xs'
                        : 'text-text-secondary hover:text-text-primary'
                    )}
                  >
                    Regular
                  </button>
                  <button
                    type="button"
                    onClick={() => onChangeLedgerSubMode('special')}
                    className={cx(
                      'h-7.5 sm:h-8 px-2.5 sm:px-3 rounded-full text-[11px] sm:text-caption-1-semibold transition-colors cursor-pointer whitespace-nowrap',
                      ledgerSubMode === 'special'
                        ? 'bg-indigo-600 text-white shadow-xs'
                        : 'text-text-secondary hover:text-text-primary'
                    )}
                  >
                    Capital
                  </button>
                </div>
              )}

              {actions.map((action) => {
                const Icon = action.icon;
                const isPrimary = action.variant === 'primary';
                return (
                  <button
                    key={action.id}
                    type="button"
                    onClick={action.onClick}
                    aria-label={action.label}
                    title={action.label}
                    className={cx(
                      'relative inline-flex size-8 sm:size-9 shrink-0 items-center justify-center rounded-full transition-colors duration-150 td-pressable cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring',
                      isPrimary
                        ? action.primaryColorClass ||
                            'bg-button-primary text-text-white hover:bg-button-primary-hover shadow-xs'
                        : 'bg-white/60 dark:bg-white/8 text-text-primary hover:bg-white/90 dark:hover:bg-white/14 border border-black/8 dark:border-white/12'
                    )}
                  >
                    <Icon className="size-3.5 sm:size-4" aria-hidden />
                    {action.dot && (
                      <span
                        className="absolute top-1 right-1 size-2 rounded-full bg-accent-500 ring-2 ring-background-primary-default"
                        aria-hidden
                      />
                    )}
                  </button>
                );
              })}
            </div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
};
