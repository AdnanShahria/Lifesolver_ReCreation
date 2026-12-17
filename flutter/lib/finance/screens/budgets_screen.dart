import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/budget.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';
import '../widgets/budget_balance_ring_widget.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  static Color _accentForStatus(String status) {
    switch (status) {
      case 'exceeded':
        return CyberNoirTheme.roseRed;
      case 'warning':
        return CyberNoirTheme.amberOrange;
      default:
        return CyberNoirTheme.emeraldGreen;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budgetsAsync = ref.watch(budgetsProvider);
    final accounts = ref.watch(accountsProvider).valueOrNull ?? [];
    final symbol = accounts.isNotEmpty ? accounts.first.currencySymbol : '৳';

    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      appBar: AppBar(
        title: const Text('Spending Budgets', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        actions: [
          IconButton(
            tooltip: 'Refresh budgets',
            icon: const Icon(LucideIcons.refreshCw, size: 18),
            onPressed: () => ref.read(budgetsProvider.notifier).refresh(),
          ),
        ],
      ),
      body: budgetsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        error: (_, __) => const Center(
          child: Text('Unable to load budgets right now. Please try again.'),
        ),
        data: (budgetsResponse) {
          final overview = budgetsResponse.overview;
          final budgets = budgetsResponse.budgets;

          return RefreshIndicator(
            onRefresh: () => ref.read(budgetsProvider.notifier).refresh(),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
              physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BudgetBalanceRingWidget(
                    overview: overview,
                    onSettingTap: () {
                      ref.read(budgetsProvider.notifier).refresh();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Budgets synced with database.')),
                      );
                    },
                  ),
                  const SizedBox(height: 20),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Active Budgets',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: CyberNoirTheme.textPrimary),
                      ),
                      Text(
                        '${budgets.length} ${budgets.length == 1 ? 'budget' : 'budgets'}',
                        style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (budgets.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: CyberNoirTheme.surfaceCardElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
                      ),
                      child: const Text(
                        'No budgets configured yet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: CyberNoirTheme.textSecondary, fontSize: 13),
                      ),
                    )
                  else
                    ...budgets.map(
                      (b) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _buildCategoryBudgetCard(b, symbol),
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

  Widget _buildCategoryBudgetCard(BudgetModel budget, String symbol) {
    final target = budget.targetAmount > 0 ? budget.targetAmount : 1.0;
    final spent = budget.currentAmount;
    final ratio = (spent / target).clamp(0.0, 1.0);
    final remaining = (budget.targetAmount - spent).clamp(0.0, double.infinity);
    final accent = _accentForStatus(budget.status);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CyberNoirTheme.surfaceCardElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      budget.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    if (budget.isOverallPeriod)
                      Text(
                        '${(budget.period ?? 'monthly')[0].toUpperCase()}${(budget.period ?? 'monthly').substring(1)} Budget · All categories',
                        style: const TextStyle(fontSize: 11, color: CyberNoirTheme.textSecondary),
                      )
                    else if (budget.category != null && budget.category!.isNotEmpty)
                      Text(
                        budget.category!,
                        style: const TextStyle(fontSize: 11, color: CyberNoirTheme.textSecondary),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${FinancialAccount.formatAmount(spent, symbol)} / ${FinancialAccount.formatAmount(budget.targetAmount, symbol)}',
                style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: CyberNoirTheme.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: Colors.white.withValues(alpha: 0.06),
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${budget.percentSpent.toStringAsFixed(0)}% spent',
                style: TextStyle(fontSize: 11, color: accent, fontWeight: FontWeight.w600),
              ),
              Text(
                '${FinancialAccount.formatAmount(remaining, symbol)} left',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: CyberNoirTheme.emeraldGreen),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
