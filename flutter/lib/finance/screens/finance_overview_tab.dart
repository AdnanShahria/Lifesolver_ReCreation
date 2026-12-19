import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/financial_account.dart';
import '../models/transaction.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../widgets/accounts_carousel_widget.dart';
import '../widgets/finance_responsive_grid.dart';
import '../widgets/finance_ui_primitives.dart';

/// Exact port of Web `FinanceOverviewDemo.tsx`:
/// Accounts Carousel Deck + Date Pill & Quick Actions + 3-Part KPI SpotlightCard +
/// 2-Part Budget/Savings SpotlightCard + Active Goals + Recent Activity (top 6).
class FinanceOverviewTab extends ConsumerStatefulWidget {
  final void Function(String type, [int isSpecial]) onOpenTransactionModal;
  final ValueChanged<TransactionItem>? onEditTransaction;
  final VoidCallback onAddNewAccount;
  final void Function(FinancialAccount acc, String section) onEditAccount;
  final ValueChanged<FinancialAccount> onTransfer;
  final ValueChanged<FinanceTab>? onSwitchTab;

  const FinanceOverviewTab({
    super.key,
    required this.onOpenTransactionModal,
    this.onEditTransaction,
    required this.onAddNewAccount,
    required this.onEditAccount,
    required this.onTransfer,
    this.onSwitchTab,
  });

  @override
  ConsumerState<FinanceOverviewTab> createState() => _FinanceOverviewTabState();
}

class _FinanceOverviewTabState extends ConsumerState<FinanceOverviewTab> {
  DateTime _currentDate = DateTime.now();
  String? _carouselSelectedAccountId;
  String? _expandedTxId;

  bool get _isTodaySelected {
    final now = DateTime.now();
    return _currentDate.year == now.year &&
        _currentDate.month == now.month &&
        _currentDate.day == now.day;
  }

  void _switchTab(FinanceTab tab) {
    if (widget.onSwitchTab != null) {
      widget.onSwitchTab!(tab);
    } else {
      ref.read(financeTabProvider.notifier).state = tab;
    }
  }

  Future<void> _pickDate() async {
    final c = FinanceColors.of(context);
    final picked = await showDatePicker(
      context: context,
      initialDate: _currentDate,
      firstDate: DateTime(2015),
      lastDate: DateTime(2035),
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: Theme.of(ctx).colorScheme.copyWith(
                  primary: c.accent,
                  surface: c.bgPrimary,
                  onSurface: c.textPrimary,
                ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _currentDate = picked);
    }
  }

  Future<void> _handleDeleteTx(TransactionItem tx) async {
    final c = FinanceColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: c.bgPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Delete transaction?',
          style: FinanceTypography.display(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: c.textPrimary,
          ),
        ),
        content: Text(
          'Delete this transaction record?',
          style: TextStyle(fontSize: 13.5, color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(color: c.rose, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(ledgerProvider.notifier).deleteTransaction(tx.id);
      if (mounted && _expandedTxId == tx.id) {
        setState(() => _expandedTxId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    ref.watch(financeMetaVersionProvider);

    final accountsAsync = ref.watch(accountsProvider);
    final ledgerAsync = ref.watch(ledgerProvider);
    final budgetsAsync = ref.watch(budgetsProvider);
    final savingsAsync = ref.watch(savingsProvider);
    final currency = ref.watch(financeCurrencyProvider);
    final hideBalances = ref.watch(hideBalanceProvider);

    final accounts = accountsAsync.valueOrNull ?? const <FinancialAccount>[];
    final ledger = ledgerAsync.valueOrNull;
    final summary = ledger?.summary;
    final transactions = ledger?.transactions ?? const <TransactionItem>[];
    final budgetsData = budgetsAsync.valueOrNull;
    final savingsData = savingsAsync.valueOrNull;

    String displayMoney(double amount) =>
        hideBalances ? '••••••' : formatFinanceCurrency(amount, currency);

    final dateLabel = _isTodaySelected
        ? 'Today'
        : DateFormat('MMM d').format(_currentDate);

    final totalBalance = summary?.totalBalance ?? 0.0;
    final monthlyIncome = summary?.monthlyIncome ?? 0.0;
    final monthlyExpense = summary?.monthlyExpense ?? 0.0;
    final hasCashflow = monthlyIncome > 0 || monthlyExpense > 0;
    final expenseBarPercent = monthlyIncome > 0
        ? ((monthlyExpense / monthlyIncome) * 100).round().clamp(0, 100)
        : (monthlyExpense > 0 ? 100 : 0);
    final incomeBarPercent =
        hasCashflow ? (100 - expenseBarPercent).clamp(0, 100) : 0;

    final totalBudgetLimit = budgetsData?.monthlyBudget?.targetAmount ??
        budgetsData?.overview.totalTarget ??
        0.0;
    final totalBudgetSpent = totalBudgetLimit > 0
        ? math.max(
            budgetsData?.overview.totalMonthlyExpenses ?? 0.0,
            math.max(budgetsData?.overview.totalSpent ?? 0.0, monthlyExpense),
          )
        : 0.0;
    final budgetDifference = totalBudgetLimit - totalBudgetSpent;
    final budgetOverPercentage = totalBudgetLimit > 0
        ? ((totalBudgetSpent / totalBudgetLimit) * 100).round()
        : 0;

    final totalSavings = savingsData?.summary.totalSaved ?? 0.0;
    final activeSavingsCount = savingsData?.summary.activePotsCount ?? 0;
    final potsList = savingsData?.savings ?? const [];
    final totalSavingsTarget = potsList.fold<double>(
      0.0,
      (acc, pot) => acc + pot.targetAmount,
    );
    final savingsPercent = totalSavingsTarget > 0
        ? ((totalSavings / totalSavingsTarget) * 100).round().clamp(0, 100)
        : 0;

    final goals = <({
      String id,
      String name,
      double current,
      double target,
      int percent,
      Color color,
    })>[
      if (totalBudgetLimit > 0)
        (
          id: 'current-budget',
          name: 'Monthly Budget',
          current: totalBudgetSpent,
          target: totalBudgetLimit,
          percent: math.min(100, budgetOverPercentage).clamp(0, 100),
          color: totalBudgetSpent > totalBudgetLimit ? c.rose : c.amber,
        ),
      ...potsList.take(3).map(
            (p) => (
              id: p.id,
              name: p.name,
              current: p.currentAmount,
              target: p.targetAmount,
              percent: p.targetAmount > 0
                  ? ((p.currentAmount / p.targetAmount) * 100)
                      .round()
                      .clamp(0, 100)
                  : 0,
              color: c.teal,
            ),
          ),
    ];

    final recentTransactions = transactions.take(6).toList();

    final accountsCarousel = AccountsCarouselWidget(
      accounts: accounts,
      selectedAccountId: _carouselSelectedAccountId,
      onSelectAccount: (id) =>
          setState(() => _carouselSelectedAccountId = id),
      onAddNewAccount: widget.onAddNewAccount,
      onEditAccount: widget.onEditAccount,
      onTransfer: widget.onTransfer,
      isLoading: accountsAsync.isLoading && accounts.isEmpty,
      hideBalances: hideBalances,
    );

    final rightOverviewStart = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
          // ── 2. Date Pill + Analytics & Add Quick Actions Row ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TdPressable(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(999),
                child: FinanceGlassPill(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.calendar, size: 14, color: c.sky),
                      const SizedBox(width: 6),
                      Text(
                        dateLabel,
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
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TdPressable(
                    onTap: () => _switchTab(FinanceTab.analytics),
                    borderRadius: BorderRadius.circular(999),
                    child: Tooltip(
                      message: 'Analytics',
                      child: FinanceGlassPill(
                        padding: EdgeInsets.zero,
                        child: SizedBox(
                          width: 34,
                          height: 34,
                          child: Icon(
                            LucideIcons.slidersHorizontal,
                            size: 14,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TdPressable(
                    onTap: () => widget.onOpenTransactionModal('expense', 0),
                    borderRadius: BorderRadius.circular(999),
                    child: Tooltip(
                      message: 'Add Transaction',
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [c.accent, c.accentHover],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: c.accent.withValues(alpha: 0.28),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          LucideIcons.plus,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ── 3. Merged 3-Part KPI SpotlightCard: Income | Spent | Balance ──
          SpotlightCard(
            spotlightColor: c.emerald.withValues(alpha: 0.14),
            borderColor: c.isDark ? const Color(0x26FFFFFF) : c.glassCardBorder,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Income
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: c.emeraldSoft,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: c.emerald.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Icon(
                                  LucideIcons.arrowUpRight,
                                  size: 12,
                                  color: c.emerald,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Income',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          FlipCounter(
                            value: displayMoney(monthlyIncome),
                            style: FinanceTypography.mono(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: c.emerald,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  VerticalDivider(width: 1, thickness: 1, color: c.separator),

                  // Spent + Ratio Bar
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: c.roseSoft,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: c.rose.withValues(alpha: 0.22),
                                      ),
                                    ),
                                    child: Icon(
                                      LucideIcons.arrowDownLeft,
                                      size: 12,
                                      color: c.rose,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Spent',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              FlipCounter(
                                value: displayMoney(monthlyExpense),
                                style: FinanceTypography.mono(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: c.rose,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Tooltip(
                            message: 'Expenses vs Income: $expenseBarPercent%',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: Container(
                                height: 4,
                                color: c.bgTertiary,
                                child: (expenseBarPercent > 0 ||
                                        incomeBarPercent > 0)
                                    ? Row(
                                        children: [
                                          if (expenseBarPercent > 0)
                                            Expanded(
                                              flex: expenseBarPercent,
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  gradient: FinanceCategoryUtils.dynamicGradient(c.rose),
                                                ),
                                              ),
                                            ),
                                          if (incomeBarPercent > 0)
                                            Expanded(
                                              flex: incomeBarPercent,
                                              child: Container(
                                                decoration: BoxDecoration(
                                                  gradient: FinanceCategoryUtils.dynamicGradient(c.emerald),
                                                ),
                                              ),
                                            ),
                                        ],
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  VerticalDivider(width: 1, thickness: 1, color: c.separator),

                  // Balance
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: c.skySoft,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: c.sky.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Icon(
                                  LucideIcons.wallet,
                                  size: 12,
                                  color: c.sky,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'Balance',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          FlipCounter(
                            value: displayMoney(totalBalance),
                            style: FinanceTypography.mono(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color:
                                  totalBalance >= 0 ? c.textPrimary : c.rose,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // ── 4. Merged 2-Part SpotlightCard: Budget | Savings ──
          SpotlightCard(
            spotlightColor: c.amber.withValues(alpha: 0.14),
            borderColor: c.isDark ? const Color(0x26FFFFFF) : c.glassCardBorder,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Budget half
                  Expanded(
                    child: TdPressable(
                      onTap: () => _switchTab(FinanceTab.budgets),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          color: c.amberSoft,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: c.amber.withValues(alpha: 0.22),
                                          ),
                                        ),
                                        child: Icon(
                                          LucideIcons.target,
                                          size: 12,
                                          color: c.amber,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'Budget',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            height: 1.2,
                                            fontWeight: FontWeight.w600,
                                            color: c.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  LucideIcons.externalLink,
                                  size: 12,
                                  color: c.textTertiary,
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              displayMoney(budgetDifference),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FinanceTypography.mono(
                                fontSize: 16,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                color: budgetDifference < 0 ? c.rose : c.textPrimary,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${displayMoney(totalBudgetSpent)} / ${displayMoney(totalBudgetLimit)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FinanceTypography.mono(
                                fontSize: 10.5,
                                height: 1.2,
                                fontWeight: FontWeight.w500,
                                color: c.textTertiary,
                              ),
                            ),
                            const SizedBox(height: 5),
                            _ProgressBar(
                              percent: math.min(100, budgetOverPercentage).clamp(0, 100),
                              fillColor: totalBudgetSpent > totalBudgetLimit
                                  ? c.rose
                                  : c.amber,
                              trackColor: c.bgTertiary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  VerticalDivider(width: 1, thickness: 1, color: c.separator),

                  // Savings half
                  Expanded(
                    child: TdPressable(
                      onTap: () => _switchTab(FinanceTab.savings),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 22,
                                        height: 22,
                                        decoration: BoxDecoration(
                                          color: c.tealSoft,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: c.teal.withValues(alpha: 0.22),
                                          ),
                                        ),
                                        child: Icon(
                                          LucideIcons.piggyBank,
                                          size: 12,
                                          color: c.teal,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'Savings',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            height: 1.2,
                                            fontWeight: FontWeight.w600,
                                            color: c.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  LucideIcons.externalLink,
                                  size: 12,
                                  color: c.textTertiary,
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              displayMoney(totalSavings),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FinanceTypography.mono(
                                fontSize: 16,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                color: c.teal,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '$activeSavingsCount active ${activeSavingsCount == 1 ? 'pot' : 'pots'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FinanceTypography.mono(
                                fontSize: 10.5,
                                height: 1.2,
                                fontWeight: FontWeight.w500,
                                color: c.textTertiary,
                              ),
                            ),
                            const SizedBox(height: 5),
                            _ProgressBar(
                              percent: savingsPercent,
                              fillColor: c.teal,
                              trackColor: c.bgTertiary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── 5. Active Goals Card ──
          if (goals.isNotEmpty) ...[
            const SizedBox(height: 12),
            FinanceGlassCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Active Goals',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      ),
                      Text(
                        '${goals.length} active',
                        style: FinanceTypography.mono(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: c.textTertiary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FinanceResponsiveGrid(
                    spacing: 12,
                    allowThreeCols: false,
                    twoColBreakpoint: 420,
                    children: List.generate(goals.length, (i) {
                      final g = goals[i];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  g.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${displayMoney(g.current)} / ${displayMoney(g.target)}',
                                style: FinanceTypography.mono(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: c.textTertiary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          _ProgressBar(
                            percent: g.percent,
                            fillColor: g.color,
                            trackColor: c.bgTertiary,
                          ),
                        ],
                      );
                    }),
                  ),
                ],
              ),
            ),
          ],
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 680) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 38, child: accountsCarousel),
                  const SizedBox(width: 16),
                  Expanded(flex: 62, child: rightOverviewStart),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                accountsCarousel,
                const SizedBox(height: 18),
                rightOverviewStart,
              ],
            );
          },
        ),

          const SizedBox(height: 20),

          // ── 6. Recent Activity Section ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Activity',
                  style: FinanceTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: c.textPrimary,
                  ),
                ),
                TdPressable(
                  onTap: () => _switchTab(FinanceTab.ledger),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View all',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.accent,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(LucideIcons.externalLink, size: 12, color: c.accent),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          if (recentTransactions.isEmpty)
            FinanceGlassCard(
              borderRadius: 24,
              padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(LucideIcons.wallet, size: 28, color: c.textTertiary),
                  const SizedBox(height: 8),
                  Text(
                    'No transactions recorded yet',
                    style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  TdPressable(
                    onTap: () => widget.onOpenTransactionModal('expense', 0),
                    child: Text(
                      '+ Add First Transaction',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: c.accent,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final isMultiCol = constraints.maxWidth >= 500;
                final items = List.generate(recentTransactions.length, (idx) {
                  final tx = recentTransactions[idx];
                  final catStyle = FinanceCategoryUtils.getCategoryStyle(tx.category);
                  final isExpanded = _expandedTxId == tx.id;
                  final walletLabel = tx.accountName ?? 'Cash Wallet';
                  final formattedDate = tx.date.isNotEmpty
                      ? tx.date
                      : (tx.createdAt != null && tx.createdAt!.length >= 10
                          ? tx.createdAt!.substring(0, 10)
                          : '');

                  final rowWidget = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TdPressable(
                        onTap: () {
                          setState(() {
                            _expandedTxId = isExpanded ? null : tx.id;
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Compact Row
                              Row(
                                children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: c.isDark
                                          ? catStyle.darkBg
                                          : catStyle.lightBg,
                                      border: Border.all(color: catStyle.borderColor),
                                    ),
                                    child: Icon(
                                      catStyle.icon,
                                      size: 16,
                                      color: catStyle.color,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tx.displayTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: c.textPrimary,
                                            height: 1.2,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          tx.category,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: c.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        hideBalances
                                            ? '••••••'
                                            : '${tx.isIncome ? '+' : '-'}${formatFinanceCurrency(tx.amount, currency)}',
                                        style: FinanceTypography.mono(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: tx.isIncome ? c.emerald : c.rose,
                                          height: 1.2,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: 112),
                                        child: Text(
                                          walletLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: c.textTertiary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),

                              // Expandable Details
                              TdSectionCollapse(
                                expanded: isExpanded,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 10),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Divider(height: 1, color: c.separator),
                                      const SizedBox(height: 10),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                formattedDate,
                                                style: FinanceTypography.mono(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w500,
                                                  color: c.textTertiary,
                                                ),
                                              ),
                                              if (tx.isSpecial == 1) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: c.indigoSoft,
                                                    borderRadius:
                                                        BorderRadius.circular(999),
                                                    border: Border.all(
                                                      color: c.indigo
                                                          .withValues(alpha: 0.25),
                                                    ),
                                                  ),
                                                  child: Text(
                                                    'Capital',
                                                    style: FinanceTypography.mono(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.w500,
                                                      color: c.indigo,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          if (tx.description != null &&
                                              tx.description!.trim().isNotEmpty) ...[
                                            const SizedBox(width: 10),
                                            Flexible(
                                              child: Text(
                                                tx.description!.trim(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.right,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: c.textSecondary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          if (widget.onEditTransaction != null) ...[
                                            _CompactActionChip(
                                              icon: LucideIcons.pencil,
                                              label: 'Edit',
                                              textColor: c.textPrimary,
                                              bgColor: c.bgSecondary,
                                              borderColor: c.separator,
                                              onTap: () =>
                                                  widget.onEditTransaction!(tx),
                                            ),
                                            const SizedBox(width: 6),
                                          ],
                                          _CompactActionChip(
                                            icon: LucideIcons.trash2,
                                            label: 'Delete',
                                            textColor: c.rose,
                                            bgColor: c.roseSoft,
                                            borderColor: c.rose.withValues(alpha: 0.22),
                                            onTap: () => _handleDeleteTx(tx),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!isMultiCol && idx < recentTransactions.length - 1)
                        Padding(
                          padding: const EdgeInsets.only(left: 60, right: 14),
                          child: Divider(
                            height: 1,
                            thickness: 0.8,
                            color: c.separator,
                          ),
                        ),
                    ],
                  );

                  if (isMultiCol) {
                    return FinanceGlassCard(
                      borderRadius: 16,
                      padding: EdgeInsets.zero,
                      child: rowWidget,
                    );
                  }
                  return rowWidget;
                });

                if (isMultiCol) {
                  return FinanceResponsiveGrid(
                    spacing: 10,
                    children: items,
                  );
                }
                return FinanceGlassCard(
                  borderRadius: 18,
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: items,
                  ),
                );
              },
            ),
        ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  final int percent;
  final Color fillColor;
  final Color trackColor;

  const _ProgressBar({
    required this.percent,
    required this.fillColor,
    required this.trackColor,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = percent.clamp(0, 100);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 6,
        width: double.infinity,
        color: trackColor,
        alignment: Alignment.centerLeft,
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 450),
          curve: const Cubic(0.16, 1, 0.3, 1),
          widthFactor: clamped / 100.0,
          child: Container(
            decoration: BoxDecoration(
              gradient: FinanceCategoryUtils.dynamicGradient(fillColor),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color textColor;
  final Color bgColor;
  final Color borderColor;
  final VoidCallback onTap;

  const _CompactActionChip({
    required this.icon,
    required this.label,
    required this.textColor,
    required this.bgColor,
    required this.borderColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return TdPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: textColor),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
