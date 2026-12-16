import React from 'react';
import { motion, AnimatePresence } from 'motion/react';
import {
  RiAddLine,
  RiFilter3Line,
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
  onOpenSearch: () => void;
  onAddTransaction: () => void;
  onOpenLedgerFilters: () => void;
  onOpenBudgetSettings: () => void;
  onAddBudget: () => void;
  onAddSavingsPot: () => void;
  onAddBill: () => void;
  onAddLoan: () => void;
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
  onOpenSearch,
  onAddTransaction,
  onOpenLedgerFilters,
  onOpenBudgetSettings,
  onAddBudget,
  onAddSavingsPot,
  onAddBill,
  onAddLoan,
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
    <AnimatePresence mode="wait">
      {actions.length > 0 && (
        <motion.div
          key={activeTab}
          initial={{ opacity: 0, y: 12, scale: 0.94 }}
          animate={{ opacity: 1, y: 0, scale: 1 }}
          exit={{ opacity: 0, y: 10, scale: 0.94 }}
          transition={{ type: 'spring', stiffness: 440, damping: 32 }}
          className="fixed bottom-[68px] left-1/2 -translate-x-1/2 z-30 md:bottom-5 max-w-[calc(100vw-20px)] pointer-events-auto"
        >
          <div
            role="toolbar"
            aria-label="Quick actions"
            className="inline-flex items-center gap-1.5 rounded-full border border-border-button-default bg-background-primary-default/94 p-1.5 shadow-sidebar backdrop-blur-xl"
          >
            {/* Bottom Secondary Ledger Mode Switcher (Regular | Capital) */}
            {activeTab === 'ledger' && onChangeLedgerSubMode && (
              <div className="inline-flex items-center rounded-full border border-separator-border bg-background-secondary-default p-0.5 mr-0.5">
                <button
                  type="button"
                  onClick={() => onChangeLedgerSubMode('regular')}
                  className={cx(
                    'h-8 px-3 rounded-full text-caption-1-semibold transition-colors cursor-pointer',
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
                    'h-8 px-3 rounded-full text-caption-1-semibold transition-colors cursor-pointer',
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
                    'relative inline-flex size-9 shrink-0 items-center justify-center rounded-full transition-colors duration-150 td-pressable cursor-pointer outline-none focus-visible:ring-2 focus-visible:ring-border-focus-ring',
                    isPrimary
                      ? action.primaryColorClass ||
                          'bg-button-primary text-text-white hover:bg-button-primary-hover shadow-xs'
                      : 'bg-background-secondary-default text-text-primary hover:bg-background-secondary-hover border border-separator-border'
                  )}
                >
                  <Icon className="size-4" aria-hidden />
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
  );
};
