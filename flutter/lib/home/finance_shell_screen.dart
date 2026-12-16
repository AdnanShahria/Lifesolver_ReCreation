import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../finance/models/bill.dart';
import '../finance/models/budget.dart';
import '../finance/models/financial_account.dart';
import '../finance/models/loan.dart';
import '../finance/models/savings_pot.dart';
import '../finance/models/transaction.dart';
import '../finance/providers/finance_providers.dart';
import '../finance/screens/finance_analytics_tab.dart';
import '../finance/screens/finance_bills_tab.dart';
import '../finance/screens/finance_budgets_tab.dart';
import '../finance/screens/finance_categories_tab.dart';
import '../finance/screens/finance_ledger_tab.dart';
import '../finance/screens/finance_loans_tab.dart';
import '../finance/screens/finance_overview_tab.dart';
import '../finance/screens/finance_savings_tab.dart';
import '../finance/screens/finance_wallets_tab.dart';
import '../finance/sheets/add_transaction_sheet.dart';
import '../finance/sheets/bill_sheet.dart';
import '../finance/sheets/budget_sheet.dart';
import '../finance/sheets/finance_search_sheet.dart';
import '../finance/sheets/loan_sheet.dart';
import '../finance/sheets/manage_account_sheet.dart';
import '../finance/sheets/repayment_sheet.dart';
import '../finance/sheets/savings_action_sheet.dart';
import '../finance/sheets/savings_pot_sheet.dart';
import '../finance/sheets/transfer_funds_sheet.dart';
import '../finance/theme/finance_theme.dart';
import '../finance/widgets/finance_action_dock.dart';
import '../finance/widgets/finance_top_nav.dart';
import '../finance/widgets/finance_ui_primitives.dart';
import '../finance/widgets/finance_views_drawer.dart';

/// Hosts the full 9-tab Finance mobile experience matching Web `FinancePage.tsx`
/// + `FinanceTopNav` + `FinanceActionDock` + `FinanceSidebar` drawer + `Sidebar` mobile dock.
class FinanceShellScreen extends ConsumerStatefulWidget {
  const FinanceShellScreen({super.key});

  @override
  ConsumerState<FinanceShellScreen> createState() => _FinanceShellScreenState();
}

class _FinanceShellScreenState extends ConsumerState<FinanceShellScreen> {
  final ValueNotifier<int> _ledgerFilterTrigger = ValueNotifier<int>(0);

  @override
  void dispose() {
    _ledgerFilterTrigger.dispose();
    super.dispose();
  }

  void _selectTab(FinanceTab tab) {
    HapticFeedback.selectionClick();
    ref.read(financeTabProvider.notifier).state = tab;
  }

  Future<void> _refreshAll() async {
    ref.invalidate(financeBootstrapProvider);
    await Future.wait([
      ref.read(accountsProvider.notifier).refresh(),
      ref.read(ledgerProvider.notifier).refresh(),
      ref.read(budgetsProvider.notifier).refresh(),
      ref.read(savingsProvider.notifier).refresh(),
      ref.read(billsProvider.notifier).refresh(),
      ref.read(loansProvider.notifier).refresh(),
      ref.refresh(financeAnalyticsProvider.future),
    ]);
  }

  void _openTransactionModal(BuildContext ctx, String type, [int isSpecial = 0]) {
    AddTransactionSheet.show(
      ctx,
      initialType: type,
      defaultIsSpecial: isSpecial,
    );
  }

  void _openEditTransaction(BuildContext ctx, TransactionItem tx) {
    AddTransactionSheet.show(ctx, transactionToEdit: tx);
  }

  void _openAddAccount(BuildContext ctx) {
    ManageAccountSheet.show(ctx);
  }

  void _openEditAccount(BuildContext ctx, FinancialAccount acc, String section) {
    ManageAccountSheet.show(
      ctx,
      accountToEdit: acc,
      initialSection: section,
    );
  }

  void _openTransfer(BuildContext ctx, FinancialAccount? source) {
    TransferFundsSheet.show(ctx, sourceAccount: source);
  }

  void _openBudgetModal(BuildContext ctx, [BudgetModel? budget]) {
    BudgetSheet.show(ctx, budgetToEdit: budget);
  }

  void _openSavingsPotModal(BuildContext ctx, [SavingsPot? pot]) {
    SavingsPotSheet.show(ctx, potToEdit: pot);
  }

  void _openSavingsAction(BuildContext ctx, SavingsPot pot, String action, String currency) {
    SavingsActionSheet.show(ctx, pot: pot, action: action, currency: currency);
  }

  void _openBillModal(BuildContext ctx, [BillModel? bill]) {
    BillSheet.show(ctx, billToEdit: bill);
  }

  void _openLoanModal(BuildContext ctx, [LoanModel? loan]) {
    LoanSheet.show(ctx, loanToEdit: loan);
  }

  void _openRepayModal(BuildContext ctx, LoanModel loan, String currency) {
    RepaymentSheet.show(ctx, loan: loan, currency: currency);
  }

  void _openSearchModal(BuildContext ctx) {
    final activeTab = ref.read(financeTabProvider);
    final currency = ref.read(financeCurrencyProvider);
    final accounts = ref.read(accountsProvider).valueOrNull ?? const <FinancialAccount>[];
    final transactions = ref.read(ledgerProvider).valueOrNull?.transactions ?? const <TransactionItem>[];
    final budgets = ref.read(budgetsProvider).valueOrNull?.budgets ?? const <BudgetModel>[];
    final pots = ref.read(savingsProvider).valueOrNull?.savings ?? const <SavingsPot>[];
    final bills = ref.read(billsProvider).valueOrNull?.bills ?? const <BillModel>[];
    final loans = ref.read(loansProvider).valueOrNull?.loans ?? const <LoanModel>[];

    FinanceSearchSheet.show(
      ctx,
      defaultScope: activeTab,
      currency: currency,
      accounts: accounts,
      transactions: transactions,
      budgets: budgets,
      pots: pots,
      bills: bills,
      loans: loans,
      onSelectTab: _selectTab,
      onInspectAccount: (acc) => _openEditAccount(ctx, acc, 'details'),
      onRepayLoan: (loan) => _openRepayModal(ctx, loan, currency),
      onDepositPot: (pot) => _openSavingsAction(ctx, pot, 'deposit', currency),
      onPayBill: (bill) async {
        try {
          await ref.read(billsProvider.notifier).payBill(bill.id);
        } catch (_) {}
      },
    );
  }

  void _showAppsVerticalsSheet(BuildContext ctx) {
    final c = FinanceColors.of(ctx);
    final themeMode = ref.read(financeThemeModeProvider);
    final isDark = themeMode == ThemeMode.dark;

    const verticals = [
      (key: 'planner', label: 'Planner', sub: 'Tasks & sprints', icon: LucideIcons.checkSquare, color: Color(0xFF0284C7), route: '/planner', active: true),
      (key: 'mind', label: 'Mind', sub: 'Notes & second brain', icon: LucideIcons.brain, color: Color(0xFF7C3AED), route: '/module/mind', active: false),
      (key: 'finance', label: 'Finance', sub: 'Ledger & budgets', icon: LucideIcons.walletCards, color: Color(0xFF059669), route: '/finance', active: true),
      (key: 'health', label: 'Health', sub: 'Workouts & sleep', icon: LucideIcons.activity, color: Color(0xFFE11D48), route: '/module/health', active: false),
      (key: 'focus', label: 'Focus', sub: 'Pomodoro & blocks', icon: LucideIcons.target, color: Color(0xFFD97706), route: '/module/focus', active: false),
      (key: 'assets', label: 'Assets', sub: 'Vault & inventory', icon: LucideIcons.layers, color: Color(0xFF0D9488), route: '/module/assets', active: false),
      (key: 'network', label: 'Network', sub: 'People & CRM', icon: LucideIcons.users, color: Color(0xFF4F46E5), route: '/module/network', active: false),
      (key: 'copilot', label: 'Copilot', sub: 'AI command center', icon: LucideIcons.sparkles, color: Color(0xFF9333EA), route: '/module/copilot', active: false),
    ];

    FinanceModalSheet.show(
      ctx,
      builder: (sheetCtx) => FinanceModalSheet(
        title: 'LifeSolver OS',
        titleLeading: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: c.accent.withValues(alpha: 0.3)),
          ),
          child: Icon(LucideIcons.sparkles, size: 15, color: c.accent),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Switch Vertical & Preferences',
                  style: TextStyle(fontSize: 12, color: c.textSecondary),
                ),
                TdPressable(
                  onTap: () {
                    ref.read(financeThemeModeProvider.notifier).toggle();
                    Navigator.of(sheetCtx).pop();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.borderButton),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isDark ? LucideIcons.sun : LucideIcons.moon,
                          size: 14,
                          color: isDark ? c.amber : c.indigo,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          isDark ? 'Light' : 'Dark',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.35,
              ),
              itemCount: verticals.length,
              itemBuilder: (_, idx) {
                final v = verticals[idx];
                final isCurrent = v.key == 'finance';
                return TdPressable(
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    if (isCurrent) return;
                    ctx.go(v.route);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: isCurrent ? c.accentSoft : c.bgSecondary,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isCurrent ? c.accent : c.borderButton,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(v.icon, size: 17, color: v.color),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                v.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                v.sub,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Divider(height: 1, color: c.separator),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _SystemBtn(
                    label: 'Home Hub',
                    icon: LucideIcons.layoutGrid,
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      ctx.go('/home');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SystemBtn(
                    label: 'Planner',
                    icon: LucideIcons.calendarClock,
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      ctx.go('/planner');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SystemBtn(
                    label: 'Profile',
                    icon: LucideIcons.user,
                    onTap: () {
                      Navigator.of(sheetCtx).pop();
                      ctx.go('/me');
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(financeThemeModeProvider);
    final financeTheme = FinanceTheme.build(
      themeMode == ThemeMode.dark ? Brightness.dark : Brightness.light,
    );

    final activeTab = ref.watch(financeTabProvider);
    final ledgerSubMode = ref.watch(financeLedgerSubModeProvider);
    final ledgerFilterActive = ref.watch(financeLedgerHasFiltersProvider);
    final currency = ref.watch(financeCurrencyProvider);

    final bootstrap = ref.watch(financeBootstrapProvider).valueOrNull;
    final billsData = ref.watch(billsProvider).valueOrNull;
    final loansData = ref.watch(loansProvider).valueOrNull;

    final overdueBillsCount =
        billsData?.summary.overdueCount ?? bootstrap?.counts.overdueBillsCount ?? 0;
    final activeLoansCount =
        loansData?.summary.totalLoansCount ?? bootstrap?.counts.activeLoansCount ?? 0;

    return Theme(
      data: financeTheme,
      child: Builder(
        builder: (themedCtx) {
          final c = FinanceColors.of(themedCtx);
          final bottomSafe = MediaQuery.paddingOf(themedCtx).bottom;
          const bottomNavHeight = 62.0;

          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: c.canvasBg,
              statusBarIconBrightness: c.isDark ? Brightness.light : Brightness.dark,
              statusBarBrightness: c.isDark ? Brightness.dark : Brightness.light,
              systemNavigationBarColor: c.canvasBg,
              systemNavigationBarIconBrightness: c.isDark ? Brightness.light : Brightness.dark,
            ),
            child: Scaffold(
              backgroundColor: c.canvasBg,
              resizeToAvoidBottomInset: false,
            body: Stack(
              children: [
                // ── Main Content Column (Sticky TopNav + Active Tab Viewport) ──
                Column(
                  children: [
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                        child: FinanceTopNav(
                          activeTab: activeTab,
                          onSelectTab: _selectTab,
                          overdueBillsCount: overdueBillsCount,
                          activeLoansCount: activeLoansCount,
                        ),
                      ),
                    ),
                    Expanded(
                      child: IndexedStack(
                        index: activeTab.index,
                        children: [
                          _TabScrollWrapper(
                            onRefresh: _refreshAll,
                            bottomClearance: bottomNavHeight + bottomSafe + 78,
                            child: FinanceOverviewTab(
                              onOpenTransactionModal: (type, [isSpecial = 0]) =>
                                  _openTransactionModal(themedCtx, type, isSpecial),
                              onEditTransaction: (tx) => _openEditTransaction(themedCtx, tx),
                              onAddNewAccount: () => _openAddAccount(themedCtx),
                              onEditAccount: (acc, section) =>
                                  _openEditAccount(themedCtx, acc, section),
                              onTransfer: (acc) => _openTransfer(themedCtx, acc),
                              onSwitchTab: _selectTab,
                            ),
                          ),
                          _TabScrollWrapper(
                            onRefresh: _refreshAll,
                            bottomClearance: bottomNavHeight + bottomSafe + 78,
                            child: FinanceLedgerTab(
                              onOpenCreateModal: () => _openTransactionModal(
                                themedCtx,
                                'expense',
                                ledgerSubMode,
                              ),
                              onEditTransaction: (tx) => _openEditTransaction(themedCtx, tx),
                              filterTrigger: _ledgerFilterTrigger,
                            ),
                          ),
                          _TabScrollWrapper(
                            onRefresh: _refreshAll,
                            bottomClearance: bottomNavHeight + bottomSafe + 78,
                            child: FinanceBudgetsTab(
                              onAddBudget: () => _openBudgetModal(themedCtx),
                              onEditBudget: (b) => _openBudgetModal(themedCtx, b),
                            ),
                          ),
                          _TabScrollWrapper(
                            onRefresh: _refreshAll,
                            bottomClearance: bottomNavHeight + bottomSafe + 78,
                            child: FinanceSavingsTab(
                              onAddPot: () => _openSavingsPotModal(themedCtx),
                              onEditPot: (pot) => _openSavingsPotModal(themedCtx, pot),
                              onOpenActionModal: (pot, action) =>
                                  _openSavingsAction(themedCtx, pot, action, currency),
                            ),
                          ),
                          _TabScrollWrapper(
                            onRefresh: _refreshAll,
                            bottomClearance: bottomNavHeight + bottomSafe + 78,
                            child: FinanceBillsTab(
                              onAddBill: () => _openBillModal(themedCtx),
                              onEditBill: (bill) => _openBillModal(themedCtx, bill),
                            ),
                          ),
                          _TabScrollWrapper(
                            onRefresh: _refreshAll,
                            bottomClearance: bottomNavHeight + bottomSafe + 78,
                            child: const FinanceAnalyticsTab(),
                          ),
                          _TabScrollWrapper(
                            onRefresh: _refreshAll,
                            bottomClearance: bottomNavHeight + bottomSafe + 78,
                            child: const FinanceCategoriesTab(),
                          ),
                          _TabScrollWrapper(
                            onRefresh: _refreshAll,
                            bottomClearance: bottomNavHeight + bottomSafe + 78,
                            child: FinanceWalletsTab(
                              onAddWallet: () => _openAddAccount(themedCtx),
                              onEditWallet: (acc, {String section = 'details'}) =>
                                  _openEditAccount(themedCtx, acc, section),
                              onTransfer: (acc) => _openTransfer(themedCtx, acc),
                            ),
                          ),
                          _TabScrollWrapper(
                            onRefresh: _refreshAll,
                            bottomClearance: bottomNavHeight + bottomSafe + 78,
                            child: FinanceLoansTab(
                              onAddLoan: () => _openLoanModal(themedCtx),
                              onEditLoan: (loan) => _openLoanModal(themedCtx, loan),
                              onOpenRepayModal: (loan) =>
                                  _openRepayModal(themedCtx, loan, currency),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // ── Contextual Floating Action Dock (above Bottom Adaptive Dock) ──
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: bottomNavHeight + bottomSafe + 10,
                  child: FinanceActionDock(
                    activeTab: activeTab,
                    ledgerSubMode: ledgerSubMode,
                    onChangeLedgerSubMode: (mode) =>
                        ref.read(financeLedgerSubModeProvider.notifier).state = mode,
                    ledgerFilterActive: ledgerFilterActive,
                    onOpenMobileSidebar: () => FinanceViewsDrawer.show(
                      themedCtx,
                      activeTab: activeTab,
                      onSelectTab: _selectTab,
                      overdueBillsCount: overdueBillsCount,
                      activeLoansCount: activeLoansCount,
                    ),
                    onOpenSearch: () => _openSearchModal(themedCtx),
                    onAddTransaction: () => _openTransactionModal(
                      themedCtx,
                      'expense',
                      activeTab == FinanceTab.ledger ? ledgerSubMode : 0,
                    ),
                    onAddWallet: () => _openAddAccount(themedCtx),
                    onOpenLedgerFilters: () => _ledgerFilterTrigger.value++,
                    onOpenBudgetSettings: () => FinanceBudgetsTab.showSettingsSheet(
                      themedCtx,
                      ref,
                      () => _openBudgetModal(themedCtx),
                    ),
                    onAddBudget: () => _openBudgetModal(themedCtx),
                    onAddSavingsPot: () => _openSavingsPotModal(themedCtx),
                    onAddBill: () => _openBillModal(themedCtx),
                    onAddLoan: () => _openLoanModal(themedCtx),
                    onAddCategory: () => FinanceCategoriesTab.showCategoryEditorSheet(
                      themedCtx,
                      ref,
                    ),
                  ),
                ),

                // ── Fixed Mobile Bottom Adaptive Navigation Dock (Web Sidebar.tsx md:hidden) ──
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _MobileBottomNavDock(
                    onHome: () => context.go('/home'),
                    onPlanner: () => context.go('/planner'),
                    onCopilot: () => context.go('/module/copilot'),
                    onApps: () => _showAppsVerticalsSheet(themedCtx),
                  ),
                ),
              ],
            ),
            ),
          );
        },
      ),
    );
  }
}

class _TabScrollWrapper extends StatelessWidget {
  final Future<void> Function() onRefresh;
  final double bottomClearance;
  final Widget child;

  const _TabScrollWrapper({
    required this.onRefresh,
    required this.bottomClearance,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: EdgeInsets.fromLTRB(10, 6, 10, bottomClearance),
        child: child,
      ),
    );
  }
}

class _MobileBottomNavDock extends StatelessWidget {
  final VoidCallback onHome;
  final VoidCallback onPlanner;
  final VoidCallback onCopilot;
  final VoidCallback onApps;

  const _MobileBottomNavDock({
    required this.onHome,
    required this.onPlanner,
    required this.onCopilot,
    required this.onApps,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final bottomSafe = MediaQuery.paddingOf(context).bottom;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: EdgeInsets.fromLTRB(8, 6, 8, bottomSafe > 0 ? bottomSafe : 6),
          decoration: BoxDecoration(
            color: c.bgPrimary.withValues(alpha: 0.9),
            border: Border(top: BorderSide(color: c.separator)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _BottomNavSlot(
                  icon: LucideIcons.layoutGrid,
                  label: 'Home',
                  isActive: false,
                  onTap: onHome,
                ),
              ),
              Expanded(
                child: _BottomNavSlot(
                  icon: LucideIcons.calendarClock,
                  label: 'Planner',
                  isActive: false,
                  onTap: onPlanner,
                ),
              ),
              const Expanded(
                child: _BottomNavSlot(
                  icon: LucideIcons.walletCards,
                  label: 'Finance',
                  isActive: true,
                ),
              ),
              Expanded(
                child: _BottomNavSlot(
                  icon: LucideIcons.sparkles,
                  label: 'Copilot',
                  isActive: false,
                  onTap: onCopilot,
                ),
              ),
              Expanded(
                child: _BottomNavSlot(
                  icon: LucideIcons.chevronsUpDown,
                  label: 'Apps',
                  isActive: false,
                  onTap: onApps,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavSlot extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback? onTap;

  const _BottomNavSlot({
    required this.icon,
    required this.label,
    required this.isActive,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final activeColor = c.accent;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: isActive ? activeColor.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isActive ? activeColor : c.textSecondary,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: isActive ? activeColor : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SystemBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _SystemBtn({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return TdPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: c.bgSecondary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.borderButton),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: c.textSecondary),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
