import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';

class TotalBalanceHeroCard extends ConsumerWidget {
  final List<FinancialAccount> accounts;
  final VoidCallback? onAccountsTap;
  final VoidCallback? onSavingsTap;
  final VoidCallback? onCardDueTap;

  const TotalBalanceHeroCard({
    super.key,
    required this.accounts,
    this.onAccountsTap,
    this.onSavingsTap,
    this.onCardDueTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hideBalance = ref.watch(hideBalanceProvider);
    final selectedMonth = ref.watch(selectedMonthProvider);

    final liquidBalance = accounts
        .where((a) => !a.excludeFromNetWorth && !a.isCreditCard && !a.isSavings)
        .fold<double>(0.0, (sum, a) => sum + a.currentBalance);
    final totalSavings = accounts
        .where((a) => a.isSavings)
        .fold<double>(0.0, (sum, a) => sum + a.currentBalance);
    final cardDue = accounts
        .where((a) => a.isCreditCard)
        .fold<double>(0.0, (sum, a) => sum + a.creditUsed);

    final primarySymbol = accounts.isNotEmpty ? accounts.first.currencySymbol : '৳';
    final formattedTotal = FinancialAccount.formatAmount(liquidBalance, primarySymbol);
    final formattedSavings = FinancialAccount.formatAmount(totalSavings, primarySymbol);
    final formattedCardDue = FinancialAccount.formatAmount(cardDue, primarySymbol);
    final monthLabel = DateFormat('MMM yyyy').format(selectedMonth);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF064E3B), Color(0xFF065F46), Color(0xFF0F766E)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: CyberNoirTheme.emeraldGreen.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF065F46).withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _HeroWavePainter()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top row: Total balance + tooltip & Month Selector pill
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Total balance',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Tooltip(
                            message: 'Combined liquid balance across wallets, banks, and cash',
                            child: Icon(
                              LucideIcons.info,
                              size: 14,
                              color: Colors.white.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
                      InkWell(
                        onTap: () => _showMonthPicker(context, ref, selectedMonth),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.calendar, size: 13, color: Colors.white),
                              const SizedBox(width: 6),
                              Text(
                                monthLabel,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(LucideIcons.chevronDown, size: 14, color: Colors.white),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Balance Amount + Eye Toggle (Transitions.dev smooth cross-fade)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Flexible(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          switchInCurve: const Cubic(0.16, 1, 0.3, 1),
                          switchOutCurve: const Cubic(0.16, 1, 0.3, 1),
                          child: FittedBox(
                            key: ValueKey<bool>(hideBalance),
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              hideBalance ? '$primarySymbol ••••••' : formattedTotal,
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                                color: Colors.white,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          ref.read(hideBalanceProvider.notifier).state = !hideBalance;
                        },
                        icon: Icon(
                          hideBalance ? LucideIcons.eyeOff : LucideIcons.eye,
                          size: 19,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Bottom summary strip
                  Wrap(
                    spacing: 14,
                    runSpacing: 8,
                    children: [
                      _SummaryLinkChip(
                        icon: LucideIcons.wallet,
                        label: '${accounts.length} accounts total',
                        onTap: onAccountsTap,
                      ),
                      _SummaryLinkChip(
                        icon: LucideIcons.piggyBank,
                        label: hideBalance ? 'Savings ••••' : 'Savings $formattedSavings',
                        onTap: onSavingsTap,
                      ),
                      if (cardDue > 0 || accounts.any((a) => a.isCreditCard))
                        _SummaryLinkChip(
                          icon: LucideIcons.creditCard,
                          label: hideBalance ? 'Card due ••••' : 'Card due $formattedCardDue',
                          onTap: onCardDueTap,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMonthPicker(BuildContext context, WidgetRef ref, DateTime current) {
    final now = DateTime.now();
    final months = List.generate(
      12,
      (i) => DateTime(now.year, now.month - i, 1),
    );
    showModalBottomSheet(
      context: context,
      backgroundColor: CyberNoirTheme.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select Period',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: CyberNoirTheme.textPrimary),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: months.map((m) {
                  final isSel = m.year == current.year && m.month == current.month;
                  return InkWell(
                    onTap: () {
                      ref.read(selectedMonthProvider.notifier).state = m;
                      Navigator.pop(context);
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSel ? CyberNoirTheme.emeraldGreen : CyberNoirTheme.surfaceCardElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSel ? CyberNoirTheme.emeraldGreen : CyberNoirTheme.borderSubtle,
                        ),
                      ),
                      child: Text(
                        DateFormat('MMM yyyy').format(m),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isSel ? Colors.black : CyberNoirTheme.textPrimary,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryLinkChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _SummaryLinkChip({
    required this.icon,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: Colors.white.withValues(alpha: 0.85)),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.92),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(0, size.height * 0.78)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.62,
        size.width * 0.7,
        size.height * 0.82,
      )
      ..quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.92,
        size.width,
        size.height * 0.72,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
