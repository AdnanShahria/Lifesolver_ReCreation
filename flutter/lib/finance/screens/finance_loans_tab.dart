import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/loan.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../widgets/finance_responsive_grid.dart';
import '../widgets/finance_ui_primitives.dart';

/// 1-to-1 port of Web `LoansTracker.tsx` for mobile Finance.
class FinanceLoansTab extends ConsumerStatefulWidget {
  final VoidCallback? onAddLoan;
  final ValueChanged<LoanModel>? onEditLoan;
  final ValueChanged<LoanModel>? onOpenRepayModal;

  const FinanceLoansTab({
    super.key,
    this.onAddLoan,
    this.onEditLoan,
    this.onOpenRepayModal,
  });

  @override
  ConsumerState<FinanceLoansTab> createState() => _FinanceLoansTabState();
}

class _FinanceLoansTabState extends ConsumerState<FinanceLoansTab> {
  String _filterType = 'all'; // 'all' | 'given' | 'taken'

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final currency = ref.watch(financeCurrencyProvider);
    final loansAsync = ref.watch(loansProvider);
    final data = loansAsync.valueOrNull;
    final loans = data?.loans ?? const <LoanModel>[];
    final summary = data?.summary;
    final isLoading = loansAsync.isLoading && data == null;

    final givenLoans = loans.where((l) => l.type == 'given').toList();
    final takenLoans = loans.where((l) => l.type == 'taken').toList();
    final visibleLoans = _filterType == 'given'
        ? givenLoans
        : (_filterType == 'taken' ? takenLoans : loans);

    final netDebt = summary?.netDebt ?? 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── 3-Col Lent | Borrowed | Net SpotlightCard ──
        SpotlightCard(
          spotlightColor: c.indigo.withValues(alpha: 0.14),
          borderRadius: 24,
          tintGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              c.emerald.withValues(alpha: 0.04),
              Colors.transparent,
              c.rose.withValues(alpha: 0.04),
            ],
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                _LoanSummaryCell(
                  label: 'Lent',
                  value: '+${formatFinanceCurrency(summary?.totalReceivable ?? 0.0, currency)}',
                  color: c.emerald,
                ),
                VerticalDivider(width: 1, color: c.separator),
                _LoanSummaryCell(
                  label: 'Borrowed',
                  value: '-${formatFinanceCurrency(summary?.totalPayable ?? 0.0, currency)}',
                  color: c.rose,
                ),
                VerticalDivider(width: 1, color: c.separator),
                _LoanSummaryCell(
                  label: 'Net',
                  value: formatFinanceCurrency(netDebt, currency),
                  color: netDebt <= 0 ? c.emerald : c.rose,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        if (isLoading)
          Column(
            children: List.generate(
              2,
              (_) => Padding(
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
        else if (loans.isEmpty)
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
                  child: Icon(LucideIcons.handCoins, size: 18, color: c.indigo),
                ),
                const SizedBox(height: 10),
                Text(
                  'No loan records yet',
                  style: FinanceTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap + below to track lent or borrowed funds without skewing cash flow.',
                  textAlign: TextAlign.center,
                  style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                ),
                if (widget.onAddLoan != null) ...[
                  const SizedBox(height: 14),
                  BoardButton(
                    label: 'New Loan',
                    variant: 'secondary',
                    height: 36,
                    leadingIcon: LucideIcons.plus,
                    onPressed: widget.onAddLoan,
                  ),
                ],
              ],
            ),
          )
        else ...[
          BoardSegmentedControl<String>(
            value: _filterType,
            items: [
              (value: 'all', label: 'All (${loans.length})', icon: null, activeColor: null),
              (value: 'given', label: 'Lent (${givenLoans.length})', icon: null, activeColor: null),
              (value: 'taken', label: 'Borrowed (${takenLoans.length})', icon: null, activeColor: null),
            ],
            onChanged: (v) => setState(() => _filterType = v),
          ),
          const SizedBox(height: 12),
          if (visibleLoans.isEmpty)
            FinanceGlassCard(
              borderRadius: 16,
              padding: const EdgeInsets.all(22),
              child: Text(
                _filterType == 'given'
                    ? 'No money lent out currently.'
                    : 'Zero borrowed debt. Completely debt-free.',
                textAlign: TextAlign.center,
                style: FinanceTypography.body(fontSize: 12.5, color: c.textSecondary),
              ),
            )
          else
            FinanceResponsiveGrid(
              children: visibleLoans
                  .map(
                    (loan) => _LoanCard(
                      loan: loan,
                      currency: currency,
                      onEdit: widget.onEditLoan != null
                          ? () => widget.onEditLoan!(loan)
                          : null,
                      onRepay: () => _handleRepay(loan),
                      onDelete: () => _confirmDelete(loan),
                    ),
                  )
                  .toList(),
            ),
        ],
      ],
    );
  }

  void _handleRepay(LoanModel loan) {
    if (widget.onOpenRepayModal != null) {
      widget.onOpenRepayModal!(loan);
      return;
    }
    _showFallbackRepaySheet(loan);
  }

  Future<void> _showFallbackRepaySheet(LoanModel loan) async {
    final amountCtrl = TextEditingController(
      text: loan.remainingAmount % 1 == 0
          ? loan.remainingAmount.toStringAsFixed(0)
          : loan.remainingAmount.toStringAsFixed(2),
    );
    bool logToLedger = true;
    bool submitting = false;

    await FinanceModalSheet.show(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final c = FinanceColors.of(context);
          final currency = ref.read(financeCurrencyProvider);
          return FinanceModalSheet(
            title: 'Record Repayment · ${loan.personName}',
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
                    label: submitting ? 'Saving...' : 'Save Repayment',
                    variant: 'primary',
                    loading: submitting,
                    onPressed: () async {
                      final amt = double.tryParse(amountCtrl.text.trim());
                      if (amt == null || amt <= 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Enter a valid repayment amount')),
                        );
                        return;
                      }
                      setModalState(() => submitting = true);
                      try {
                        await ref.read(loansProvider.notifier).repayLoan(
                              loan.id,
                              repaymentAmount: amt,
                              logToLedger: logToLedger,
                            );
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
                const FieldLabel('Repayment Amount'),
                TextField(
                  controller: amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: FinanceTypography.mono(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                  decoration: InputDecoration(
                    prefixText: '${financeCurrencySymbol(currency)} ',
                    helperText:
                        'Remaining: ${formatFinanceCurrency(loan.remainingAmount, currency)}',
                  ),
                ),
                const SizedBox(height: 12),
                AstryxInsetSurface(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Log repayment in main ledger',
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
  }

  Future<void> _confirmDelete(LoanModel loan) async {
    final c = FinanceColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.bgFull,
        title: Text(
          'Delete Loan Record',
          style: FinanceTypography.display(fontSize: 17, color: c.textPrimary),
        ),
        content: Text(
          'Delete loan record for "${loan.personName}"?',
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
        await ref.read(loansProvider.notifier).deleteLoan(loan.id);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete loan: $e')),
          );
        }
      }
    }
  }
}

class _LoanSummaryCell extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _LoanSummaryCell({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FinanceTypography.body(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: c.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            FlipCounter(
              value: value,
              style: FinanceTypography.mono(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoanCard extends StatelessWidget {
  final LoanModel loan;
  final String currency;
  final VoidCallback? onEdit;
  final VoidCallback onRepay;
  final VoidCallback onDelete;

  const _LoanCard({
    required this.loan,
    required this.currency,
    this.onEdit,
    required this.onRepay,
    required this.onDelete,
  });

  String _getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final bool isSettled = loan.status == 'settled';
    final bool isOverdue = loan.status == 'overdue';
    final bool isGiven = loan.type == 'given';
    final double progress = loan.progressPercent.clamp(0.0, 100.0);
    final String pctStr = progress % 1 == 0
        ? progress.toStringAsFixed(0)
        : progress.toStringAsFixed(1);

    final Color dirColor = isGiven ? c.emerald : c.rose;
    final Color dirBg = isGiven ? c.emeraldSoft : c.roseSoft;

    final Color statusColor =
        isSettled ? c.emerald : (isOverdue ? c.rose : c.textSecondary);
    final Color statusBg =
        isSettled ? c.emeraldSoft : (isOverdue ? c.roseSoft : c.bgSecondary);

    return Opacity(
      opacity: isSettled ? 0.80 : 1.0,
      child: FinanceGlassCard(
        borderRadius: 16,
        padding: const EdgeInsets.all(16),
        borderColor: isOverdue ? c.rose.withValues(alpha: 0.40) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: dirBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: dirColor.withValues(alpha: 0.25)),
                  ),
                  child: Center(
                    child: Text(
                      _getInitials(loan.personName),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: dirColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            loan.personName,
                            style: FinanceTypography.display(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: dirBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isGiven
                                      ? LucideIcons.arrowDownLeft
                                      : LucideIcons.arrowUpRight,
                                  size: 11,
                                  color: dirColor,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  isGiven ? 'Lent' : 'Borrowed',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: dirColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusBg,
                              borderRadius: BorderRadius.circular(999),
                              border: (!isSettled && !isOverdue)
                                  ? Border.all(color: c.separator)
                                  : null,
                            ),
                            child: Text(
                              isSettled
                                  ? 'Settled'
                                  : (isOverdue ? 'Overdue' : 'Active'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if ((loan.contactInfo != null && loan.contactInfo!.isNotEmpty) ||
                          (loan.dueDate != null && loan.dueDate!.isNotEmpty)) ...[
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            if (loan.contactInfo != null &&
                                loan.contactInfo!.isNotEmpty)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.phone,
                                    size: 12,
                                    color: c.textTertiary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    loan.contactInfo!,
                                    style: FinanceTypography.body(
                                      fontSize: 12,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            if (loan.dueDate != null && loan.dueDate!.isNotEmpty)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.calendar,
                                    size: 12,
                                    color: c.textTertiary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Due ${loan.dueDate!}',
                                    style: FinanceTypography.mono(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ],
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
                          width: 30,
                          height: 30,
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
                        width: 30,
                        height: 30,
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

            // Notes
            if (loan.notes != null && loan.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              AstryxInsetSurface(
                borderRadius: 12,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    loan.notes!,
                    style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 12),
            Divider(height: 1, color: c.separator),
            const SizedBox(height: 10),

            // Remaining / Total / Repaid
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Remaining',
                      style: FinanceTypography.body(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: c.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatFinanceCurrency(loan.remainingAmount, currency),
                      style: FinanceTypography.mono(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: isSettled
                            ? c.textSecondary
                            : (isGiven ? c.emerald : c.rose),
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Total ${formatFinanceCurrency(loan.principalAmount, currency)}',
                      style: FinanceTypography.body(
                        fontSize: 12,
                        color: c.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Repaid ${formatFinanceCurrency(loan.paidAmount, currency)} ($pctStr%)',
                      style: FinanceTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: c.textTertiary,
                      ),
                    ),
                  ],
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
                      gradient: FinanceCategoryUtils.dynamicGradient(
                        (isSettled || isGiven) ? c.emerald : c.rose,
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ),
            ),

            if (!isSettled) ...[
              const SizedBox(height: 12),
              TdPressable(
                onTap: onRepay,
                child: Container(
                  height: 38,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.handCoins, size: 15, color: c.accent),
                      const SizedBox(width: 8),
                      Text(
                        'Record Repayment',
                        style: FinanceTypography.body(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
