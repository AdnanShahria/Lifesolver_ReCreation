import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';
import '../widgets/total_balance_hero_card.dart';
import '../widgets/expense_income_bar_card.dart';
import '../widgets/accounts_carousel_widget.dart';
import '../widgets/finance_quick_actions_row.dart';
import '../widgets/daily_grouped_ledger_widget.dart';
import '../sheets/add_transaction_sheet.dart';
import '../sheets/transfer_funds_sheet.dart';
import '../sheets/manage_account_sheet.dart';
import 'accounts_list_screen.dart';
import 'credit_card_detail_screen.dart';
import 'savings_screen.dart';

class FinanceScreen extends ConsumerWidget {
  const FinanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accountsAsync = ref.watch(accountsProvider);
    final analyticsAsync = ref.watch(financeAnalyticsProvider);
    final accounts = accountsAsync.valueOrNull ?? [];

    final primarySymbol = accounts.isNotEmpty ? accounts.first.currencySymbol : '৳';
    final totalExpense = analyticsAsync.valueOrNull?.totalExpense ?? 0.0;
    final totalIncome = analyticsAsync.valueOrNull?.totalIncome ?? 0.0;

    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: CyberNoirTheme.emeraldGreen.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: CyberNoirTheme.emeraldGreen.withValues(alpha: 0.35),
                ),
              ),
              child: const Icon(LucideIcons.wallet, size: 17, color: CyberNoirTheme.emeraldGreen),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Personal Hisab', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Text(
                  'Accounts, Cards & Savings',
                  style: TextStyle(fontSize: 11, color: CyberNoirTheme.emeraldGreen),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Savings (FDR & DPS)',
            icon: const Icon(LucideIcons.piggyBank, size: 19, color: CyberNoirTheme.textSecondary),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SavingsScreen()),
              );
            },
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(LucideIcons.refreshCw, size: 18, color: CyberNoirTheme.textSecondary),
            onPressed: () {
              ref.read(accountsProvider.notifier).refresh();
              ref.invalidate(transactionsProvider);
              ref.invalidate(budgetsOverviewProvider);
              ref.invalidate(financeAnalyticsProvider);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(accountsProvider.notifier).refresh();
          ref.invalidate(transactionsProvider);
          ref.invalidate(financeAnalyticsProvider);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
          padding: const EdgeInsets.only(bottom: 110),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Total Balance Hero Card (Emerald Gradient + Eye Toggle + Month Picker)
              TotalBalanceHeroCard(
                accounts: accounts,
                onAccountsTap: () => _openAccountsList(context),
                onSavingsTap: () => _openSavings(context),
                onCardDueTap: () {
                  final firstCard = accounts.where((a) => a.isCreditCard).firstOrNull;
                  if (firstCard != null) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CreditCardDetailScreen(accountId: firstCard.id),
                      ),
                    );
                  } else {
                    _openAccountsList(context);
                  }
                },
              ),

              // 2. Expense vs Income Ratio Bar
              ExpenseIncomeBarCard(
                totalExpense: totalExpense,
                totalIncome: totalIncome,
                currencySymbol: primarySymbol,
              ),
              const SizedBox(height: 8),

              // 3. Stacked "My Accounts" Deck (Bencho tactile spring physics)
              AccountsCarouselWidget(
                accounts: accounts,
                selectedAccountId: null,
                onSelectAccount: (accId) {
                  final found = accId == null
                      ? null
                      : accounts.where((a) => a.id == accId).firstOrNull;
                  if (found != null) _openAccountDetail(context, found);
                },
                onAddNewAccount: () => ManageAccountSheet.show(context),
                onEditAccount: (acc, section) => ManageAccountSheet.show(
                  context,
                  accountToEdit: acc,
                  initialSection: section,
                ),
                onTransfer: (source) => TransferFundsSheet.show(
                  context,
                  sourceAccount: source,
                ),
              ),
              const SizedBox(height: 12),

              // 4. 5 Quick Action Tiles (Income, Expense, Transfer, Due, Template)
              const FinanceQuickActionsRow(),
              const SizedBox(height: 12),

              // 5. Daily Grouped Ledger
              DailyGroupedLedgerWidget(
                onAddTransaction: () => AddTransactionSheet.show(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAccountsList(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AccountsListScreen()),
    );
  }

  void _openSavings(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SavingsScreen()),
    );
  }

  void _openAccountDetail(BuildContext context, FinancialAccount acc) {
    if (acc.isCreditCard) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CreditCardDetailScreen(accountId: acc.id)),
      );
    } else if (acc.isSavings) {
      _openSavings(context);
    } else {
      ManageAccountSheet.show(context, account: acc);
    }
  }
}
