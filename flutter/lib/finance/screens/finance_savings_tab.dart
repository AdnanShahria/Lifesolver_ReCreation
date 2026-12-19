import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/savings_pot.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../widgets/finance_ui_primitives.dart';

/// 1-to-1 port of Web `SavingsPots.tsx` for mobile Finance.
class FinanceSavingsTab extends ConsumerStatefulWidget {
  final VoidCallback? onAddPot;
  final ValueChanged<SavingsPot>? onEditPot;
  final void Function(SavingsPot pot, String action)? onOpenActionModal;

  const FinanceSavingsTab({
    super.key,
    this.onAddPot,
    this.onEditPot,
    this.onOpenActionModal,
  });

  @override
  ConsumerState<FinanceSavingsTab> createState() => _FinanceSavingsTabState();
}

class _FinanceSavingsTabState extends ConsumerState<FinanceSavingsTab> {
  String? _expandedPotId;

  void _toggleExpand(String id) {
    setState(() {
      _expandedPotId = _expandedPotId == id ? null : id;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final currency = ref.watch(financeCurrencyProvider);
    final savingsAsync = ref.watch(savingsProvider);
    final data = savingsAsync.valueOrNull;
    final pots = data?.savings ?? const <SavingsPot>[];
    final summary = data?.summary;
    final isLoading = savingsAsync.isLoading && data == null;

    final totalSaved = summary?.totalSaved ?? 0.0;
    final totalTarget = summary?.totalTarget ?? 0.0;
    final overallProgress = (summary?.overallProgress ?? 0.0).clamp(0.0, 100.0);
    final activeCount = summary?.activePotsCount ?? pots.length;
    final overallPctLabel = overallProgress % 1 == 0
        ? overallProgress.toStringAsFixed(0)
        : overallProgress.toStringAsFixed(1);

    final totalSavedCard = SpotlightCard(
          spotlightColor: c.teal.withValues(alpha: 0.16),
          borderRadius: 24,
          borderColor: c.teal.withValues(alpha: 0.22),
          padding: const EdgeInsets.all(18),
          tintGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              c.teal.withValues(alpha: 0.10),
              Colors.transparent,
              c.emerald.withValues(alpha: 0.06),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: c.teal.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                LucideIcons.piggyBank,
                                size: 14,
                                color: c.teal,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Total Saved',
                              style: FinanceTypography.body(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: c.teal,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        FlipCounter(
                          value: formatFinanceCurrency(totalSaved, currency),
                          style: FinanceTypography.mono(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (activeCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: c.teal.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: c.teal.withValues(alpha: 0.25)),
                      ),
                      child: Text(
                        '$activeCount ${activeCount == 1 ? 'pot' : 'pots'}',
                        style: FinanceTypography.mono(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: c.teal,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  height: 8,
                  width: double.infinity,
                  color: c.bgTertiary,
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: overallProgress / 100.0,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [c.teal, c.emerald]),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RichText(
                    text: TextSpan(
                      style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                      children: [
                        const TextSpan(text: 'Target '),
                        TextSpan(
                          text: formatFinanceCurrency(totalTarget, currency),
                          style: FinanceTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$overallPctLabel% reached',
                    style: FinanceTypography.mono(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: c.teal,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

    final potsSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Savings Pots List ──
        if (isLoading)
          Column(
            children: List.generate(
              2,
              (index) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FinanceGlassCard(
                  borderRadius: 16,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 130,
                        height: 14,
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: 100,
                        height: 22,
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        height: 8,
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        else if (pots.isEmpty)
          FinanceGlassCard(
            borderRadius: 24,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: Column(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.separator),
                  ),
                  child: Icon(LucideIcons.piggyBank, size: 18, color: c.emerald),
                ),
                const SizedBox(height: 10),
                Text(
                  'No savings pots yet',
                  style: FinanceTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap + below to create a dedicated reserve for emergencies, travel, or gear.',
                  textAlign: TextAlign.center,
                  style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                ),
                if (widget.onAddPot != null) ...[
                  const SizedBox(height: 14),
                  BoardButton(
                    label: 'New Pot',
                    variant: 'secondary',
                    height: 36,
                    leadingIcon: LucideIcons.plus,
                    onPressed: widget.onAddPot,
                  ),
                ],
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (ctx, constraints) {
              final twoCol = constraints.maxWidth >= 420;
              final spacing = 12.0;
              final itemW = twoCol
                  ? (constraints.maxWidth - spacing) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final pot in pots)
                    SizedBox(
                      width: itemW,
                      child: _SavingsPotCard(
                        pot: pot,
                        currency: currency,
                        isExpanded: _expandedPotId == pot.id,
                        onToggleExpand: () => _toggleExpand(pot.id),
                        onEdit: widget.onEditPot != null
                            ? () => widget.onEditPot!(pot)
                            : null,
                        onDelete: () => _confirmDelete(pot),
                        onDeposit: () => _handlePotAction(pot, 'deposit'),
                        onWithdraw: () => _handlePotAction(pot, 'withdraw'),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 640) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 4, child: totalSavedCard),
              const SizedBox(width: 16),
              Expanded(flex: 8, child: potsSection),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            totalSavedCard,
            const SizedBox(height: 14),
            potsSection,
          ],
        );
      },
    );
  }

  void _handlePotAction(SavingsPot pot, String action) {
    if (widget.onOpenActionModal != null) {
      widget.onOpenActionModal!(pot, action);
      return;
    }
    _showFallbackActionSheet(pot, action);
  }

  Future<void> _showFallbackActionSheet(SavingsPot pot, String action) async {
    final isDeposit = action == 'deposit';
    final amountCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    bool logToLedger = true;
    bool submitting = false;

    await FinanceModalSheet.show(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final c = FinanceColors.of(context);
          final currency = ref.read(financeCurrencyProvider);
          return FinanceModalSheet(
            title: '${isDeposit ? 'Deposit to' : 'Withdraw from'} ${pot.name}',
            footer: Row(
              children: [
                Expanded(
                  child: BoardButton(
                    label: 'Cancel',
                    variant: 'secondary',
                    onPressed: submitting ? null : () => Navigator.of(ctx).pop(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BoardButton(
                    label: isDeposit ? 'Deposit' : 'Withdraw',
                    customColor: isDeposit ? c.emerald : c.rose,
                    loading: submitting,
                    onPressed: () async {
                      final amt = double.tryParse(amountCtrl.text.trim());
                      if (amt == null || amt <= 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Enter a valid amount')),
                        );
                        return;
                      }
                      if (!isDeposit && amt > pot.currentAmount) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Max withdrawable: ${formatFinanceCurrency(pot.currentAmount, currency)}',
                            ),
                          ),
                        );
                        return;
                      }
                      setModalState(() => submitting = true);
                      try {
                        if (isDeposit) {
                          await ref.read(savingsProvider.notifier).deposit(
                                pot.id,
                                amount: amt,
                                description: descCtrl.text.trim(),
                                logToLedger: logToLedger,
                              );
                        } else {
                          await ref.read(savingsProvider.notifier).withdraw(
                                pot.id,
                                amount: amt,
                                description: descCtrl.text.trim(),
                                logToLedger: logToLedger,
                              );
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } catch (e) {
                        setModalState(() => submitting = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Failed: $e')),
                          );
                        }
                      }
                    },
                  ),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const FieldLabel('Amount'),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: FinanceTypography.mono(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: '0.00',
                    prefixText: '${financeCurrencySymbol(currency)} ',
                  ),
                ),
                const SizedBox(height: 12),
                const FieldLabel('Note (optional)'),
                TextField(
                  controller: descCtrl,
                  decoration: InputDecoration(
                    hintText: isDeposit ? 'e.g. Monthly top-up' : 'e.g. Emergency transfer',
                  ),
                ),
                const SizedBox(height: 12),
                AstryxInsetSurface(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Log transaction in main ledger',
                        style: FinanceTypography.body(fontSize: 13, color: c.textPrimary),
                      ),
                      Switch.adaptive(
                        value: logToLedger,
                        activeTrackColor: c.accent,
                        onChanged: (v) => setModalState(() => logToLedger = v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    amountCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _confirmDelete(SavingsPot pot) async {
    final c = FinanceColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.bgFull,
        title: Text(
          'Delete Savings Pot',
          style: FinanceTypography.display(fontSize: 17, color: c.textPrimary),
        ),
        content: Text(
          'Are you sure you want to delete "${pot.name}" and all its transaction logs?',
          style: FinanceTypography.body(fontSize: 14, color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Delete', style: TextStyle(color: c.rose, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await ref.read(savingsProvider.notifier).deletePot(pot.id);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete pot: $e')),
          );
        }
      }
    }
  }
}

class _SavingsPotCard extends StatelessWidget {
  final SavingsPot pot;
  final String currency;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;
  final VoidCallback onDeposit;
  final VoidCallback onWithdraw;

  const _SavingsPotCard({
    required this.pot,
    required this.currency,
    required this.isExpanded,
    required this.onToggleExpand,
    this.onEdit,
    required this.onDelete,
    required this.onDeposit,
    required this.onWithdraw,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final double progress = pot.progressPercentage.clamp(0.0, 100.0);
    final bool isFunded = progress >= 100.0;
    final String pctStr = pot.progressPercentage % 1 == 0
        ? pot.progressPercentage.toStringAsFixed(0)
        : pot.progressPercentage.toStringAsFixed(1);

    return FinanceGlassCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          pot.name,
                          style: FinanceTypography.display(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        if (isFunded)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.emeraldSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: c.emerald.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(LucideIcons.sparkles, size: 11, color: c.emerald),
                                const SizedBox(width: 4),
                                Text(
                                  'Funded',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: c.emerald,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          (pot.category != null && pot.category!.isNotEmpty)
                              ? pot.category!
                              : 'Savings',
                          style: FinanceTypography.body(
                            fontSize: 12,
                            color: c.textSecondary,
                          ),
                        ),
                        if (pot.deadlineDate != null && pot.deadlineDate!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.bgSecondary,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: c.separator),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  LucideIcons.calendar,
                                  size: 11,
                                  color: c.textTertiary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  pot.deadlineDate!,
                                  style: FinanceTypography.mono(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onEdit != null)
                    TdPressable(
                      onTap: onEdit,
                      child: SizedBox(
                        width: 32,
                        height: 32,
                        child: Center(
                          child: Icon(
                            LucideIcons.pencil,
                            size: 14,
                            color: c.textTertiary,
                          ),
                        ),
                      ),
                    ),
                  TdPressable(
                    onTap: onDelete,
                    child: SizedBox(
                      width: 32,
                      height: 32,
                      child: Center(
                        child: Icon(
                          LucideIcons.trash2,
                          size: 14,
                          color: c.textTertiary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Amount + progress
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  formatFinanceCurrency(pot.currentAmount, currency),
                  style: FinanceTypography.mono(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'of ${formatFinanceCurrency(pot.targetAmount, currency)}',
                style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 6,
              width: double.infinity,
              color: c.bgSecondary,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: progress / 100.0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: FinanceCategoryUtils.dynamicGradient(c.emerald),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$pctStr% saved',
                style: FinanceTypography.body(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: c.textSecondary,
                ),
              ),
              Text(
                isFunded
                    ? 'Target reached'
                    : '${formatFinanceCurrency(pot.remainingTarget, currency)} left',
                style: FinanceTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: c.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: c.separator),
          const SizedBox(height: 10),

          // Actions & History toggle
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  TdPressable(
                    onTap: onDeposit,
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF059669),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.arrowDownLeft, size: 14, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'Deposit',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TdPressable(
                    onTap: pot.currentAmount <= 0 ? null : onWithdraw,
                    child: Opacity(
                      opacity: pot.currentAmount <= 0 ? 0.45 : 1.0,
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: c.borderButton),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(LucideIcons.arrowUpRight, size: 14, color: c.textPrimary),
                            const SizedBox(width: 4),
                            Text(
                              'Withdraw',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (pot.transactions.isNotEmpty)
                TdPressable(
                  onTap: onToggleExpand,
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${pot.transactions.length} logs',
                          style: FinanceTypography.body(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          isExpanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                          size: 14,
                          color: c.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),

          // Expandable Activity History
          TdSectionCollapse(
            expanded: isExpanded && pot.transactions.isNotEmpty,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                Divider(height: 1, color: c.separator),
                const SizedBox(height: 10),
                Text(
                  'ACTIVITY HISTORY',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: c.textTertiary,
                  ),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 176),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: pot.transactions.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, idx) {
                      final tx = pot.transactions[idx];
                      final isDep = tx.type == 'deposit';
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.separator),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: isDep ? c.emerald : c.rose,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                (tx.description != null && tx.description!.isNotEmpty)
                                    ? tx.description!
                                    : (isDep ? 'Deposit' : 'Withdrawal'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FinanceTypography.body(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              tx.date,
                              style: FinanceTypography.mono(
                                fontSize: 11,
                                fontWeight: FontWeight.w400,
                                color: c.textTertiary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${isDep ? '+' : '-'}${formatFinanceCurrency(tx.amount, currency)}',
                              style: FinanceTypography.mono(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDep ? c.emerald : c.rose,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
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
