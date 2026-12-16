import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';
import '../sheets/manage_account_sheet.dart';
import '../sheets/transfer_funds_sheet.dart';

class SavingsScreen extends ConsumerWidget {
  const SavingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider).valueOrNull ?? [];
    final hideBalance = ref.watch(hideBalanceProvider);

    final fdrList = accounts.where((a) => a.isFdr).toList();
    final dpsList = accounts.where((a) => a.isDps).toList();
    final otherSavings = accounts.where((a) => a.isSavings && !a.isFdr && !a.isDps).toList();

    final fdrTotal = fdrList.fold<double>(0.0, (s, a) => s + a.currentBalance);
    final dpsTotal = dpsList.fold<double>(0.0, (s, a) => s + a.currentBalance);
    final otherTotal = otherSavings.fold<double>(0.0, (s, a) => s + a.currentBalance);
    final totalSavings = fdrTotal + dpsTotal + otherTotal;

    final projectedMaturity = [...fdrList, ...dpsList, ...otherSavings]
        .fold<double>(0.0, (s, a) => s + (a.maturityAmount ?? a.currentBalance));

    final sym = accounts.isNotEmpty ? accounts.first.currencySymbol : '৳';
    final upcomingDps = dpsList
        .where((d) => (d.paidInstallments ?? 0) < (d.totalInstallments ?? 999))
        .toList();

    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      appBar: AppBar(
        title: const Text('Savings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'Add FDR or DPS',
            icon: const Icon(LucideIcons.plus, size: 20),
            onPressed: () => ManageAccountSheet.show(
              context,
              initialType: 'savings',
              initialSubtype: 'fdr',
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Total Savings Hero Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF064E3B), Color(0xFF065F46), Color(0xFF0F766E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: CyberNoirTheme.emeraldGreen.withValues(alpha: 0.35)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total savings',
                    style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.85)),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      hideBalance ? '$sym ••••••' : FinancialAccount.formatAmount(totalSavings, sym),
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _HeroSplitBox(
                          label: 'FDR',
                          value: hideBalance ? '$sym ••••' : FinancialAccount.formatAmount(fdrTotal, sym),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _HeroSplitBox(
                          label: 'DPS',
                          value: hideBalance ? '$sym ••••' : FinancialAccount.formatAmount(dpsTotal, sym),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    hideBalance
                        ? 'Projected at maturity $sym ••••••'
                        : 'Projected at maturity ${FinancialAccount.formatAmount(projectedMaturity, sym)}',
                    style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.85)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Upcoming Installments
            if (upcomingDps.isNotEmpty) ...[
              const Text(
                'Upcoming',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CyberNoirTheme.textPrimary),
              ),
              const SizedBox(height: 10),
              ...upcomingDps.map((dps) {
                final daysLeft = dps.dueDate != null
                    ? dps.dueDate!.difference(DateTime.now()).inDays.clamp(0, 365)
                    : 1;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: CyberNoirTheme.surfaceCardElevated,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: CyberNoirTheme.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: CyberNoirTheme.skyBlue.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(LucideIcons.calendarClock, size: 20, color: CyberNoirTheme.skyBlue),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(dps.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(
                              'Installment in $daysLeft days',
                              style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          TransferFundsSheet.show(
                            context,
                            destinationAccount: dps,
                            initialAmount: dps.monthlyInstallment ?? 5000,
                            title: 'Pay ${dps.name} Installment',
                          );
                        },
                        child: const Text(
                          'Pay',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: CyberNoirTheme.emeraldGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 12),
            ],

            // Fixed Deposits Section
            _SectionHeader(
              title: 'Fixed deposits (${fdrList.length})',
              onAdd: () => ManageAccountSheet.show(
                context,
                initialType: 'savings',
                initialSubtype: 'fdr',
              ),
            ),
            const SizedBox(height: 10),
            if (fdrList.isEmpty)
              const _EmptySavingsHint(text: 'No Fixed Deposits yet. Tap + Add to create one.')
            else
              ...fdrList.map((fdr) => _FdrCard(fdr: fdr, hideBalance: hideBalance)),

            const SizedBox(height: 20),

            // DPS Section
            _SectionHeader(
              title: 'DPS (${dpsList.length})',
              onAdd: () => ManageAccountSheet.show(
                context,
                initialType: 'savings',
                initialSubtype: 'dps',
              ),
            ),
            const SizedBox(height: 10),
            if (dpsList.isEmpty)
              const _EmptySavingsHint(text: 'No DPS accounts yet. Tap + Add to create one.')
            else
              ...dpsList.map((dps) => _DpsCard(dps: dps, hideBalance: hideBalance)),
          ],
        ),
      ),
    );
  }
}

class _HeroSplitBox extends StatelessWidget {
  final String label;
  final String value;

  const _HeroSplitBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: Colors.white.withValues(alpha: 0.78))),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Colors.white,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback onAdd;

  const _SectionHeader({required this.title, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: CyberNoirTheme.textPrimary),
        ),
        InkWell(
          onTap: onAdd,
          borderRadius: BorderRadius.circular(10),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.plus, size: 15, color: CyberNoirTheme.emeraldGreen),
                SizedBox(width: 4),
                Text(
                  'Add',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: CyberNoirTheme.emeraldGreen,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FdrCard extends StatelessWidget {
  final FinancialAccount fdr;
  final bool hideBalance;

  const _FdrCard({required this.fdr, required this.hideBalance});

  @override
  Widget build(BuildContext context) {
    final sym = fdr.currencySymbol;
    final principal = FinancialAccount.formatAmount(fdr.currentBalance, sym);
    final maturity = FinancialAccount.formatAmount(fdr.maturityAmount ?? fdr.currentBalance, sym);
    final rate = fdr.interestRate != null ? '${fdr.interestRate!.toStringAsFixed(1)}%' : '—';

    return InkWell(
      onTap: () => ManageAccountSheet.show(context, account: fdr),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: CyberNoirTheme.surfaceCardElevated,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: CyberNoirTheme.borderSubtle),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: CyberNoirTheme.emeraldGreen.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(LucideIcons.lock, size: 19, color: CyberNoirTheme.emeraldGreen),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(fdr.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                        hideBalance ? '$sym •••• · $rate' : '$principal · $rate',
                        style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      hideBalance ? '$sym ••••' : maturity,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: CyberNoirTheme.emeraldGreen,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${fdr.daysUntilMaturity} days left',
                      style: const TextStyle(fontSize: 11, color: CyberNoirTheme.textSecondary),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: fdr.fdrProgress),
              duration: const Duration(milliseconds: 350),
              curve: const Cubic(0.16, 1, 0.3, 1),
              builder: (context, val, _) => ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: val,
                  minHeight: 5,
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  valueColor: const AlwaysStoppedAnimation<Color>(CyberNoirTheme.emeraldGreen),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DpsCard extends StatelessWidget {
  final FinancialAccount dps;
  final bool hideBalance;

  const _DpsCard({required this.dps, required this.hideBalance});

  @override
  Widget build(BuildContext context) {
    final sym = dps.currencySymbol;
    final inst = FinancialAccount.formatAmount(dps.monthlyInstallment ?? 0, sym);
    final paid = dps.paidInstallments ?? 0;
    final total = dps.totalInstallments ?? 60;
    final nextDate = dps.dueDate != null ? DateFormat('dd MMM yyyy').format(dps.dueDate!) : 'Next month';

    return InkWell(
      onTap: () => ManageAccountSheet.show(context, account: dps),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: CyberNoirTheme.surfaceCardElevated,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: CyberNoirTheme.borderSubtle),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: CyberNoirTheme.primaryViolet.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(LucideIcons.piggyBank, size: 19, color: CyberNoirTheme.primaryViolet),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(dps.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                        hideBalance ? '$sym ••••/month · $paid/$total paid' : '$inst/month · $paid/$total paid',
                        style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    TransferFundsSheet.show(
                      context,
                      destinationAccount: dps,
                      initialAmount: dps.monthlyInstallment ?? 5000,
                      title: 'Pay ${dps.name} Installment',
                    );
                  },
                  child: const Text(
                    'Pay',
                    style: TextStyle(fontWeight: FontWeight.w700, color: CyberNoirTheme.emeraldGreen),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: dps.dpsProgress),
              duration: const Duration(milliseconds: 350),
              curve: const Cubic(0.16, 1, 0.3, 1),
              builder: (context, val, _) => ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: val,
                  minHeight: 5,
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  valueColor: const AlwaysStoppedAnimation<Color>(CyberNoirTheme.emeraldGreen),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Next: $nextDate',
              style: const TextStyle(fontSize: 12, color: CyberNoirTheme.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptySavingsHint extends StatelessWidget {
  final String text;
  const _EmptySavingsHint({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CyberNoirTheme.surfaceCardElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CyberNoirTheme.borderSubtle),
      ),
      child: Text(text, style: const TextStyle(fontSize: 13, color: CyberNoirTheme.textSecondary)),
    );
  }
}
