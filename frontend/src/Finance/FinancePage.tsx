import React, { Suspense, lazy, useCallback, useMemo, useState } from 'react';
import { useSearchParams } from 'react-router-dom';
import { useTheme } from '../_core/ThemeContext';

import {
  useFinanceBootstrap,
  useFinanceCurrency,
  useLedger,
  useBudgets,
  useSavings,
  useBills,
  useLoans,
  useFinanceAnalytics,
  useAccounts,
  DEFAULT_ACCOUNTS
} from './hooks/useFinance';

import type { SavingsPot, Loan, FinancialAccount, Transaction, Budget, Bill } from './types';

import { Sidebar } from '../_core/Sidebar';
import { FinanceSidebar, type FinanceTab } from './components/FinanceSidebar';
import { FinanceTopNav } from './components/FinanceTopNav';
import { FinanceActionDock } from './components/FinanceActionDock';
import { FinanceSearchModal } from './components/FinanceSearchModal';
import { FinanceOverviewDemo } from './components/FinanceOverviewDemo';
import { AccountsCarousel } from './components/AccountsCarousel';
import { WalletsPanel } from './components/WalletsPanel';
import { LedgerTable } from './components/LedgerTable';
import { BudgetsPanel } from './components/BudgetsPanel';
import { SavingsPots } from './components/SavingsPots';
import { BillsList } from './components/BillsList';
import { LoansTracker } from './components/LoansTracker';
import { CategoriesPanel } from './components/CategoriesPanel';

const FinanceAnalytics = lazy(() =>
  import('./components/FinanceAnalytics').then((m) => ({ default: m.FinanceAnalytics }))
);

import { TransactionModal } from './components/modals/TransactionModal';
import { AccountModal } from './components/modals/AccountModal';
import { TransferModal } from './components/modals/TransferModal';
import { BudgetModal } from './components/modals/BudgetModal';
import { SavingsModal } from './components/modals/SavingsModal';
import { SavingsActionModal } from './components/modals/SavingsActionModal';
import { BillModal } from './components/modals/BillModal';
import { LoanModal } from './components/modals/LoanModal';
import { RepaymentModal } from './components/modals/RepaymentModal';

export const FinancePage: React.FC = () => {
  const [searchParams, setSearchParams] = useSearchParams();

  // Tab state (query param sync: ?tab=...) - defaults to 'overview' (the demo design)
  const activeTab = (searchParams.get('tab') as FinanceTab) || 'overview';
  const setActiveTab = useCallback((tab: FinanceTab) => {
    setSearchParams({ tab });
  }, [setSearchParams]);

  // Global theme synchronization (White / Light mode default)
  const { theme, isDark, toggleTheme } = useTheme();

  // Currency preference (configured in Settings)
  const [currency] = useFinanceCurrency();
  const [isMobileSidebarOpen, setIsMobileSidebarOpen] = useState(false);
  const [ledgerSubMode, setLedgerSubMode] = useState<'regular' | 'special'>('regular');

  // Consolidated single-request bootstrap for initial render
  const { data: bootstrapData, isError: isBootstrapError } = useFinanceBootstrap({ isSpecial: 0 });
  const isBootstrapped = Boolean(bootstrapData) || isBootstrapError;

  // Financial Accounts
  const { data: accountsData, isLoading: isAccountsLoading } = useAccounts({ enabled: isBootstrapped });
  const accounts = accountsData?.accounts ?? DEFAULT_ACCOUNTS;
  const [selectedAccountId, setSelectedAccountId] = useState<string | null>(null);

  // Queries (hydrated by bootstrap; lazy-loaded per tab for bills & loans)
  const { data: ledgerData, isLoading: isLedgerLoading } = useLedger(
    {
      isSpecial: ledgerSubMode === 'regular' ? 0 : 1,
      accountId: selectedAccountId || undefined
    },
    { enabled: isBootstrapped }
  );
  const { data: budgetsData, isLoading: isBudgetsLoading } = useBudgets({ enabled: isBootstrapped });
  const { data: savingsData, isLoading: isSavingsLoading } = useSavings({ enabled: isBootstrapped });
  const { data: billsData, isLoading: isBillsLoading } = useBills({ enabled: activeTab === 'bills' });
  const { data: loansData, isLoading: isLoansLoading } = useLoans({
    enabled: activeTab === 'loans'
  });
  const { data: allLedgerData, isLoading: isAllLedgerLoading } = useLedger(
    { isSpecial: 'all', limit: 100 },
    { enabled: activeTab === 'categories' }
  );
  const { data: analyticsData, isLoading: isAnalyticsLoading } = useFinanceAnalytics({ enabled: isBootstrapped });

  // Modal states
  const [accountModalOpen, setAccountModalOpen] = useState(false);
  const [accountToEdit, setAccountToEdit] = useState<FinancialAccount | null>(null);
  const [accountEditSection, setAccountEditSection] = useState<'details' | 'style'>('details');
  const [transferModalOpen, setTransferModalOpen] = useState(false);
  const [transferSourceAccountId, setTransferSourceAccountId] = useState<string | null>(null);

  const [transactionModalOpen, setTransactionModalOpen] = useState(false);
  const [transactionModalType, setTransactionModalType] = useState<'income' | 'expense'>('expense');
  const [transactionModalIsSpecial, setTransactionModalIsSpecial] = useState(0);
  const [transactionToEdit, setTransactionToEdit] = useState<Transaction | null>(null);

  const [budgetModalOpen, setBudgetModalOpen] = useState(false);
  const [budgetToEdit, setBudgetToEdit] = useState<Budget | null>(null);
  const [budgetSettingsOpen, setBudgetSettingsOpen] = useState(false);
  const [ledgerFilterDrawerOpen, setLedgerFilterDrawerOpen] = useState(false);
  const [ledgerHasFilters, setLedgerHasFilters] = useState(false);
  const [searchModalOpen, setSearchModalOpen] = useState(false);
  const [savingsModalOpen, setSavingsModalOpen] = useState(false);
  const [potToEdit, setPotToEdit] = useState<SavingsPot | null>(null);
  
  const [savingsActionModalOpen, setSavingsActionModalOpen] = useState(false);
  const [selectedSavingsPot, setSelectedSavingsPot] = useState<SavingsPot | null>(null);
  const [savingsActionType, setSavingsActionType] = useState<'deposit' | 'withdraw'>('deposit');

  const [billModalOpen, setBillModalOpen] = useState(false);
  const [billToEdit, setBillToEdit] = useState<Bill | null>(null);
  const [loanModalOpen, setLoanModalOpen] = useState(false);
  const [loanToEdit, setLoanToEdit] = useState<Loan | null>(null);
  const [categoryCreateModalOpen, setCategoryCreateModalOpen] = useState(false);

  const [repaymentModalOpen, setRepaymentModalOpen] = useState(false);
  const [selectedLoan, setSelectedLoan] = useState<Loan | null>(null);

  const handleAddNewAccount = useCallback(() => {
    setAccountToEdit(null);
    setAccountEditSection('details');
    setAccountModalOpen(true);
  }, []);

  const handleEditAccount = useCallback((acc: FinancialAccount, section: 'details' | 'style' = 'details') => {
    setAccountToEdit(acc);
    setAccountEditSection(section);
    setAccountModalOpen(true);
  }, []);

  const handleOpenTransfer = useCallback((sourceAcc?: FinancialAccount) => {
    setTransferSourceAccountId(sourceAcc ? sourceAcc.id : null);
    setTransferModalOpen(true);
  }, []);

  const handleOpenTransaction = useCallback((type: 'income' | 'expense', isSpecial = 0) => {
    setTransactionToEdit(null);
    setTransactionModalType(type);
    setTransactionModalIsSpecial(isSpecial);
    setTransactionModalOpen(true);
  }, []);

  const handleEditTransaction = useCallback((tx: Transaction) => {
    setTransactionToEdit(tx);
    setTransactionModalType(tx.type);
    setTransactionModalIsSpecial(tx.isSpecial ?? 0);
    setTransactionModalOpen(true);
  }, []);

  const handleEditBudget = useCallback((budget: Budget) => {
    setBudgetToEdit(budget);
    setBudgetModalOpen(true);
  }, []);

  const handleEditSavingsPot = useCallback((pot: SavingsPot) => {
    setPotToEdit(pot);
    setSavingsModalOpen(true);
  }, []);

  const handleEditBill = useCallback((bill: Bill) => {
    setBillToEdit(bill);
    setBillModalOpen(true);
  }, []);

  const handleEditLoan = useCallback((loan: Loan) => {
    setLoanToEdit(loan);
    setLoanModalOpen(true);
  }, []);

  const handleOpenSavingsAction = useCallback((pot: SavingsPot, action: 'deposit' | 'withdraw') => {
    setSelectedSavingsPot(pot);
    setSavingsActionType(action);
    setSavingsActionModalOpen(true);
  }, []);

  const handleOpenRepay = useCallback((loan: Loan) => {
    setSelectedLoan(loan);
    setRepaymentModalOpen(true);
  }, []);

  // Memoize active tab viewport so opening/closing modals never re-renders background tables/charts
  const activeTabViewport = useMemo(() => {
    if (activeTab === 'overview') {
      return (
        <FinanceOverviewDemo
          accountsSlot={
            <AccountsCarousel
              accounts={accounts}
              selectedAccountId={selectedAccountId}
              onSelectAccount={setSelectedAccountId}
              onAddNewAccount={handleAddNewAccount}
              onEditAccount={handleEditAccount}
              onTransfer={handleOpenTransfer}
              isLoading={isAccountsLoading}
            />
          }
          summary={ledgerData?.summary}
          transactions={ledgerData?.transactions ?? []}
          budgetsData={budgetsData}
          savingsData={savingsData}
          analyticsData={analyticsData}
          currency={currency}
          theme={theme}
          onOpenTransactionModal={handleOpenTransaction}
          onEditTransaction={handleEditTransaction}
          onSwitchTab={setActiveTab}
        />
      );
    }
    if (activeTab === 'ledger') {
      return (
        <div className="space-y-4">
          <LedgerTable
            transactions={ledgerData?.transactions ?? []}
            isLoading={isLedgerLoading}
            currency={currency}
            isSpecialMode={ledgerSubMode === 'special'}
            onOpenCreateModal={() => handleOpenTransaction('expense', ledgerSubMode === 'special' ? 1 : 0)}
            onEditTransaction={handleEditTransaction}
            isFilterDrawerOpen={ledgerFilterDrawerOpen}
            onFilterDrawerOpenChange={setLedgerFilterDrawerOpen}
            onActiveFiltersChange={setLedgerHasFilters}
          />
        </div>
      );
    }
    if (activeTab === 'wallets') {
      return (
        <WalletsPanel
          accounts={accounts}
          isLoading={isAccountsLoading}
          currency={currency}
          onAddNewWallet={handleAddNewAccount}
          onEditWallet={handleEditAccount}
          onTransfer={handleOpenTransfer}
        />
      );
    }
    if (activeTab === 'budgets') {
      return (
        <BudgetsPanel
          budgetsData={budgetsData}
          isLoading={isBudgetsLoading}
          currency={currency}
          onOpenCreateBudgetModal={() => {
            setBudgetToEdit(null);
            setBudgetModalOpen(true);
          }}
          onEditBudget={handleEditBudget}
          isSettingsOpen={budgetSettingsOpen}
          onCloseSettings={() => setBudgetSettingsOpen(false)}
        />
      );
    }
    if (activeTab === 'savings') {
      return (
        <SavingsPots
          savingsData={savingsData}
          isLoading={isSavingsLoading}
          currency={currency}
          onOpenCreateSavingsModal={() => {
            setPotToEdit(null);
            setSavingsModalOpen(true);
          }}
          onEditSavingsPot={handleEditSavingsPot}
          onOpenActionModal={handleOpenSavingsAction}
        />
      );
    }
    if (activeTab === 'bills') {
      return (
        <BillsList
          billsData={billsData}
          isLoading={isBillsLoading}
          currency={currency}
          onOpenCreateBillModal={() => {
            setBillToEdit(null);
            setBillModalOpen(true);
          }}
          onEditBill={handleEditBill}
        />
      );
    }
    if (activeTab === 'loans') {
      return (
        <LoansTracker
          loansData={loansData}
          isLoading={isLoansLoading}
          currency={currency}
          onOpenCreateLoanModal={() => {
            setLoanToEdit(null);
            setLoanModalOpen(true);
          }}
          onEditLoan={handleEditLoan}
          onOpenRepayModal={handleOpenRepay}
        />
      );
    }
    if (activeTab === 'categories') {
      return (
        <CategoriesPanel
          transactions={allLedgerData?.transactions ?? ledgerData?.transactions ?? []}
          isLoading={isAllLedgerLoading && isLedgerLoading}
          currency={currency}
          isCreateModalOpen={categoryCreateModalOpen}
          onCreateModalOpenChange={setCategoryCreateModalOpen}
        />
      );
    }
    if (activeTab === 'analytics') {
      return (
        <Suspense fallback={<div className="h-72 animate-pulse rounded-3xl border border-separator-border bg-background-primary-default/60" />}>
          <FinanceAnalytics
            analyticsData={analyticsData}
            isLoading={isAnalyticsLoading}
            currency={currency}
          />
        </Suspense>
      );
    }
    return null;
  }, [
    activeTab,
    accounts,
    selectedAccountId,
    isAccountsLoading,
    ledgerData,
    isLedgerLoading,
    budgetsData,
    isBudgetsLoading,
    savingsData,
    isSavingsLoading,
    billsData,
    isBillsLoading,
    loansData,
    isLoansLoading,
    allLedgerData,
    isAllLedgerLoading,
    analyticsData,
    isAnalyticsLoading,
    currency,
    theme,
    ledgerSubMode,
    ledgerFilterDrawerOpen,
    budgetSettingsOpen,
    categoryCreateModalOpen,
    handleAddNewAccount,
    handleEditAccount,
    handleOpenTransfer,
    handleOpenTransaction,
    handleEditTransaction,
    handleEditBudget,
    handleEditSavingsPot,
    handleEditBill,
    handleEditLoan,
    handleOpenSavingsAction,
    handleOpenRepay,
    setActiveTab,
  ]);

  // Counts for badge notifications (sourced immediately from bootstrap, updated when tab fetches)
  const overdueBillsCount = billsData?.summary?.overdueCount ?? bootstrapData?.counts?.overdueBillsCount ?? 0;
  const activeLoansCount = loansData?.summary?.totalLoansCount ?? bootstrapData?.counts?.activeLoansCount ?? 0;

  return (
    <div className={`h-screen w-screen overflow-hidden flex font-sans ${
      isDark ? 'bg-[#06070c] text-zinc-100' : 'bg-[#e9eef5] text-zinc-900'
    }`}>
      {/* ── Column 1: Global LifeSolver App Rail ── */}
      <Sidebar
        currentVertical="finance"
        theme={theme}
        onToggleTheme={toggleTheme}
      />

      {/* ── Column 2: Finance Views Sidebar ── */}
      <FinanceSidebar
        activeTab={activeTab}
        onSelectTab={setActiveTab}
        overdueBillsCount={overdueBillsCount}
        activeLoansCount={activeLoansCount}
        isMobileOpen={isMobileSidebarOpen}
        onCloseMobile={() => setIsMobileSidebarOpen(false)}
      />

      {/* ── Column 3: Main Viewport Area ── */}
      <main className="flex-1 min-w-0 px-2.5 pb-32 sm:px-8 sm:pb-24 overflow-y-auto h-screen">
        <div className="max-w-7xl mx-auto space-y-3.5 sm:space-y-5 pt-2">

          {/* ── Single-Row Sliding Top Navigation (no outer white box, no top-left sidebar toggle) ── */}
          <FinanceTopNav
            activeTab={activeTab}
            onSelectTab={setActiveTab}
            overdueBillsCount={overdueBillsCount}
            activeLoansCount={activeLoansCount}
          />

          {/* ── Active Tab Viewport (memoized against modal state) ── */}
          <div>{activeTabViewport}</div>

        </div>
      </main>

      {/* ── Contextual Floating Action Dock above Bottom Nav ── */}
      <FinanceActionDock
        activeTab={activeTab}
        ledgerSubMode={ledgerSubMode}
        onChangeLedgerSubMode={setLedgerSubMode}
        ledgerFilterActive={ledgerHasFilters}
        onOpenMobileSidebar={() => setIsMobileSidebarOpen(true)}
        onOpenSearch={() => setSearchModalOpen(true)}
        onAddTransaction={() =>
          handleOpenTransaction('expense', activeTab === 'ledger' && ledgerSubMode === 'special' ? 1 : 0)
        }
        onAddWallet={handleAddNewAccount}
        onOpenLedgerFilters={() => setLedgerFilterDrawerOpen(true)}
        onOpenBudgetSettings={() => setBudgetSettingsOpen(true)}
        onAddBudget={() => {
          setBudgetToEdit(null);
          setBudgetModalOpen(true);
        }}
        onAddSavingsPot={() => {
          setPotToEdit(null);
          setSavingsModalOpen(true);
        }}
        onAddBill={() => {
          setBillToEdit(null);
          setBillModalOpen(true);
        }}
        onAddLoan={() => {
          setLoanToEdit(null);
          setLoanModalOpen(true);
        }}
        onAddCategory={() => setCategoryCreateModalOpen(true)}
      />

      {/* ── Universal Finance Search (only mounted when open) ── */}
      {searchModalOpen && (
        <FinanceSearchModal
          isOpen
          onClose={() => setSearchModalOpen(false)}
          defaultScope={activeTab}
          currency={currency}
          accounts={accounts}
          transactions={ledgerData?.transactions ?? []}
          budgets={budgetsData?.budgets ?? []}
          pots={savingsData?.savings ?? []}
          bills={billsData?.bills ?? []}
          loans={loansData?.loans ?? []}
          onSelectTab={setActiveTab}
          onInspectAccount={handleEditAccount}
          onRepayLoan={handleOpenRepay}
          onDepositPot={(pot) => handleOpenSavingsAction(pot, 'deposit')}
        />
      )}

      {/* ── Action Modals (mounted on demand for zero-lag opening) ── */}
      {accountModalOpen && (
        <AccountModal
          isOpen
          onClose={() => {
            setAccountModalOpen(false);
            setAccountToEdit(null);
            setAccountEditSection('details');
          }}
          accountToEdit={accountToEdit}
          initialSection={accountEditSection}
        />
      )}

      {transferModalOpen && (
        <TransferModal
          isOpen
          onClose={() => {
            setTransferModalOpen(false);
            setTransferSourceAccountId(null);
          }}
          accounts={accounts}
          defaultSourceAccountId={transferSourceAccountId}
        />
      )}

      {transactionModalOpen && (
        <TransactionModal
          isOpen
          onClose={() => {
            setTransactionModalOpen(false);
            setTransactionToEdit(null);
          }}
          defaultType={transactionModalType}
          defaultIsSpecial={transactionModalIsSpecial}
          transactionToEdit={transactionToEdit}
          accountsProp={accounts}
          transactionsProp={ledgerData?.transactions ?? []}
        />
      )}

      {budgetModalOpen && (
        <BudgetModal
          isOpen
          onClose={() => {
            setBudgetModalOpen(false);
            setBudgetToEdit(null);
          }}
          budgetToEdit={budgetToEdit}
        />
      )}

      {savingsModalOpen && (
        <SavingsModal
          isOpen
          onClose={() => {
            setSavingsModalOpen(false);
            setPotToEdit(null);
          }}
          potToEdit={potToEdit}
        />
      )}

      {savingsActionModalOpen && (
        <SavingsActionModal
          isOpen
          onClose={() => {
            setSavingsActionModalOpen(false);
            setSelectedSavingsPot(null);
          }}
          pot={selectedSavingsPot}
          action={savingsActionType}
          currency={currency}
        />
      )}

      {billModalOpen && (
        <BillModal
          isOpen
          onClose={() => {
            setBillModalOpen(false);
            setBillToEdit(null);
          }}
          billToEdit={billToEdit}
        />
      )}

      {loanModalOpen && (
        <LoanModal
          isOpen
          onClose={() => {
            setLoanModalOpen(false);
            setLoanToEdit(null);
          }}
          loanToEdit={loanToEdit}
        />
      )}

      {repaymentModalOpen && (
        <RepaymentModal
          isOpen
          onClose={() => {
            setRepaymentModalOpen(false);
            setSelectedLoan(null);
          }}
          loan={selectedLoan}
          currency={currency}
        />
      )}

    </div>
  );
};
