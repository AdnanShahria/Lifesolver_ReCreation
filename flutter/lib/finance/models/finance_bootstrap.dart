import 'budget.dart';
import 'finance_analytics.dart';
import 'financial_account.dart';
import 'savings_pot.dart';
import 'transaction.dart';

class FinanceBootstrapCounts {
  final int overdueBillsCount;
  final int activeLoansCount;

  const FinanceBootstrapCounts({
    this.overdueBillsCount = 0,
    this.activeLoansCount = 0,
  });

  factory FinanceBootstrapCounts.fromJson(Map<String, dynamic> json) {
    return FinanceBootstrapCounts(
      overdueBillsCount: (json['overdueBillsCount'] as num?)?.toInt() ?? 0,
      activeLoansCount: (json['activeLoansCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class FinanceBootstrapData {
  final List<FinancialAccount> accounts;
  final AccountsSummary? accountsSummary;
  final LedgerResponse ledger;
  final BudgetsResponse budgets;
  final SavingsResponse savings;
  final FinanceAnalyticsModel analytics;
  final FinanceBootstrapCounts counts;

  const FinanceBootstrapData({
    required this.accounts,
    this.accountsSummary,
    required this.ledger,
    required this.budgets,
    required this.savings,
    required this.analytics,
    required this.counts,
  });
}
