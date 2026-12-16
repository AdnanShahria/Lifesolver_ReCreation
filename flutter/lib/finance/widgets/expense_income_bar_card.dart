import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';

class ExpenseIncomeBarCard extends ConsumerWidget {
  final double totalExpense;
  final double totalIncome;
  final String currencySymbol;

  const ExpenseIncomeBarCard({
    super.key,
    required this.totalExpense,
    required this.totalIncome,
    this.currencySymbol = '৳',
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hideBalance = ref.watch(hideBalanceProvider);
    final total = totalExpense + totalIncome;
    final expenseRatio = total > 0 ? (totalExpense / total).clamp(0.06, 0.94) : 0.25;

    final expenseText = hideBalance
        ? '$currencySymbol ••••'
        : FinancialAccount.formatAmount(totalExpense, currencySymbol);
    final incomeText = hideBalance
        ? '$currencySymbol ••••'
        : FinancialAccount.formatAmount(totalIncome, currencySymbol);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: CyberNoirTheme.surfaceCardElevated,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CyberNoirTheme.borderSubtle),
      ),
      child: Row(
        children: [
          // Total Expense (left)
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(LucideIcons.arrowUpRight, size: 13, color: CyberNoirTheme.roseRed),
                    SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Total expense',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: CyberNoirTheme.textSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    expenseText,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: CyberNoirTheme.roseRed,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Dual-segment Animated Bar (center)
          Expanded(
            flex: 4,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: expenseRatio),
                duration: const Duration(milliseconds: 350),
                curve: const Cubic(0.16, 1, 0.3, 1),
                builder: (context, value, _) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: SizedBox(
                      height: 8,
                      child: Row(
                        children: [
                          Expanded(
                            flex: (value * 1000).round().clamp(1, 999),
                            child: Container(color: CyberNoirTheme.roseRed),
                          ),
                          Expanded(
                            flex: ((1 - value) * 1000).round().clamp(1, 999),
                            child: Container(color: CyberNoirTheme.emeraldGreen),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          // Total Income (right)
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        'Total income',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11, color: CyberNoirTheme.textSecondary),
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(LucideIcons.arrowDownLeft, size: 13, color: CyberNoirTheme.emeraldGreen),
                  ],
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    incomeText,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: CyberNoirTheme.emeraldGreen,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
