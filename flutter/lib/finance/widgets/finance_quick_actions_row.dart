import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';
import '../sheets/add_transaction_sheet.dart';
import '../sheets/transfer_funds_sheet.dart';
import '../screens/credit_card_detail_screen.dart';
import '../screens/savings_screen.dart';

class FinanceQuickActionsRow extends ConsumerWidget {
  const FinanceQuickActionsRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _TactileActionTile(
            label: 'Income',
            icon: LucideIcons.arrowDown,
            accent: CyberNoirTheme.emeraldGreen,
            onTap: () => AddTransactionSheet.show(context, initialType: 'income'),
          ),
          _TactileActionTile(
            label: 'Expense',
            icon: LucideIcons.arrowUp,
            accent: CyberNoirTheme.roseRed,
            onTap: () => AddTransactionSheet.show(context, initialType: 'expense'),
          ),
          _TactileActionTile(
            label: 'Transfer',
            icon: LucideIcons.arrowLeftRight,
            accent: CyberNoirTheme.cyanAccent,
            onTap: () => TransferFundsSheet.show(context),
          ),
          _TactileActionTile(
            label: 'Due',
            icon: LucideIcons.receipt,
            accent: CyberNoirTheme.primaryViolet,
            onTap: () => _showDuesSheet(context, ref),
          ),
          _TactileActionTile(
            label: 'Template',
            icon: LucideIcons.zap,
            accent: CyberNoirTheme.amberOrange,
            onTap: () => _showTemplatesSheet(context),
          ),
        ],
      ),
    );
  }

  void _showDuesSheet(BuildContext context, WidgetRef ref) {
    final accounts = ref.read(accountsProvider).valueOrNull ?? [];
    final cards = accounts.where((a) => a.isCreditCard).toList();
    final dpsList = accounts
        .where((a) => a.isDps && (a.paidInstallments ?? 0) < (a.totalInstallments ?? 999))
        .toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: CyberNoirTheme.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dues & Upcoming Bills',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: CyberNoirTheme.textPrimary),
                ),
                const SizedBox(height: 12),
                if (cards.isEmpty && dpsList.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'No upcoming credit card bills or DPS installments.',
                        style: TextStyle(color: CyberNoirTheme.textSecondary),
                      ),
                    ),
                  ),
                ...cards.map((card) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: CyberNoirTheme.errorSurface,
                      child: const Icon(LucideIcons.creditCard, size: 18, color: CyberNoirTheme.roseRed),
                    ),
                    title: Text(card.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      'Outstanding: ${FinancialAccount.formatAmount(card.creditUsed, card.currencySymbol)}',
                      style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary),
                    ),
                    trailing: TextButton(
                      onPressed: () {
                        Navigator.pop(sheetCtx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CreditCardDetailScreen(accountId: card.id),
                          ),
                        );
                      },
                      child: const Text('View'),
                    ),
                  );
                }),
                ...dpsList.map((dps) {
                  final inst = dps.monthlyInstallment ?? 0;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: CyberNoirTheme.violetSurface,
                      child: const Icon(LucideIcons.piggyBank, size: 18, color: CyberNoirTheme.primaryViolet),
                    ),
                    title: Text(dps.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      'Installment: ${FinancialAccount.formatAmount(inst, dps.currencySymbol)}',
                      style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary),
                    ),
                    trailing: TextButton(
                      onPressed: () {
                        Navigator.pop(sheetCtx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const SavingsScreen()),
                        );
                      },
                      child: const Text('Pay'),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showTemplatesSheet(BuildContext context) {
    const templates = [
      {'title': 'Monthly Salary', 'type': 'income', 'cat': 'Salary', 'amount': 37000.0},
      {'title': 'Groceries & Dining', 'type': 'expense', 'cat': 'Food', 'amount': 1200.0},
      {'title': 'Coffee & Snacks', 'type': 'expense', 'cat': 'Snacks', 'amount': 250.0},
      {'title': 'Home Bills & Rent', 'type': 'expense', 'cat': 'Home', 'amount': 15000.0},
      {'title': 'Shopping Spree', 'type': 'expense', 'cat': 'Shopping', 'amount': 2500.0},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: CyberNoirTheme.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Quick Templates',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: CyberNoirTheme.textPrimary),
              ),
              const SizedBox(height: 12),
              ...templates.map((tpl) {
                final isIncome = tpl['type'] == 'income';
                final amt = tpl['amount'] as double;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: isIncome ? CyberNoirTheme.successSurface : CyberNoirTheme.warningSurface,
                    child: Icon(
                      isIncome ? LucideIcons.arrowDownLeft : LucideIcons.zap,
                      size: 18,
                      color: isIncome ? CyberNoirTheme.emeraldGreen : CyberNoirTheme.amberOrange,
                    ),
                  ),
                  title: Text(tpl['title'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(tpl['cat'] as String, style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary)),
                  trailing: Text(
                    FinancialAccount.formatAmount(amt, '৳'),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isIncome ? CyberNoirTheme.emeraldGreen : CyberNoirTheme.textPrimary,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    AddTransactionSheet.show(
                      context,
                      initialType: tpl['type'] as String,
                      initialCategory: tpl['cat'] as String,
                      initialAmount: amt,
                      initialPayee: tpl['title'] as String,
                    );
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}

class _TactileActionTile extends StatefulWidget {
  final String label;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  const _TactileActionTile({
    required this.label,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  @override
  State<_TactileActionTile> createState() => _TactileActionTileState();
}

class _TactileActionTileState extends State<_TactileActionTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: const Cubic(0.22, 1, 0.36, 1),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: CyberNoirTheme.surfaceCardElevated,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: CyberNoirTheme.borderSubtle),
              ),
              child: Center(
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: widget.accent.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(widget.icon, size: 17, color: widget.accent),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: CyberNoirTheme.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
