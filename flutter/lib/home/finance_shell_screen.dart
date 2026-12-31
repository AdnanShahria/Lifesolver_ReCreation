import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../_core/responsive.dart';
import '../_core/tutorial/tutorial_models.dart';
import '../_core/tutorial/tutorial_overlay.dart';
import '../_core/tutorial/tutorial_provider.dart';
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
import '../finance/sheets/loan_sheet.dart';
import '../finance/sheets/manage_account_sheet.dart';
import '../finance/sheets/repayment_sheet.dart';
import '../finance/sheets/savings_action_sheet.dart';
import '../finance/sheets/savings_pot_sheet.dart';
import '../finance/sheets/transfer_funds_sheet.dart';
import '../finance/theme/finance_theme.dart';
import '../finance/utils/finance_categories.dart';
import '../finance/widgets/finance_action_dock.dart';
import '../finance/widgets/finance_top_nav.dart';
import '../finance/widgets/finance_ui_primitives.dart';
import '../finance/widgets/finance_views_drawer.dart';
import 'widgets/modules_switcher_sheet.dart';

part 'shell/finance_shell_widgets.dart';

/// Hosts the full 9-tab Finance mobile experience matching Web `FinancePage.tsx`
/// + `FinanceTopNav` + `FinanceActionDock` + push-canvas `FinanceViewsDrawer` + floating pill dock.
class FinanceShellScreen extends ConsumerStatefulWidget {
  const FinanceShellScreen({super.key});

  @override
  ConsumerState<FinanceShellScreen> createState() => _FinanceShellScreenState();
}

class _FinanceShellScreenState extends ConsumerState<FinanceShellScreen>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<int> _ledgerFilterTrigger = ValueNotifier<int>(0);
  late final PageController _pageController;
  late final AnimationController _menuCtrl;
  late final Animation<double> _menuAnim;

  bool _isAnimatingPage = false;
  bool _isSearchOpen = false;
  bool _tutorialTriggered = false;
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchScope = 'all';

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: ref.read(financeTabProvider).index,
    );
    _menuCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _menuAnim = CurvedAnimation(
      parent: _menuCtrl,
      curve: const Cubic(0.16, 1, 0.3, 1),
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void dispose() {
    _ledgerFilterTrigger.dispose();
    _pageController.dispose();
    _menuCtrl.dispose();
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _openMenu() {
    HapticFeedback.selectionClick();
    if (_isSearchOpen) _closeInlineSearch();
    _menuCtrl.forward();
  }

  void _closeMenu() {
    _menuCtrl.reverse();
  }

  void _toggleMenu() {
    if (_menuCtrl.value > 0.5) {
      _closeMenu();
    } else {
      _openMenu();
    }
  }

  void _selectTab(FinanceTab tab) {
    HapticFeedback.selectionClick();
    ref.read(financeTabProvider.notifier).state = tab;
    _animatePageTo(tab);
  }

  Future<void> _animatePageTo(FinanceTab tab) async {
    if (!_pageController.hasClients) return;
    final target = tab.index;
    final current = _pageController.page?.round() ?? _pageController.initialPage;
    if (current == target) return;

    _isAnimatingPage = true;
    try {
      await _pageController.animateToPage(
        target,
        duration: const Duration(milliseconds: 280),
        curve: const Cubic(0.16, 1, 0.3, 1),
      );
    } finally {
      _isAnimatingPage = false;
    }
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

  void _openInlineSearch() {
    final activeTab = ref.read(financeTabProvider);
    setState(() {
      switch (activeTab) {
        case FinanceTab.wallets:
          _searchScope = 'accounts';
          break;
        case FinanceTab.ledger:
        case FinanceTab.budgets:
        case FinanceTab.savings:
        case FinanceTab.bills:
        case FinanceTab.loans:
        case FinanceTab.categories:
          _searchScope = activeTab.name;
          break;
        default:
          _searchScope = 'all';
      }
      _isSearchOpen = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isSearchOpen) {
        _searchFocusNode.requestFocus();
      }
    });
  }

  void _closeInlineSearch() {
    _searchFocusNode.unfocus();
    setState(() {
      _isSearchOpen = false;
      _searchCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(financeThemeModeProvider);
    final financeTheme = FinanceTheme.build(
      themeMode == ThemeMode.dark ? Brightness.dark : Brightness.light,
    );

    final activeTab = ref.watch(financeTabProvider);
    ref.listen<FinanceTab>(financeTabProvider, (prev, next) {
      if (prev != next) {
        _animatePageTo(next);
      }
    });
    final tutorialHydrated =
        ref.watch(appTutorialProvider.select((t) => t.hydrated));
    if (tutorialHydrated && !_tutorialTriggered) {
      _tutorialTriggered = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(appTutorialProvider.notifier)
              .maybeStartForFirstVisit(TutorialModule.finance);
        }
      });
    }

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
          final mq = MediaQuery.of(themedCtx);
          final bottomSafe = mq.padding.bottom;
          final viewInsetBottom = mq.viewInsets.bottom;
          final screenWidth = mq.size.width;
          final screenHeight = mq.size.height;
          final isTablet = isTabletOrDesktop(context);
          final isFullDesktop = isWideDesktop(context);
          final drawerWidth = (screenWidth * 0.78).clamp(250.0, 310.0);

          const bottomNavHeight = 58.0;
          final floatingBottomOffset = bottomSafe > 0 ? bottomSafe + 4.0 : 10.0;
          final actionDockBottom =
              _isSearchOpen && viewInsetBottom > 0
                  ? viewInsetBottom + 10.0
                  : (isTablet
                      ? floatingBottomOffset + 6.0
                      : bottomNavHeight + floatingBottomOffset + 10.0);
          final bottomClearance = isTablet
              ? floatingBottomOffset + 76.0
              : bottomNavHeight + floatingBottomOffset + 76.0;

          final mainFinanceStack = _buildMainFinanceStack(
            themedCtx: themedCtx,
            activeTab: activeTab,
            overdueBillsCount: overdueBillsCount,
            activeLoansCount: activeLoansCount,
            bottomClearance: bottomClearance,
            actionDockBottom: actionDockBottom,
            floatingBottomOffset: floatingBottomOffset,
            screenHeight: screenHeight,
            viewInsetBottom: viewInsetBottom,
            currency: currency,
            ledgerSubMode: ledgerSubMode,
            ledgerFilterActive: ledgerFilterActive,
            isTablet: isTablet,
            isFullDesktop: isFullDesktop,
          );

          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: c.canvasBg,
              statusBarIconBrightness: c.isDark ? Brightness.light : Brightness.dark,
              statusBarBrightness: c.isDark ? Brightness.dark : Brightness.light,
              systemNavigationBarColor: c.canvasBg,
              systemNavigationBarIconBrightness: c.isDark ? Brightness.light : Brightness.dark,
            ),
            child: PopScope(
 canPop: false,
 onPopInvokedWithResult: (didPop, _) {
 if (didPop) return;
 if (_menuCtrl.value > 0.1) {
 _closeMenu();
 } else if (_isSearchOpen) {
 _closeInlineSearch();
 } else if (context.canPop()) {
 context.pop();
 } else {
 context.go('/home');
 }
 },
 child: Scaffold(
              backgroundColor: c.canvasBg,
              resizeToAvoidBottomInset: false,
              body: isFullDesktop
                  ? Row(
                      children: [
                        SizedBox(
                          width: 220,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(color: c.separator),
                              ),
                            ),
                            child: FinanceViewsDrawer(
                              activeTab: activeTab,
                              onSelectTab: _selectTab,
                              overdueBillsCount: overdueBillsCount,
                              activeLoansCount: activeLoansCount,
                              isDocked: true,
                              onClose: null,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1200),
                              child: mainFinanceStack,
                            ),
                          ),
                        ),
                      ],
                    )
                  : AnimatedBuilder(
                animation: _menuAnim,
                builder: (animCtx, mainChild) {
                  final t = _menuAnim.value;
                  final isMenuVisible = t > 0.001;
                  final canvasScale = 1.0 - 0.10 * t;
                  final canvasTranslateX = drawerWidth * t;
                  final canvasRadius = 28.0 * t;

                  return Stack(
                    children: [
                      // ── 1. Slide-Over Push-Canvas Side Menu Backdrop (#9) ──
                      if (isMenuVisible)
                        Positioned(
                          left: -24.0 * (1.0 - t),
                          top: 0,
                          bottom: 0,
                          width: drawerWidth,
                          child: Opacity(
                            opacity: t.clamp(0.0, 1.0),
                            child: FinanceViewsDrawer(
                              activeTab: activeTab,
                              onSelectTab: _selectTab,
                              overdueBillsCount: overdueBillsCount,
                              activeLoansCount: activeLoansCount,
                              onClose: _closeMenu,
                            ),
                          ),
                        ),

                      // ── 2. Main Finance Canvas (slides right & scales smoothly) ──
                      Transform.translate(
                        offset: Offset(canvasTranslateX, 0.0),
                        child: Transform.scale(
                          scale: canvasScale,
                          alignment: Alignment.centerLeft,
                          child: Container(
                          decoration: BoxDecoration(
                            color: c.canvasBg,
                            borderRadius: BorderRadius.circular(canvasRadius),
                            border: t > 0.02
                                ? Border.all(
                                    color: c.glassCardBorder.withValues(alpha: t.clamp(0.0, 1.0)),
                                  )
                                : null,
                            boxShadow: t > 0.02
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.55 * t),
                                      blurRadius: 36,
                                      offset: const Offset(-12, 8),
                                    ),
                                  ]
                                : null,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(canvasRadius),
                            child: Stack(
                              children: [
                                mainChild!,
                                if (t > 0.05)
                                  Positioned.fill(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: _closeMenu,
                                      onHorizontalDragEnd: (details) {
                                        if ((details.primaryVelocity ?? 0) < -150) {
                                          _closeMenu();
                                        }
                                      },
                                      child: Container(
                                        color: Colors.black.withValues(alpha: 0.14 * t),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    ],
                  );
                },
                  child: mainFinanceStack,
                ),
            ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMainFinanceStack({
    required BuildContext themedCtx,
    required FinanceTab activeTab,
    required int overdueBillsCount,
    required int activeLoansCount,
    required double bottomClearance,
    required double actionDockBottom,
    required double floatingBottomOffset,
    required double screenHeight,
    required double viewInsetBottom,
    required String currency,
    required int ledgerSubMode,
    required bool ledgerFilterActive,
    required bool isTablet,
    required bool isFullDesktop,
  }) {
    final c = FinanceColors.of(themedCtx);
    return Stack(
                  children: [
                    // ── Main Content Column (Sticky TopNav + Swipeable PageView) ──
                    Column(
                      children: [
                        SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: FinanceTopNav(
                                    key: TutorialTargets.financeTopNav,
                                    activeTab: activeTab,
                                    onSelectTab: _selectTab,
                                    overdueBillsCount: overdueBillsCount,
                                    activeLoansCount: activeLoansCount,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                TdPressable(
                                  onTap: () => showModuleTutorialSheet(
                                    themedCtx,
                                    ref,
                                    preferredModule: TutorialModule.finance,
                                  ),
                                  child: Tooltip(
                                    message: 'Finance Guide',
                                    child: Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: c.bgSecondary,
                                        border: Border.all(
                                          color: c.borderButton,
                                        ),
                                      ),
                                      child: Icon(
                                        LucideIcons.circleHelp,
                                        size: 16,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Expanded(
                          child: PageView(
                            key: TutorialTargets.financeContent,
                            controller: _pageController,
                            physics: const BouncingScrollPhysics(),
                            onPageChanged: (index) {
                              if (_isAnimatingPage) return;
                              final nextTab = FinanceTab.values[index];
                              if (ref.read(financeTabProvider) != nextTab) {
                                HapticFeedback.selectionClick();
                                ref.read(financeTabProvider.notifier).state = nextTab;
                              }
                            },
                            children: [
                              _KeepAliveTabScrollWrapper(
                                onRefresh: _refreshAll,
                                bottomClearance: bottomClearance,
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
                              _KeepAliveTabScrollWrapper(
                                onRefresh: _refreshAll,
                                bottomClearance: bottomClearance,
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
                              _KeepAliveTabScrollWrapper(
                                onRefresh: _refreshAll,
                                bottomClearance: bottomClearance,
                                child: FinanceBudgetsTab(
                                  onAddBudget: () => _openBudgetModal(themedCtx),
                                  onEditBudget: (b) => _openBudgetModal(themedCtx, b),
                                ),
                              ),
                              _KeepAliveTabScrollWrapper(
                                onRefresh: _refreshAll,
                                bottomClearance: bottomClearance,
                                child: FinanceSavingsTab(
                                  onAddPot: () => _openSavingsPotModal(themedCtx),
                                  onEditPot: (pot) => _openSavingsPotModal(themedCtx, pot),
                                  onOpenActionModal: (pot, action) =>
                                      _openSavingsAction(themedCtx, pot, action, currency),
                                ),
                              ),
                              _KeepAliveTabScrollWrapper(
                                onRefresh: _refreshAll,
                                bottomClearance: bottomClearance,
                                child: FinanceBillsTab(
                                  onAddBill: () => _openBillModal(themedCtx),
                                  onEditBill: (bill) => _openBillModal(themedCtx, bill),
                                ),
                              ),
                              _KeepAliveTabScrollWrapper(
                                onRefresh: _refreshAll,
                                bottomClearance: bottomClearance,
                                child: const FinanceAnalyticsTab(),
                              ),
                              _KeepAliveTabScrollWrapper(
                                onRefresh: _refreshAll,
                                bottomClearance: bottomClearance,
                                child: const FinanceCategoriesTab(),
                              ),
                              _KeepAliveTabScrollWrapper(
                                onRefresh: _refreshAll,
                                bottomClearance: bottomClearance,
                                child: FinanceWalletsTab(
                                  onAddWallet: () => _openAddAccount(themedCtx),
                                  onEditWallet: (acc, {String section = 'details'}) =>
                                      _openEditAccount(themedCtx, acc, section),
                                  onTransfer: (acc) => _openTransfer(themedCtx, acc),
                                ),
                              ),
                              _KeepAliveTabScrollWrapper(
                                onRefresh: _refreshAll,
                                bottomClearance: bottomClearance,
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

                    // ── Thumb-Reach Inline Search Backdrop & Live Results Panel (#2) ──
                    if (_isSearchOpen) ...[
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _closeInlineSearch,
                          child: Container(
                            color: Colors.black.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: actionDockBottom + 54.0,
                        child: _InlineFinanceSearchPanel(
                          query: _searchCtrl.text,
                          scope: _searchScope,
                          maxHeight: ((screenHeight - viewInsetBottom) * 0.52)
                              .clamp(200.0, 420.0),
                          currency: currency,
                          onScopeChanged: (s) => setState(() => _searchScope = s),
                          onClose: _closeInlineSearch,
                          onSelectTab: (tab) {
                            _closeInlineSearch();
                            _selectTab(tab);
                          },
                          onInspectAccount: (acc) {
                            _closeInlineSearch();
                            _openEditAccount(themedCtx, acc, 'details');
                          },
                          onRepayLoan: (loan) {
                            _closeInlineSearch();
                            _openRepayModal(themedCtx, loan, currency);
                          },
                          onDepositPot: (pot) {
                            _closeInlineSearch();
                            _openSavingsAction(themedCtx, pot, 'deposit', currency);
                          },
                          onPayBill: (bill) async {
                            _closeInlineSearch();
                            try {
                              await ref.read(billsProvider.notifier).payBill(bill.id);
                            } catch (_) {}
                          },
                        ),
                      ),
                    ],

                    // ── Contextual Floating Action Dock / Thumb-Reach Search Pill ──
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: actionDockBottom,
                      child: FinanceActionDock(
                        key: TutorialTargets.financeActionDock,
                        activeTab: activeTab,
                        showMenuButton: !isFullDesktop,
                        ledgerSubMode: ledgerSubMode,
                        onChangeLedgerSubMode: (mode) =>
                            ref.read(financeLedgerSubModeProvider.notifier).state = mode,
                        ledgerFilterActive: ledgerFilterActive,
                        onOpenMobileSidebar: _toggleMenu,
                        onOpenSearch: _openInlineSearch,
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
                        isSearchOpen: _isSearchOpen,
                        searchController: _searchCtrl,
                        searchFocusNode: _searchFocusNode,
                        onCloseSearch: _closeInlineSearch,
                        onSearchChanged: (_) => setState(() {}),
                      ),
                    ),

                    // ── Floating Pill Bottom Navigation Dock (phones only; tablets use DesktopSidebar) ──
                    if (!isTablet)
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: floatingBottomOffset,
                        child: _MobileBottomNavDock(
                          onHome: () => context.go('/home'),
                          onPlanner: () => context.go('/planner'),
                          onMind: () => context.go('/mind'),
                          onModules: () => showModulesSwitcherSheet(
                            themedCtx,
                            ref,
                            currentModuleKey: 'finance',
                          ),
                        ),
                      ),
                  ],
                );
  }
}

