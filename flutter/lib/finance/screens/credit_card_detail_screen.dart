import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';
import '../sheets/add_transaction_sheet.dart';
import '../sheets/manage_account_sheet.dart';
import '../sheets/transfer_funds_sheet.dart';

class CreditCardDetailScreen extends ConsumerWidget {
  final String accountId;

  const CreditCardDetailScreen({super.key, required this.accountId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider).valueOrNull ?? [];
    final card = accounts.where((a) => a.id == accountId).firstOrNull;
    final transactions = ref.watch(transactionsProvider).valueOrNull ?? [];

    if (card == null) {
      return Scaffold(
        backgroundColor: CyberNoirTheme.bgRoot,
        appBar: AppBar(title: const Text('Credit Card')),
        body: const Center(child: Text('Account not found.')),
      );
    }

    final cardTx = transactions.where((t) => t.accountId == card.id).toList();
    final totalIn = cardTx.where((t) => t.isIncome).fold<double>(0.0, (s, t) => s + t.amount);
    final totalOut = cardTx.where((t) => !t.isIncome).fold<double>(0.0, (s, t) => s + t.amount);

    final sym = card.currencySymbol;
    final double? limit = card.creditLimit;
    final used = card.creditUsed;
    final double? available =
        limit != null ? (limit - used).clamp(0.0, double.infinity) : null;
    final util =
        (limit != null && limit > 0) ? (used / limit).clamp(0.0, 1.0) : 0.0;

    final statementAmt = card.statementBalance ?? used;
    final minDue = card.minimumDue ?? (statementAmt * 0.05);
    final remaining = card.remainingStatement;
    final unbilled = card.unbilledAmount ?? (used - statementAmt).clamp(0.0, double.infinity);
    final dueLabel = card.dueDate != null ? DateFormat('dd MMM yyyy').format(card.dueDate!) : 'Not set';

    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      appBar: AppBar(
        title: Text(card.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'Edit card',
            icon: const Icon(LucideIcons.pencil, size: 18),
            onPressed: () => ManageAccountSheet.show(context, account: card),
          ),
          IconButton(
            tooltip: 'Delete card',
            icon: const Icon(LucideIcons.trash2, size: 18, color: CyberNoirTheme.roseRed),
            onPressed: () => _confirmDelete(context, ref, card),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Summary Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: CyberNoirTheme.surfaceCardElevated,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: CyberNoirTheme.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(LucideIcons.creditCard, size: 20, color: CyberNoirTheme.textPrimary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          card.name,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('Outstanding', style: TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary)),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      FinancialAccount.formatAmount(used, sym),
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        color: CyberNoirTheme.roseRed,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _MiniMetricBox(
                          label: 'Total in',
                          value: FinancialAccount.formatAmount(totalIn, sym),
                          valueColor: CyberNoirTheme.emeraldGreen,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _MiniMetricBox(
                          label: 'Total out',
                          value: FinancialAccount.formatAmount(totalOut > 0 ? totalOut : unbilled, sym),
                          valueColor: CyberNoirTheme.roseRed,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Credit Limit & Statement Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: CyberNoirTheme.surfaceCardElevated,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: CyberNoirTheme.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Credit card', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          card.dueDate != null ? 'Due $dueLabel' : 'Due: Not set',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: CyberNoirTheme.textSecondary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _ColumnStat(
                          label: 'Limit',
                          value: limit != null
                              ? FinancialAccount.formatAmount(limit, sym)
                              : 'Not set',
                          color: CyberNoirTheme.textPrimary,
                        ),
                      ),
                      Expanded(
                        child: _ColumnStat(
                          label: 'Used',
                          value: FinancialAccount.formatAmount(used, sym),
                          color: CyberNoirTheme.roseRed,
                        ),
                      ),
                      Expanded(
                        child: _ColumnStat(
                          label: 'Available',
                          value: available != null
                              ? FinancialAccount.formatAmount(available, sym)
                              : 'Not set',
                          color: CyberNoirTheme.emeraldGreen,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: util),
                    duration: const Duration(milliseconds: 350),
                    curve: const Cubic(0.16, 1, 0.3, 1),
                    builder: (context, val, _) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: val,
                          minHeight: 7,
                          backgroundColor: Colors.white.withValues(alpha: 0.08),
                          valueColor: AlwaysStoppedAnimation<Color>(
                            val > 0.8 ? CyberNoirTheme.roseRed : CyberNoirTheme.emeraldGreen,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    limit != null && limit > 0
                        ? '${(util * 100).round()}% of the limit used'
                        : 'Credit limit not set',
                    style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Divider(color: CyberNoirTheme.dividerSubtle),
                  ),
                  Text(
                    'Statement · ${DateFormat('d MMM yyyy').format(DateTime.now())}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _ColumnStat(
                          label: 'Statement',
                          value: FinancialAccount.formatAmount(statementAmt, sym),
                          color: CyberNoirTheme.textPrimary,
                        ),
                      ),
                      Expanded(
                        child: _ColumnStat(
                          label: 'Minimum due',
                          value: FinancialAccount.formatAmount(minDue, sym),
                          color: CyberNoirTheme.skyBlue,
                        ),
                      ),
                      Expanded(
                        child: _ColumnStat(
                          label: 'Remaining',
                          value: FinancialAccount.formatAmount(remaining, sym),
                          color: CyberNoirTheme.roseRed,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        card.dueDate != null ? 'Due $dueLabel' : 'Due: Not set',
                        style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary),
                      ),
                      Text(
                        'Unbilled ${FinancialAccount.formatAmount(unbilled, sym)}',
                        style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        TransferFundsSheet.show(
                          context,
                          destinationAccount: card,
                          initialAmount: remaining > 0 ? remaining : used,
                          title: 'Pay ${card.name} Bill',
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F766E),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      icon: const Icon(LucideIcons.creditCard, size: 17),
                      label: const Text('Pay bill', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Activity Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Activity', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                TextButton.icon(
                  onPressed: () => AddTransactionSheet.show(context, accountId: card.id),
                  icon: const Icon(LucideIcons.plus, size: 15),
                  label: const Text('Add charge'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (cardTx.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: CyberNoirTheme.surfaceCardElevated,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: CyberNoirTheme.borderSubtle),
                ),
                child: const Text(
                  'No recent transactions recorded on this card.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: CyberNoirTheme.textSecondary),
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: CyberNoirTheme.surfaceCardElevated,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: CyberNoirTheme.borderSubtle),
                ),
                child: Column(
                  children: List.generate(cardTx.length, (i) {
                    final tx = cardTx[i];
                    return Column(
                      children: [
                        ListTile(
                          leading: CircleAvatar(
                            backgroundColor: tx.pastelColor,
                            child: Icon(tx.iconData, size: 17, color: tx.iconColor),
                          ),
                          title: Text(tx.payee ?? tx.category, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                          subtitle: Text(tx.date, style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary)),
                          trailing: Text(
                            FinancialAccount.formatAmount(tx.isIncome ? tx.amount : -tx.amount, sym, showSign: true),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [FontFeature.tabularFigures()],
                              color: tx.isIncome ? CyberNoirTheme.emeraldGreen : CyberNoirTheme.roseRed,
                            ),
                          ),
                        ),
                        if (i < cardTx.length - 1) const Divider(height: 1, indent: 68, color: CyberNoirTheme.dividerSubtle),
                      ],
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, FinancialAccount card) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CyberNoirTheme.surfaceCard,
        title: Text('Delete ${card.name}?'),
        content: const Text('This removes the card from your accounts list.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: CyberNoirTheme.roseRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await ref.read(accountsProvider.notifier).deleteAccount(card.id);
      if (context.mounted) Navigator.pop(context);
    }
  }
}

class _MiniMetricBox extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _MiniMetricBox({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: CyberNoirTheme.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CyberNoirTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: CyberNoirTheme.textSecondary)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: valueColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColumnStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _ColumnStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: CyberNoirTheme.textSecondary)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
