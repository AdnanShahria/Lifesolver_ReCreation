import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/bill.dart';
import '../models/budget.dart';
import '../models/financial_account.dart';
import '../models/loan.dart';
import '../models/savings_pot.dart';
import '../models/transaction.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../widgets/finance_ui_primitives.dart';

/// Exact port of Web `FinanceSearchModal.tsx`:
/// Universal search across Accounts, Activity (Ledger), Budgets, Pots, Bills, and Loans.
class FinanceSearchSheet extends StatefulWidget {
  final FinanceTab defaultScope;
  final String currency;
  final List<FinancialAccount> accounts;
  final List<TransactionItem> transactions;
  final List<BudgetModel> budgets;
  final List<SavingsPot> pots;
  final List<BillModel> bills;
  final List<LoanModel> loans;
  final ValueChanged<FinanceTab> onSelectTab;
  final ValueChanged<FinancialAccount> onInspectAccount;
  final ValueChanged<LoanModel> onRepayLoan;
  final ValueChanged<SavingsPot> onDepositPot;
  final ValueChanged<BillModel> onPayBill;

  const FinanceSearchSheet({
    super.key,
    required this.defaultScope,
    required this.currency,
    required this.accounts,
    required this.transactions,
    required this.budgets,
    required this.pots,
    required this.bills,
    required this.loans,
    required this.onSelectTab,
    required this.onInspectAccount,
    required this.onRepayLoan,
    required this.onDepositPot,
    required this.onPayBill,
  });

  static Future<void> show(
    BuildContext context, {
    required FinanceTab defaultScope,
    required String currency,
    required List<FinancialAccount> accounts,
    required List<TransactionItem> transactions,
    required List<BudgetModel> budgets,
    required List<SavingsPot> pots,
    required List<BillModel> bills,
    required List<LoanModel> loans,
    required ValueChanged<FinanceTab> onSelectTab,
    required ValueChanged<FinancialAccount> onInspectAccount,
    required ValueChanged<LoanModel> onRepayLoan,
    required ValueChanged<SavingsPot> onDepositPot,
    required ValueChanged<BillModel> onPayBill,
  }) {
    return FinanceModalSheet.show(
      context,
      builder: (_) => FinanceSearchSheet(
        defaultScope: defaultScope,
        currency: currency,
        accounts: accounts,
        transactions: transactions,
        budgets: budgets,
        pots: pots,
        bills: bills,
        loans: loans,
        onSelectTab: onSelectTab,
        onInspectAccount: onInspectAccount,
        onRepayLoan: onRepayLoan,
        onDepositPot: onDepositPot,
        onPayBill: onPayBill,
      ),
    );
  }

  @override
  State<FinanceSearchSheet> createState() => _FinanceSearchSheetState();
}

class _FinanceSearchSheetState extends State<FinanceSearchSheet> {
  final TextEditingController _queryCtrl = TextEditingController();
  late String _scope;

  static const _scopes = [
    (id: 'all', label: 'All'),
    (id: 'ledger', label: 'Activity'),
    (id: 'accounts', label: 'Accounts'),
    (id: 'budgets', label: 'Budgets'),
    (id: 'savings', label: 'Pots'),
    (id: 'bills', label: 'Bills'),
    (id: 'loans', label: 'Loans'),
  ];

  @override
  void initState() {
    super.initState();
    switch (widget.defaultScope) {
      case FinanceTab.wallets:
        _scope = 'accounts';
        break;
      case FinanceTab.ledger:
      case FinanceTab.budgets:
      case FinanceTab.savings:
      case FinanceTab.bills:
      case FinanceTab.loans:
        _scope = widget.defaultScope.name;
        break;
      default:
        _scope = 'all';
    }
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final q = _queryCtrl.text.trim().toLowerCase();

    final matchedAccounts = (_scope == 'all' || _scope == 'accounts')
        ? widget.accounts
            .where((a) =>
                q.isEmpty ||
                a.name.toLowerCase().contains(q) ||
                a.type.toLowerCase().contains(q) ||
                (a.subtype ?? '').toLowerCase().contains(q) ||
                a.currency.toLowerCase().contains(q))
            .take(6)
            .toList()
        : <FinancialAccount>[];

    final matchedTx = (_scope == 'all' || _scope == 'ledger')
        ? widget.transactions
            .where((t) =>
                q.isEmpty ||
                t.category.toLowerCase().contains(q) ||
                (t.payee ?? '').toLowerCase().contains(q) ||
                (t.description ?? '').toLowerCase().contains(q) ||
                (t.accountName ?? '').toLowerCase().contains(q))
            .take(8)
            .toList()
        : <TransactionItem>[];

    final matchedBudgets = (_scope == 'all' || _scope == 'budgets')
        ? widget.budgets
            .where((b) =>
                q.isEmpty ||
                b.name.toLowerCase().contains(q) ||
                (b.category ?? '').toLowerCase().contains(q))
            .take(6)
            .toList()
        : <BudgetModel>[];

    final matchedPots = (_scope == 'all' || _scope == 'savings')
        ? widget.pots
            .where((p) =>
                q.isEmpty ||
                p.name.toLowerCase().contains(q) ||
                (p.category ?? '').toLowerCase().contains(q))
            .take(6)
            .toList()
        : <SavingsPot>[];

    final matchedBills = (_scope == 'all' || _scope == 'bills')
        ? widget.bills
            .where((b) =>
                q.isEmpty ||
                b.name.toLowerCase().contains(q) ||
                b.category.toLowerCase().contains(q))
            .take(6)
            .toList()
        : <BillModel>[];

    final matchedLoans = (_scope == 'all' || _scope == 'loans')
        ? widget.loans
            .where((l) =>
                q.isEmpty ||
                l.personName.toLowerCase().contains(q) ||
                (l.notes ?? '').toLowerCase().contains(q))
            .take(6)
            .toList()
        : <LoanModel>[];

    final hasResults = matchedAccounts.isNotEmpty ||
        matchedTx.isNotEmpty ||
        matchedBudgets.isNotEmpty ||
        matchedPots.isNotEmpty ||
        matchedBills.isNotEmpty ||
        matchedLoans.isNotEmpty;

    return FinanceModalSheet(
      title: 'Search Finance',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search Field (avoid autofocus during sheet route slide-in to prevent keyboard flash/jitter)
          TextField(
            controller: _queryCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search Netflix, Food, bKash, Sarah...',
              prefixIcon: Icon(LucideIcons.search, size: 17, color: c.textTertiary),
              suffixIcon: _queryCtrl.text.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _queryCtrl.clear();
                        setState(() {});
                      },
                      icon: Icon(LucideIcons.x, size: 16, color: c.textTertiary),
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(color: c.borderButton),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(color: c.borderButton),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(color: c.accent, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Scope filter chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _scopes.map((s) {
                final selected = _scope == s.id;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _scope = s.id);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 28,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: selected ? c.accent : c.bgSecondary,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: selected ? c.accent : c.separator,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        s.label,
                        style: TextStyle(
                          fontSize: 12,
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
          const SizedBox(height: 16),

          if (!hasResults)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
              decoration: BoxDecoration(
                color: c.bgSecondary.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.separator),
              ),
              child: Column(
                children: [
                  Icon(LucideIcons.searchX, size: 28, color: c.textTertiary),
                  const SizedBox(height: 8),
                  Text(
                    'No matching finance records',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Try another keyword or switch scope chips above.',
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                ],
              ),
            )
          else ...[
            if (matchedAccounts.isNotEmpty) ...[
              _SectionTitle('Accounts', count: matchedAccounts.length),
              const SizedBox(height: 8),
              ...matchedAccounts.map((acc) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TdPressable(
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onInspectAccount(acc);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: acc.cardGradient,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(acc.iconData, size: 15, color: Colors.white),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    acc.name,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                  Text(
                                    '${acc.typeLabel} · ${acc.currency}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.white.withValues(alpha: 0.8),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              formatFinanceCurrency(acc.currentBalance, acc.currency),
                              style: FinanceTypography.mono(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )),
              const SizedBox(height: 10),
            ],

            if (matchedTx.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _SectionTitle('Ledger Entries', count: matchedTx.length),
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).pop();
                      widget.onSelectTab(FinanceTab.ledger);
                    },
                    child: Row(
                      children: [
                        Text(
                          'Open Ledger',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(LucideIcons.arrowUpRight, size: 13, color: c.accent),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...matchedTx.map((tx) {
                final style = FinanceCategoryUtils.getCategoryStyle(tx.category);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: AstryxInsetSurface(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: style.lightBg,
                            shape: BoxShape.circle,
                            border: Border.all(color: style.borderColor),
                          ),
                          child: Icon(style.icon, size: 15, color: style.color),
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
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                '${tx.category} · ${tx.date}',
                                style: TextStyle(fontSize: 11, color: c.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${tx.isIncome ? '+' : '-'}${formatFinanceCurrency(tx.amount, widget.currency)}',
                          style: FinanceTypography.mono(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: tx.isIncome ? c.emerald : c.rose,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 10),
            ],

            if (matchedBudgets.isNotEmpty) ...[
              _SectionTitle('Budgets', count: matchedBudgets.length),
              const SizedBox(height: 8),
              ...matchedBudgets.map((b) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TdPressable(
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onSelectTab(FinanceTab.budgets);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.bgPrimary,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.separator),
                        ),
                        child: Row(
                          children: [
                            Container(width: 4, height: 32, decoration: BoxDecoration(color: c.amber, borderRadius: BorderRadius.circular(4))),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(b.name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textPrimary)),
                                  Text(
                                    '${formatFinanceCurrency(b.currentAmount, widget.currency)} / ${formatFinanceCurrency(b.targetAmount, widget.currency)}',
                                    style: FinanceTypography.mono(fontSize: 11, color: c.textSecondary),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${b.percentSpent.round()}%',
                              style: FinanceTypography.mono(fontSize: 12, fontWeight: FontWeight.w700, color: c.amber),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )),
              const SizedBox(height: 10),
            ],

            if (matchedPots.isNotEmpty) ...[
              _SectionTitle('Savings Pots', count: matchedPots.length),
              const SizedBox(height: 8),
              ...matchedPots.map((pot) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.tealSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.teal.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(pot.name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textPrimary)),
                                Text(
                                  '${formatFinanceCurrency(pot.currentAmount, widget.currency)} / ${formatFinanceCurrency(pot.targetAmount, widget.currency)}',
                                  style: FinanceTypography.mono(fontSize: 11, color: c.teal),
                                ),
                              ],
                            ),
                          ),
                          TdPressable(
                            onTap: () {
                              Navigator.of(context).pop();
                              widget.onDepositPot(pot);
                            },
                            child: Container(
                              height: 28,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0D9488),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                '+ Deposit',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )),
              const SizedBox(height: 10),
            ],

            if (matchedBills.isNotEmpty) ...[
              _SectionTitle('Bills & Subscriptions', count: matchedBills.length),
              const SizedBox(height: 8),
              ...matchedBills.map((bill) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.roseSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.rose.withValues(alpha: 0.2)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(bill.name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textPrimary)),
                                Text(
                                  '${bill.recurrencePeriod} · Due ${bill.dueDate}',
                                  style: TextStyle(fontSize: 11, color: c.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            formatFinanceCurrency(bill.amount, widget.currency),
                            style: FinanceTypography.mono(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.textPrimary),
                          ),
                          if (bill.status != 'paid') ...[
                            const SizedBox(width: 8),
                            TdPressable(
                              onTap: () {
                                Navigator.of(context).pop();
                                widget.onPayBill(bill);
                              },
                              child: Container(
                                height: 28,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF059669),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                alignment: Alignment.center,
                                child: const Text('Pay', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )),
              const SizedBox(height: 10),
            ],

            if (matchedLoans.isNotEmpty) ...[
              _SectionTitle('Loans & Debt', count: matchedLoans.length),
              const SizedBox(height: 8),
              ...matchedLoans.map((loan) {
                final isGiven = loan.type == 'given';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.indigoSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.indigo.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isGiven ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
                          size: 16,
                          color: isGiven ? c.emerald : c.rose,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(loan.personName, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textPrimary)),
                              Text(
                                'Remaining ${formatFinanceCurrency(loan.remainingAmount, widget.currency)}',
                                style: FinanceTypography.mono(fontSize: 11, color: c.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        if (loan.status != 'settled')
                          TdPressable(
                            onTap: () {
                              Navigator.of(context).pop();
                              widget.onRepayLoan(loan);
                            },
                            child: Container(
                              height: 28,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF4F46E5),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              alignment: Alignment.center,
                              child: const Text('Repay', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white)),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final int count;
  const _SectionTitle(this.title, {required this.count});

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Text(
      '$title ($count)',
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        color: c.textSecondary,
      ),
    );
  }
}
