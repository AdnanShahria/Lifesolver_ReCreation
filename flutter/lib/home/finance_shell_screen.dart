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

  void _showAppsVerticalsSheet(BuildContext ctx) {
    final c = FinanceColors.of(ctx);
    final themeMode = ref.read(financeThemeModeProvider);
    final isDark = themeMode == ThemeMode.dark;

    const verticals = [
      (key: 'planner', label: 'Planner', sub: 'Tasks & sprints', icon: LucideIcons.checkSquare, color: Color(0xFF0284C7), route: '/planner', active: true),
      (key: 'mind', label: 'Mind', sub: 'Notes, Canvas & Study', icon: LucideIcons.brain, color: Color(0xFF7C3AED), route: '/mind', active: true),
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
    ref.listen<FinanceTab>(financeTabProvider, (prev, next) {
      if (prev != next) {
        _animatePageTo(next);
      }
    });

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
          final drawerWidth = (screenWidth * 0.78).clamp(250.0, 310.0);

          const bottomNavHeight = 58.0;
          final floatingBottomOffset = bottomSafe > 0 ? bottomSafe + 4.0 : 10.0;
          final actionDockBottom =
              _isSearchOpen && viewInsetBottom > 0
                  ? viewInsetBottom + 10.0
                  : bottomNavHeight + floatingBottomOffset + 10.0;
          final bottomClearance = bottomNavHeight + floatingBottomOffset + 76.0;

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
              body: AnimatedBuilder(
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
                child: Stack(
                  children: [
                    // ── Main Content Column (Sticky TopNav + Swipeable PageView) ──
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
                          child: PageView(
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
                        activeTab: activeTab,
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

                    // ── Floating Pill Bottom Navigation Dock (#1 + #3) ──
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: floatingBottomOffset,
                      child: _MobileBottomNavDock(
                        onHome: () => context.go('/home'),
                        onPlanner: () => context.go('/planner'),
                        onMe: () => context.go('/me'),
                        onApps: () => _showAppsVerticalsSheet(themedCtx),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ),
          );
        },
      ),
    );
  }
}

class _KeepAliveTabScrollWrapper extends StatefulWidget {
  final Future<void> Function() onRefresh;
  final double bottomClearance;
  final Widget child;

  const _KeepAliveTabScrollWrapper({
    required this.onRefresh,
    required this.bottomClearance,
    required this.child,
  });

  @override
  State<_KeepAliveTabScrollWrapper> createState() => _KeepAliveTabScrollWrapperState();
}

class _KeepAliveTabScrollWrapperState extends State<_KeepAliveTabScrollWrapper>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: EdgeInsets.fromLTRB(10, 6, 10, widget.bottomClearance),
        child: widget.child,
      ),
    );
  }
}

class _MobileBottomNavDock extends StatelessWidget {
  final VoidCallback onHome;
  final VoidCallback onPlanner;
  final VoidCallback onMe;
  final VoidCallback onApps;

  const _MobileBottomNavDock({
    required this.onHome,
    required this.onPlanner,
    required this.onMe,
    required this.onApps,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          height: 58,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          decoration: BoxDecoration(
            gradient: c.pillSurfaceGradient,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: c.isDark
                  ? c.glassCardBorder
                  : Colors.white.withValues(alpha: 0.78),
            ),
            boxShadow: [
              BoxShadow(
                color: c.isDark
                    ? Colors.black.withValues(alpha: 0.65)
                    : const Color(0x240F172A),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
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
                  icon: LucideIcons.user,
                  label: 'Me',
                  isActive: false,
                  onTap: onMe,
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
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: isActive ? activeColor.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedFinanceTabIcon(
              icon: icon,
              size: 16,
              color: isActive ? activeColor : c.textSecondary,
              isActive: isActive,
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

class _InlineFinanceSearchPanel extends ConsumerWidget {
  final String query;
  final String scope;
  final double maxHeight;
  final String currency;
  final ValueChanged<String> onScopeChanged;
  final VoidCallback onClose;
  final ValueChanged<FinanceTab> onSelectTab;
  final ValueChanged<FinancialAccount> onInspectAccount;
  final ValueChanged<LoanModel> onRepayLoan;
  final ValueChanged<SavingsPot> onDepositPot;
  final ValueChanged<BillModel> onPayBill;

  const _InlineFinanceSearchPanel({
    required this.query,
    required this.scope,
    required this.maxHeight,
    required this.currency,
    required this.onScopeChanged,
    required this.onClose,
    required this.onSelectTab,
    required this.onInspectAccount,
    required this.onRepayLoan,
    required this.onDepositPot,
    required this.onPayBill,
  });

  static const _scopes = [
    (id: 'all', label: 'All'),
    (id: 'ledger', label: 'Activity'),
    (id: 'accounts', label: 'Accounts'),
    (id: 'budgets', label: 'Budgets'),
    (id: 'savings', label: 'Pots'),
    (id: 'bills', label: 'Bills'),
    (id: 'loans', label: 'Loans'),
    (id: 'categories', label: 'Categories'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final q = query.trim().toLowerCase();

    final accounts = ref.watch(accountsProvider).valueOrNull ?? const <FinancialAccount>[];
    final transactions =
        ref.watch(ledgerProvider).valueOrNull?.transactions ?? const <TransactionItem>[];
    final budgets = ref.watch(budgetsProvider).valueOrNull?.budgets ?? const <BudgetModel>[];
    final pots = ref.watch(savingsProvider).valueOrNull?.savings ?? const <SavingsPot>[];
    final bills = ref.watch(billsProvider).valueOrNull?.bills ?? const <BillModel>[];
    final loans = ref.watch(loansProvider).valueOrNull?.loans ?? const <LoanModel>[];

    final matchedAccounts = (scope == 'all' || scope == 'accounts')
        ? accounts
            .where((a) =>
                q.isEmpty ||
                a.name.toLowerCase().contains(q) ||
                a.type.toLowerCase().contains(q) ||
                (a.subtype ?? '').toLowerCase().contains(q) ||
                a.currency.toLowerCase().contains(q))
            .take(5)
            .toList()
        : <FinancialAccount>[];

    final matchedTx = (scope == 'all' || scope == 'ledger')
        ? transactions
            .where((t) =>
                q.isEmpty ||
                t.category.toLowerCase().contains(q) ||
                (t.payee ?? '').toLowerCase().contains(q) ||
                (t.description ?? '').toLowerCase().contains(q) ||
                (t.accountName ?? '').toLowerCase().contains(q))
            .take(6)
            .toList()
        : <TransactionItem>[];

    final matchedBudgets = (scope == 'all' || scope == 'budgets')
        ? budgets
            .where((b) =>
                q.isEmpty ||
                b.name.toLowerCase().contains(q) ||
                (b.category ?? '').toLowerCase().contains(q))
            .take(5)
            .toList()
        : <BudgetModel>[];

    final matchedPots = (scope == 'all' || scope == 'savings')
        ? pots
            .where((p) =>
                q.isEmpty ||
                p.name.toLowerCase().contains(q) ||
                (p.category ?? '').toLowerCase().contains(q))
            .take(5)
            .toList()
        : <SavingsPot>[];

    final matchedBills = (scope == 'all' || scope == 'bills')
        ? bills
            .where((b) =>
                q.isEmpty ||
                b.name.toLowerCase().contains(q) ||
                b.category.toLowerCase().contains(q))
            .take(5)
            .toList()
        : <BillModel>[];

    final matchedLoans = (scope == 'all' || scope == 'loans')
        ? loans
            .where((l) =>
                q.isEmpty ||
                l.personName.toLowerCase().contains(q) ||
                (l.notes ?? '').toLowerCase().contains(q))
            .take(5)
            .toList()
        : <LoanModel>[];

    final allCats = (scope == 'all' || scope == 'categories')
        ? FinanceCategoryUtils.getStoredCategories([
            for (final t in transactions)
              if (t.category.trim().isNotEmpty) t.category,
          ])
        : const <FinanceCategoryItem>[];
    final matchedCategories = allCats
        .where((cat) => q.isEmpty || cat.name.toLowerCase().contains(q))
        .take(6)
        .toList();

    final totalCount = matchedAccounts.length +
        matchedTx.length +
        matchedBudgets.length +
        matchedPots.length +
        matchedBills.length +
        matchedLoans.length +
        matchedCategories.length;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: FinanceGlassCard(
        borderRadius: 22,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.search, size: 14, color: c.accent),
                    const SizedBox(width: 6),
                    Text(
                      'Search Finance',
                      style: FinanceTypography.display(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
                Text(
                  '$totalCount ${totalCount == 1 ? 'result' : 'results'}',
                  style: FinanceTypography.mono(
                    fontSize: 11,
                    color: c.textTertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Scope chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _scopes.map((s) {
                  final selected = scope == s.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onScopeChanged(s.id);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        height: 26,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: selected ? c.accent : c.bgTertiary,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: selected ? c.accent : c.separator,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          s.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: selected ? Colors.white : c.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),

            // Live scrollable results
            Flexible(
              child: totalCount == 0
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.searchX, size: 22, color: c.textTertiary),
                          const SizedBox(height: 6),
                          Text(
                            'No matching finance records',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  : SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (matchedAccounts.isNotEmpty) ...[
                            _inlineSectionHeader(c, 'Accounts', matchedAccounts.length),
                            const SizedBox(height: 6),
                            ...matchedAccounts.map((acc) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: TdPressable(
                                    onTap: () => onInspectAccount(acc),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 9),
                                      decoration: BoxDecoration(
                                        gradient: acc.cardGradient,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(acc.iconData, size: 15, color: Colors.white),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              acc.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            formatFinanceCurrency(
                                                acc.currentBalance, acc.currency),
                                            style: FinanceTypography.mono(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                )),
                            const SizedBox(height: 6),
                          ],
                          if (matchedTx.isNotEmpty) ...[
                            _inlineSectionHeader(c, 'Activity', matchedTx.length),
                            const SizedBox(height: 6),
                            ...matchedTx.map((tx) {
                              final style = FinanceCategoryUtils.getCategoryStyle(tx.category);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: TdPressable(
                                  onTap: () => onSelectTab(FinanceTab.ledger),
                                  child: AstryxInsetSurface(
                                    borderRadius: 12,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 28,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            color: c.isDark ? style.darkBg : style.lightBg,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(style.icon, size: 13, color: style.color),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                tx.displayTitle,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: c.textPrimary,
                                                ),
                                              ),
                                              Text(
                                                '${tx.category} · ${tx.date}',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  color: c.textTertiary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          '${tx.isIncome ? '+' : '-'}${formatFinanceCurrency(tx.amount, currency)}',
                                          style: FinanceTypography.mono(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: tx.isIncome ? c.emerald : c.rose,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                            const SizedBox(height: 6),
                          ],
                          if (matchedBudgets.isNotEmpty) ...[
                            _inlineSectionHeader(c, 'Budgets', matchedBudgets.length),
                            const SizedBox(height: 6),
                            ...matchedBudgets.map((b) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: TdPressable(
                                    onTap: () => onSelectTab(FinanceTab.budgets),
                                    child: AstryxInsetSurface(
                                      borderRadius: 12,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10, vertical: 8),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              b.name,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: c.textPrimary,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '${formatFinanceCurrency(b.currentAmount, currency)} / ${formatFinanceCurrency(b.targetAmount, currency)}',
                                            style: FinanceTypography.mono(
                                              fontSize: 11.5,
                                              color: c.amber,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                )),
                            const SizedBox(height: 6),
                          ],
                          if (matchedPots.isNotEmpty) ...[
                            _inlineSectionHeader(c, 'Savings Pots', matchedPots.length),
                            const SizedBox(height: 6),
                            ...matchedPots.map((pot) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: AstryxInsetSurface(
                                    borderRadius: 12,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            pot.name,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: c.textPrimary,
                                            ),
                                          ),
                                        ),
                                        TdPressable(
                                          onTap: () => onDepositPot(pot),
                                          child: Text(
                                            '+ Deposit',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: c.teal,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )),
                            const SizedBox(height: 6),
                          ],
                          if (matchedBills.isNotEmpty) ...[
                            _inlineSectionHeader(c, 'Bills', matchedBills.length),
                            const SizedBox(height: 6),
                            ...matchedBills.map((bill) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: AstryxInsetSurface(
                                    borderRadius: 12,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${bill.name} · ${formatFinanceCurrency(bill.amount, currency)}',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: c.textPrimary,
                                            ),
                                          ),
                                        ),
                                        if (bill.status != 'paid')
                                          TdPressable(
                                            onTap: () => onPayBill(bill),
                                            child: Text(
                                              'Pay',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: c.emerald,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                )),
                            const SizedBox(height: 6),
                          ],
                          if (matchedLoans.isNotEmpty) ...[
                            _inlineSectionHeader(c, 'Loans', matchedLoans.length),
                            const SizedBox(height: 6),
                            ...matchedLoans.map((loan) => Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: AstryxInsetSurface(
                                    borderRadius: 12,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${loan.personName} · ${formatFinanceCurrency(loan.remainingAmount, currency)}',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: c.textPrimary,
                                            ),
                                          ),
                                        ),
                                        if (loan.status != 'settled')
                                          TdPressable(
                                            onTap: () => onRepayLoan(loan),
                                            child: Text(
                                              'Repay',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w600,
                                                color: c.indigo,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                )),
                            const SizedBox(height: 6),
                          ],
                          if (matchedCategories.isNotEmpty) ...[
                            _inlineSectionHeader(c, 'Categories', matchedCategories.length),
                            const SizedBox(height: 6),
                            ...matchedCategories.map((cat) {
                              final style = FinanceCategoryUtils.getCategoryStyle(cat.name);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: TdPressable(
                                  onTap: () => onSelectTab(FinanceTab.categories),
                                  child: AstryxInsetSurface(
                                    borderRadius: 12,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 28,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            gradient: style.softGradient(c.isDark),
                                            shape: BoxShape.circle,
                                            border: Border.all(color: style.borderColor),
                                          ),
                                          child: Icon(style.icon, size: 13, color: style.color),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            cat.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: c.textPrimary,
                                            ),
                                          ),
                                        ),
                                        Icon(
                                          LucideIcons.chevronRight,
                                          size: 14,
                                          color: c.textTertiary,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inlineSectionHeader(FinanceColors c, String title, int count) {
    return Text(
      '$title ($count)',
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: c.textTertiary,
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
