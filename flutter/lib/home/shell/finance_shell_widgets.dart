part of '../finance_shell_screen.dart';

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
  final VoidCallback onMind;
  final VoidCallback onModules;

  const _MobileBottomNavDock({
    required this.onHome,
    required this.onPlanner,
    required this.onMind,
    required this.onModules,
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
                  icon: LucideIcons.brain,
                  label: 'Mind',
                  isActive: false,
                  onTap: onMind,
                ),
              ),
              Expanded(
                child: _BottomNavSlot(
                  icon: LucideIcons.chevronsUpDown,
                  label: 'Modules',
                  isActive: false,
                  onTap: onModules,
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

