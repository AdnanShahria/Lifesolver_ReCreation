import React, { useState } from 'react';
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

import type { SavingsPot, Loan, FinancialAccount } from './types';

import { Sidebar } from '../_core/Sidebar';
import { FinanceSidebar, type FinanceTab } from './components/FinanceSidebar';
import { FinanceTopNav } from './components/FinanceTopNav';
import { FinanceActionDock } from './components/FinanceActionDock';
import { FinanceSearchModal } from './components/FinanceSearchModal';
import { FinanceOverviewDemo } from './components/FinanceOverviewDemo';
import { AccountsCarousel } from './components/AccountsCarousel';
import { LedgerTable } from './components/LedgerTable';
import { BudgetsPanel } from './components/BudgetsPanel';
import { SavingsPots } from './components/SavingsPots';
import { BillsList } from './components/BillsList';
import { LoansTracker } from './components/LoansTracker';
import { FinanceAnalytics } from './components/FinanceAnalytics';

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
  const setActiveTab = (tab: FinanceTab) => {
    setSearchParams({ tab });
  };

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
  const { data: analyticsData, isLoading: isAnalyticsLoading } = useFinanceAnalytics({ enabled: isBootstrapped });

  // Modal states
  const [accountModalOpen, setAccountModalOpen] = useState(false);
  const [accountToEdit, setAccountToEdit] = useState<FinancialAccount | null>(null);
  const [transferModalOpen, setTransferModalOpen] = useState(false);
  const [transferSourceAccountId, setTransferSourceAccountId] = useState<string | null>(null);

  const [transactionModalOpen, setTransactionModalOpen] = useState(false);
  const [transactionModalType, setTransactionModalType] = useState<'income' | 'expense'>('expense');
  const [transactionModalIsSpecial, setTransactionModalIsSpecial] = useState(0);

  const [budgetModalOpen, setBudgetModalOpen] = useState(false);
  const [budgetSettingsOpen, setBudgetSettingsOpen] = useState(false);
  const [ledgerFilterDrawerOpen, setLedgerFilterDrawerOpen] = useState(false);
  const [ledgerHasFilters, setLedgerHasFilters] = useState(false);
  const [searchModalOpen, setSearchModalOpen] = useState(false);
  const [savingsModalOpen, setSavingsModalOpen] = useState(false);
  
  const [savingsActionModalOpen, setSavingsActionModalOpen] = useState(false);
  const [selectedSavingsPot, setSelectedSavingsPot] = useState<SavingsPot | null>(null);
  const [savingsActionType, setSavingsActionType] = useState<'deposit' | 'withdraw'>('deposit');

  const [billModalOpen, setBillModalOpen] = useState(false);
  const [loanModalOpen, setLoanModalOpen] = useState(false);

  const [repaymentModalOpen, setRepaymentModalOpen] = useState(false);
  const [selectedLoan, setSelectedLoan] = useState<Loan | null>(null);

  const handleAddNewAccount = () => {
    setAccountToEdit(null);
    setAccountModalOpen(true);
  };

  const handleEditAccount = (acc: FinancialAccount) => {
    setAccountToEdit(acc);
    setAccountModalOpen(true);
  };

  const handleOpenTransfer = (sourceAcc?: FinancialAccount) => {
    setTransferSourceAccountId(sourceAcc ? sourceAcc.id : null);
    setTransferModalOpen(true);
  };

  const handleOpenTransaction = (type: 'income' | 'expense', isSpecial = 0) => {
    setTransactionModalType(type);
    setTransactionModalIsSpecial(isSpecial);
    setTransactionModalOpen(true);
  };

  const handleOpenSavingsAction = (pot: SavingsPot, action: 'deposit' | 'withdraw') => {
    setSelectedSavingsPot(pot);
    setSavingsActionType(action);
    setSavingsActionModalOpen(true);
  };

  const handleOpenRepay = (loan: Loan) => {
    setSelectedLoan(loan);
    setRepaymentModalOpen(true);
  };

  // Counts for badge notifications (sourced immediately from bootstrap, updated when tab fetches)
  const overdueBillsCount = billsData?.summary?.overdueCount ?? bootstrapData?.counts?.overdueBillsCount ?? 0;
  const activeLoansCount = loansData?.summary?.totalLoansCount ?? bootstrapData?.counts?.activeLoansCount ?? 0;

  return (
    <div className={`h-screen w-screen overflow-hidden flex font-sans ${
      isDark ? 'bg-[#07080e] text-zinc-100' : 'bg-[#f4f7fb] text-zinc-900'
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
      <main className="flex-1 min-w-0 px-4 pb-32 sm:px-8 sm:pb-20 overflow-y-auto h-screen">
        <div className="max-w-6xl mx-auto space-y-5">

          {/* ── Single-Row Sliding Top Navigation (no duplicate page titles) ── */}
          <FinanceTopNav
            activeTab={activeTab}
            onSelectTab={setActiveTab}
            onOpenMobileSidebar={() => setIsMobileSidebarOpen(true)}
            overdueBillsCount={overdueBillsCount}
            activeLoansCount={activeLoansCount}
          />

          {/* ── Active Tab Viewport ── */}
          <div>
            {/* 1. Overview */}
            {activeTab === 'overview' && (
              <div className="space-y-6">
                <AccountsCarousel
                  accounts={accounts}
                  selectedAccountId={selectedAccountId}
                  onSelectAccount={setSelectedAccountId}
                  onAddNewAccount={handleAddNewAccount}
                  onEditAccount={handleEditAccount}
                  onTransfer={handleOpenTransfer}
                  isLoading={isAccountsLoading}
                />

                <FinanceOverviewDemo
                  summary={ledgerData?.summary}
                  transactions={ledgerData?.transactions ?? []}
                  budgetsData={budgetsData}
                  savingsData={savingsData}
                  analyticsData={analyticsData}
                  currency={currency}
                  theme={theme}
                  onOpenTransactionModal={handleOpenTransaction}
                  onSwitchTab={setActiveTab}
                />
              </div>
            )}

            {/* 2. Transactions */}
            {activeTab === 'ledger' && (
              <div className="space-y-4">
                <LedgerTable
                  transactions={ledgerData?.transactions ?? []}
                  isLoading={isLedgerLoading}
                  currency={currency}
                  isSpecialMode={ledgerSubMode === 'special'}
                  onOpenCreateModal={() => handleOpenTransaction('expense', ledgerSubMode === 'special' ? 1 : 0)}
                  isFilterDrawerOpen={ledgerFilterDrawerOpen}
                  onFilterDrawerOpenChange={setLedgerFilterDrawerOpen}
                  onActiveFiltersChange={setLedgerHasFilters}
                />
              </div>
            )}

            {/* 3. Spending Budgets */}
            {activeTab === 'budgets' && (
              <BudgetsPanel
                budgetsData={budgetsData}
                isLoading={isBudgetsLoading}
                currency={currency}
                onOpenCreateBudgetModal={() => setBudgetModalOpen(true)}
                isSettingsOpen={budgetSettingsOpen}
                onCloseSettings={() => setBudgetSettingsOpen(false)}
              />
            )}

            {/* 4. Savings Pots */}
            {activeTab === 'savings' && (
              <SavingsPots
                savingsData={savingsData}
                isLoading={isSavingsLoading}
                currency={currency}
                onOpenCreateSavingsModal={() => setSavingsModalOpen(true)}
                onOpenActionModal={handleOpenSavingsAction}
              />
            )}

            {/* 5. Bills & Subscriptions */}
            {activeTab === 'bills' && (
              <BillsList
                billsData={billsData}
                isLoading={isBillsLoading}
                currency={currency}
                onOpenCreateBillModal={() => setBillModalOpen(true)}
              />
            )}

            {/* 6. Loans & Debt Tracker */}
            {activeTab === 'loans' && (
              <LoansTracker
                loansData={loansData}
                isLoading={isLoansLoading}
                currency={currency}
                onOpenCreateLoanModal={() => setLoanModalOpen(true)}
                onOpenRepayModal={handleOpenRepay}
              />
            )}

            {/* 7. Deep Analytics */}
            {activeTab === 'analytics' && (
              <FinanceAnalytics
                analyticsData={analyticsData}
                isLoading={isAnalyticsLoading}
                currency={currency}
              />
            )}
          </div>

        </div>
      </main>

      {/* ── Contextual Floating Action Dock above Bottom Nav ── */}
      <FinanceActionDock
        activeTab={activeTab}
        ledgerSubMode={ledgerSubMode}
        onChangeLedgerSubMode={setLedgerSubMode}
        ledgerFilterActive={ledgerHasFilters}
        onOpenSearch={() => setSearchModalOpen(true)}
        onAddTransaction={() =>
          handleOpenTransaction('expense', activeTab === 'ledger' && ledgerSubMode === 'special' ? 1 : 0)
        }
        onOpenLedgerFilters={() => setLedgerFilterDrawerOpen(true)}
        onOpenBudgetSettings={() => setBudgetSettingsOpen(true)}
        onAddBudget={() => setBudgetModalOpen(true)}
        onAddSavingsPot={() => setSavingsModalOpen(true)}
        onAddBill={() => setBillModalOpen(true)}
        onAddLoan={() => setLoanModalOpen(true)}
      />

      {/* ── Universal Finance Search (with distinct per-type cards) ── */}
      <FinanceSearchModal
        isOpen={searchModalOpen}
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

      {/* ── Action Modals ── */}
      <AccountModal
        isOpen={accountModalOpen}
        onClose={() => {
          setAccountModalOpen(false);
          setAccountToEdit(null);
        }}
        accountToEdit={accountToEdit}
      />

      <TransferModal
        isOpen={transferModalOpen}
        onClose={() => {
          setTransferModalOpen(false);
          setTransferSourceAccountId(null);
        }}
        accounts={accounts}
        defaultSourceAccountId={transferSourceAccountId}
      />

      <TransactionModal
        isOpen={transactionModalOpen}
        onClose={() => setTransactionModalOpen(false)}
        defaultType={transactionModalType}
        defaultIsSpecial={transactionModalIsSpecial}
      />

      <BudgetModal
        isOpen={budgetModalOpen}
        onClose={() => setBudgetModalOpen(false)}
      />

      <SavingsModal
        isOpen={savingsModalOpen}
        onClose={() => setSavingsModalOpen(false)}
      />

      <SavingsActionModal
        isOpen={savingsActionModalOpen}
        onClose={() => {
          setSavingsActionModalOpen(false);
          setSelectedSavingsPot(null);
        }}
        pot={selectedSavingsPot}
        action={savingsActionType}
        currency={currency}
      />

      <BillModal
        isOpen={billModalOpen}
        onClose={() => setBillModalOpen(false)}
      />

      <LoanModal
        isOpen={loanModalOpen}
        onClose={() => setLoanModalOpen(false)}
      />

      <RepaymentModal
        isOpen={repaymentModalOpen}
        onClose={() => {
          setRepaymentModalOpen(false);
          setSelectedLoan(null);
        }}
        loan={selectedLoan}
        currency={currency}
      />

    </div>
  );
};
