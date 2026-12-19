import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/bill.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../utils/finance_custom_meta.dart';
import '../widgets/finance_responsive_grid.dart';
import '../widgets/finance_ui_primitives.dart';

/// 1-to-1 port of Web `BillsList.tsx` for mobile Finance.
class FinanceBillsTab extends ConsumerStatefulWidget {
  final VoidCallback? onAddBill;
  final ValueChanged<BillModel>? onEditBill;

  const FinanceBillsTab({
    super.key,
    this.onAddBill,
    this.onEditBill,
  });

  @override
  ConsumerState<FinanceBillsTab> createState() => _FinanceBillsTabState();
}

class _FinanceBillsTabState extends ConsumerState<FinanceBillsTab> {
  String _categoryFilter = 'all';
  String? _expandedBillId;
  bool _isMutating = false;

  BillExtendedMeta _resolveMeta(BillModel bill) {
    final byId = FinanceCustomMetaStore.getBillExtendedMeta(bill.id);
    if (byId.startedAt != null ||
        byId.accountName != null ||
        byId.monthlyPayments.isNotEmpty ||
        byId.discountAmount != null ||
        byId.baseAmount != null) {
      return byId;
    }
    return FinanceCustomMetaStore.getBillExtendedMeta(bill.name);
  }

  String _formatMonthLabel(String monthKey) {
    final parts = monthKey.split('-');
    if (parts.length == 2) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (y != null && m != null && m >= 1 && m <= 12) {
        return DateFormat('MMM yyyy').format(DateTime(y, m, 1));
      }
    }
    return monthKey;
  }

  Future<void> _recordPaymentInMeta(
    BillModel bill,
    BillMonthlyPayment payment,
  ) async {
    final existing = _resolveMeta(bill);
    final updated = BillExtendedMeta(
      accountId: existing.accountId,
      accountName: existing.accountName,
      accountColor: existing.accountColor,
      reminderDays: existing.reminderDays,
      notes: existing.notes,
      startedAt: existing.startedAt ??
          (bill.createdAt != null && bill.createdAt!.length >= 10
              ? bill.createdAt!.substring(0, 10)
              : payment.paidDate),
      durationMonths: existing.durationMonths,
      baseAmount: existing.baseAmount,
      discountAmount: existing.discountAmount,
      priceHistory: existing.priceHistory,
      monthlyPayments: [payment, ...existing.monthlyPayments],
    );
    await FinanceCustomMetaStore.saveBillExtendedMeta(bill.id, updated);
    await FinanceCustomMetaStore.saveBillExtendedMeta(bill.name, updated);
    ref.read(financeMetaVersionProvider.notifier).state++;
  }

  Future<void> _handlePay(BillModel bill, String currency) async {
    final c = FinanceColors.of(context);
    final meta = _resolveMeta(bill);
    final discount = meta.discountAmount ?? 0.0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.bgFull,
        title: Text(
          'Mark Bill Paid',
          style: FinanceTypography.display(fontSize: 17, color: c.textPrimary),
        ),
        content: Text(
          'Mark "${bill.name}" as paid? This will log a ${formatFinanceCurrency(bill.amount, currency)} expense in your ledger and record this month\'s payment.',
          style: FinanceTypography.body(fontSize: 14, color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Mark Paid',
              style: TextStyle(color: c.emerald, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isMutating = true);
    try {
      await ref.read(billsProvider.notifier).payBill(bill.id, amount: bill.amount);
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final mk = today.substring(0, 7);
      await _recordPaymentInMeta(
        bill,
        BillMonthlyPayment(
          id: 'mp_${DateTime.now().millisecondsSinceEpoch}',
          monthKey: mk,
          monthLabel: _formatMonthLabel(mk),
          paidDate: today,
          amountPaid: bill.amount,
          discountApplied: discount,
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Bill payment logged · ${bill.name} (${_formatMonthLabel(mk)})'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pay bill: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _openMonthLogger(BillModel bill, String currency) async {
    final meta = _resolveMeta(bill);
    final now = DateTime.now();
    String selectedMonthKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final amountCtrl = TextEditingController(
      text: bill.amount % 1 == 0
          ? bill.amount.toStringAsFixed(0)
          : bill.amount.toStringAsFixed(2),
    );
    final discountCtrl = TextEditingController(
      text: ((meta.discountAmount ?? 0.0) % 1 == 0)
          ? (meta.discountAmount ?? 0.0).toStringAsFixed(0)
          : (meta.discountAmount ?? 0.0).toStringAsFixed(2),
    );
    final noteCtrl = TextEditingController();
    bool saving = false;

    final monthChoices = List.generate(12, (i) {
      final d = DateTime(now.year, now.month - 6 + i, 1);
      return '${d.year}-${d.month.toString().padLeft(2, '0')}';
    });

    await FinanceModalSheet.show(
      context,
      isDismissible: !saving,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final c = FinanceColors.of(context);
          return FinanceModalSheet(
            title: 'Log Payment · ${bill.name}',
            footer: Row(
              children: [
                Expanded(
                  child: BoardButton(
                    label: 'Cancel',
                    variant: 'secondary',
                    onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BoardButton(
                    label: saving ? 'Saving...' : 'Save Month Payment',
                    variant: 'primary',
                    loading: saving,
                    onPressed: () async {
                      final paidNum = double.tryParse(amountCtrl.text.trim());
                      final discNum = math.max(
                        0.0,
                        double.tryParse(discountCtrl.text.trim()) ?? 0.0,
                      );
                      if (paidNum == null || paidNum <= 0) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Enter a valid amount paid')),
                        );
                        return;
                      }
                      setModalState(() => saving = true);
                      try {
                        final todayStr = DateTime.now().toIso8601String().substring(0, 10);
                        final noteTrimmed = noteCtrl.text.trim();
                        await ref.read(billsProvider.notifier).payBill(
                              bill.id,
                              amount: paidNum,
                              date: todayStr,
                              note:
                                  '${_formatMonthLabel(selectedMonthKey)}${noteTrimmed.isNotEmpty ? ' · $noteTrimmed' : ''}',
                            );
                        await _recordPaymentInMeta(
                          bill,
                          BillMonthlyPayment(
                            id: 'mp_${DateTime.now().millisecondsSinceEpoch}',
                            monthKey: selectedMonthKey,
                            monthLabel: _formatMonthLabel(selectedMonthKey),
                            paidDate: '$selectedMonthKey-01',
                            amountPaid: paidNum,
                            discountApplied: discNum,
                            note: noteTrimmed.isNotEmpty ? noteTrimmed : null,
                          ),
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Monthly payment recorded · ${bill.name} (${_formatMonthLabel(selectedMonthKey)})',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setModalState(() => saving = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Failed to log monthly payment: $e')),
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
                const FieldLabel('Billing Month'),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: c.bgTertiary,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: monthChoices.contains(selectedMonthKey)
                          ? selectedMonthKey
                          : monthChoices.first,
                      isExpanded: true,
                      dropdownColor: c.bgFull,
                      style: FinanceTypography.mono(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                      items: monthChoices
                          .map(
                            (mk) => DropdownMenuItem(
                              value: mk,
                              child: Text('${_formatMonthLabel(mk)} ($mk)'),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setModalState(() => selectedMonthKey = val);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Amount Paid'),
                          TextField(
                            controller: amountCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                            style: FinanceTypography.mono(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                            decoration: InputDecoration(
                              prefixText: '${financeCurrencySymbol(currency)} ',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Discount Applied'),
                          TextField(
                            controller: discountCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(decimal: true),
                            style: FinanceTypography.mono(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: c.textPrimary,
                            ),
                            decoration: InputDecoration(
                              prefixText: '${financeCurrencySymbol(currency)} ',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const FieldLabel('Note (optional)'),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Promo code / bundle discount',
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    amountCtrl.dispose();
    discountCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _confirmDelete(BillModel bill) async {
    final c = FinanceColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.bgFull,
        title: Text(
          'Delete Bill',
          style: FinanceTypography.display(fontSize: 17, color: c.textPrimary),
        ),
        content: Text(
          'Delete bill/deal reminder for "${bill.name}"?',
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
        await ref.read(billsProvider.notifier).deleteBill(bill.id);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete bill: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final currency = ref.watch(financeCurrencyProvider);
    ref.watch(financeMetaVersionProvider);
    final billsAsync = ref.watch(billsProvider);
    final data = billsAsync.valueOrNull;
    final bills = data?.bills ?? const <BillModel>[];
    final summary = data?.summary;
    final isLoading = billsAsync.isLoading && data == null;
    final overdueCount = summary?.overdueCount ?? 0;

    final billCategories = <String>{
      for (final b in bills)
        if (b.category.trim().isNotEmpty) b.category,
    }.toList();

    final visibleBills = _categoryFilter == 'all'
        ? bills
        : bills.where((b) => b.category == _categoryFilter).toList();

    double totalPaidAllTime = 0.0;
    for (final bill in bills) {
      final meta = _resolveMeta(bill);
      if (meta.monthlyPayments.isNotEmpty) {
        totalPaidAllTime += meta.monthlyPayments.fold<double>(
          0.0,
          (s, p) => s + p.amountPaid,
        );
      } else if (bill.status == 'paid') {
        totalPaidAllTime += bill.amount;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── 3-Col Cycle Burn | Unpaid Due | Overall Paid SpotlightCard ──
        SpotlightCard(
          spotlightColor: c.rose.withValues(alpha: 0.12),
          borderRadius: 24,
          tintGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              c.rose.withValues(alpha: 0.04),
              Colors.transparent,
              c.emerald.withValues(alpha: 0.03),
            ],
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                _BillSummaryCell(
                  label: 'Cycle Burn',
                  value: formatFinanceCurrency(summary?.totalAmount ?? 0.0, currency),
                  color: c.rose,
                ),
                VerticalDivider(width: 1, color: c.separator),
                _BillSummaryCell(
                  label: 'Unpaid Due',
                  value: formatFinanceCurrency(summary?.unpaidAmount ?? 0.0, currency),
                  color: c.amber,
                ),
                VerticalDivider(width: 1, color: c.separator),
                _BillSummaryCell(
                  label: 'Overall Paid',
                  value: formatFinanceCurrency(totalPaidAllTime, currency),
                  color: c.emerald,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // ── Category Filter Pills ──
        if (billCategories.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterPill(
                  label: 'All (${bills.length})',
                  selected: _categoryFilter == 'all',
                  onTap: () => setState(() => _categoryFilter = 'all'),
                ),
                ...billCategories.map(
                  (cat) => Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: _FilterPill(
                      label: cat,
                      icon: LucideIcons.tag,
                      selected: _categoryFilter == cat,
                      onTap: () => setState(() => _categoryFilter = cat),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // ── Overdue Warning Banner ──
        if (overdueCount > 0) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: c.roseSoft,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.rose.withValues(alpha: 0.32)),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.alertCircle, size: 18, color: c.rose),
                const SizedBox(width: 10),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: FinanceTypography.body(fontSize: 12.5, color: c.rose),
                      children: [
                        const TextSpan(text: 'You have '),
                        TextSpan(
                          text: '$overdueCount overdue',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text:
                              ' ${overdueCount == 1 ? 'bill' : 'bills'}. Mark ${overdueCount == 1 ? 'it' : 'them'} paid promptly to keep your ledger current.',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // ── Bills List ──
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
                        width: 140,
                        height: 14,
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: 110,
                        height: 24,
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        else if (visibleBills.isEmpty)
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
                  child: Icon(LucideIcons.repeat, size: 18, color: c.rose),
                ),
                const SizedBox(height: 10),
                Text(
                  'No active bills or deals',
                  style: FinanceTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap + below to add recurring utilities, internet, or subscription deals with discounts & duration.',
                  textAlign: TextAlign.center,
                  style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                ),
                if (widget.onAddBill != null) ...[
                  const SizedBox(height: 14),
                  BoardButton(
                    label: 'Add Bill',
                    variant: 'secondary',
                    height: 36,
                    leadingIcon: LucideIcons.plus,
                    onPressed: widget.onAddBill,
                  ),
                ],
              ],
            ),
          )
        else
          FinanceResponsiveGrid(
            children: visibleBills.map((bill) {
              final meta = _resolveMeta(bill);
              return _BillCard(
                bill: bill,
                meta: meta,
                currency: currency,
                isExpanded: _expandedBillId == bill.id,
                isMutating: _isMutating,
                onToggleExpand: () => setState(() {
                  _expandedBillId = _expandedBillId == bill.id ? null : bill.id;
                }),
                onEdit: widget.onEditBill != null ? () => widget.onEditBill!(bill) : null,
                onDelete: () => _confirmDelete(bill),
                onLogMonth: () => _openMonthLogger(bill, currency),
                onMarkPaid: () => _handlePay(bill, currency),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class _BillSummaryCell extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _BillSummaryCell({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FinanceTypography.body(
                fontSize: 11,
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

class _FilterPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return TdPressable(
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? c.accent : c.bgPrimary,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? c.accent : c.borderButton,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 12,
                color: selected ? Colors.white : c.textSecondary,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillCard extends StatelessWidget {
  final BillModel bill;
  final BillExtendedMeta meta;
  final String currency;
  final bool isExpanded;
  final bool isMutating;
  final VoidCallback onToggleExpand;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;
  final VoidCallback onLogMonth;
  final VoidCallback onMarkPaid;

  const _BillCard({
    required this.bill,
    required this.meta,
    required this.currency,
    required this.isExpanded,
    required this.isMutating,
    required this.onToggleExpand,
    this.onEdit,
    required this.onDelete,
    required this.onLogMonth,
    required this.onMarkPaid,
  });

  String _getCountdownText() {
    if (bill.status == 'paid') return 'Paid for current cycle';
    if (bill.isOverdue) {
      final days = bill.daysRemaining.abs();
      return '$days ${days == 1 ? 'day' : 'days'} overdue';
    }
    if (bill.daysRemaining == 0) return 'Due today';
    if (bill.daysRemaining == 1) return 'Due tomorrow';
    return 'In ${bill.daysRemaining} days';
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final bool isPaid = bill.status == 'paid';
    final bool isOverdue = bill.isOverdue || bill.status == 'overdue';

    late final String badgeLabel;
    late final Color badgeColor;
    late final Color badgeBg;
    late final IconData badgeIcon;
    if (isPaid) {
      badgeLabel = 'Paid';
      badgeColor = c.emerald;
      badgeBg = c.emeraldSoft;
      badgeIcon = LucideIcons.checkCircle2;
    } else if (isOverdue) {
      badgeLabel = 'Overdue';
      badgeColor = c.rose;
      badgeBg = c.roseSoft;
      badgeIcon = LucideIcons.alertCircle;
    } else if (bill.daysRemaining <= 3) {
      badgeLabel = 'Due soon';
      badgeColor = c.amber;
      badgeBg = c.amberSoft;
      badgeIcon = LucideIcons.clock;
    } else {
      badgeLabel = '${bill.daysRemaining}d left';
      badgeColor = c.textSecondary;
      badgeBg = c.bgSecondary;
      badgeIcon = LucideIcons.clock;
    }

    final double discount = meta.discountAmount ?? 0.0;
    final double basePrice = meta.baseAmount ?? (bill.amount + discount);
    final int durationMonths = meta.durationMonths ?? 12;
    final String startedAt = meta.startedAt ??
        (bill.createdAt != null && bill.createdAt!.length >= 10
            ? bill.createdAt!.substring(0, 10)
            : bill.dueDate);
    final monthlyPayments = meta.monthlyPayments;
    final int paidMonthsCount =
        monthlyPayments.isNotEmpty ? monthlyPayments.length : (isPaid ? 1 : 0);
    final int remainingMonths = math.max(0, durationMonths - paidMonthsCount);
    final double overallPaid = monthlyPayments.isNotEmpty
        ? monthlyPayments.fold<double>(0.0, (s, p) => s + p.amountPaid)
        : (isPaid ? bill.amount : 0.0);
    final double projectedTotal = bill.amount * durationMonths;
    final int monthProgress =
        ((paidMonthsCount / math.max(1, durationMonths)) * 100).round().clamp(0, 100);
    final priceHistory = meta.priceHistory;
    final double priceDelta = priceHistory.length >= 2
        ? priceHistory.last.price - priceHistory.first.price
        : 0.0;

    final String recPeriod = bill.recurrencePeriod.isNotEmpty
        ? '${bill.recurrencePeriod[0].toUpperCase()}${bill.recurrencePeriod.substring(1)}'
        : 'Monthly';

    return FinanceGlassCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      borderColor: isOverdue ? c.rose.withValues(alpha: 0.45) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Card Top
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                          bill.name,
                          style: FinanceTypography.display(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        if (bill.autoPay == 1)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentSoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(LucideIcons.zap, size: 10, color: c.accent),
                                const SizedBox(width: 3),
                                Text(
                                  'Auto-Pay',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: c.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          bill.category,
                          style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                        ),
                        Text('·', style: TextStyle(color: c.textTertiary)),
                        Text(
                          recPeriod,
                          style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                        ),
                        if (meta.accountName != null && meta.accountName!.isNotEmpty) ...[
                          Text('·', style: TextStyle(color: c.textTertiary)),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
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
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: FinanceCategoryUtils.parseColor(
                                      meta.accountColor ?? '#EC4899',
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 110),
                                  child: Text(
                                    meta.accountName!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(999),
                      border: (!isPaid && !isOverdue && bill.daysRemaining > 3)
                          ? Border.all(color: c.separator)
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(badgeIcon, size: 12, color: badgeColor),
                        const SizedBox(width: 4),
                        Text(
                          badgeLabel,
                          style: FinanceTypography.mono(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: badgeColor,
                          ),
                        ),
                      ],
                    ),
                  ),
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
          const SizedBox(height: 12),
          Divider(height: 1, color: c.separator),
          const SizedBox(height: 10),

          // Amount, Discount & Due Date
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          formatFinanceCurrency(bill.amount, currency),
                          style: FinanceTypography.mono(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                        if (discount > 0)
                          Text(
                            formatFinanceCurrency(basePrice, currency),
                            style: FinanceTypography.mono(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: c.textTertiary,
                            ).copyWith(decoration: TextDecoration.lineThrough),
                          ),
                      ],
                    ),
                    if (discount > 0 || priceDelta != 0) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (discount > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.emeraldSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Discount -${formatFinanceCurrency(discount, currency)}',
                                style: FinanceTypography.mono(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: c.emerald,
                                ),
                              ),
                            ),
                          if (priceDelta != 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: priceDelta > 0 ? c.roseSoft : c.emeraldSoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    priceDelta > 0
                                        ? LucideIcons.trendingUp
                                        : LucideIcons.trendingDown,
                                    size: 11,
                                    color: priceDelta > 0 ? c.rose : c.emerald,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '${priceDelta > 0 ? '+' : '-'}${formatFinanceCurrency(priceDelta.abs(), currency)} change',
                                    style: FinanceTypography.mono(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: priceDelta > 0 ? c.rose : c.emerald,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.calendar, size: 12, color: c.textTertiary),
                      const SizedBox(width: 4),
                      Text(
                        bill.dueDate,
                        style: FinanceTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _getCountdownText(),
                    style: FinanceTypography.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: isOverdue
                          ? c.rose
                          : (isPaid
                              ? c.emerald
                              : (bill.daysRemaining <= 3 ? c.amber : c.textTertiary)),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Deal Timeline Box
          AstryxInsetSurface(
            borderRadius: 12,
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Started $startedAt',
                      style: FinanceTypography.body(fontSize: 11, color: c.textSecondary),
                    ),
                    Text(
                      '$paidMonthsCount/${durationMonths}m (${remainingMonths}m left)',
                      style: FinanceTypography.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 6,
                    width: double.infinity,
                    color: c.bgTertiary,
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: monthProgress / 100.0,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: FinanceCategoryUtils.dynamicGradient(c.rose),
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
                      'Paid: ${formatFinanceCurrency(overallPaid, currency)}',
                      style: FinanceTypography.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: c.textSecondary,
                      ),
                    ),
                    Text(
                      'Plan total: ${formatFinanceCurrency(projectedTotal, currency)}',
                      style: FinanceTypography.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Expandable Month Payments + Log Month
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TdPressable(
                onTap: onToggleExpand,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isExpanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                      size: 14,
                      color: c.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Month Payments (${monthlyPayments.length})',
                      style: FinanceTypography.body(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              TdPressable(
                onTap: onLogMonth,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.separator),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.plus, size: 12, color: c.textPrimary),
                      const SizedBox(width: 4),
                      Text(
                        'Log Month',
                        style: FinanceTypography.body(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          TdSectionCollapse(
            expanded: isExpanded,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: monthlyPayments.isEmpty
                  ? Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.separator),
                      ),
                      child: Text(
                        'No monthly payments logged yet.',
                        textAlign: TextAlign.center,
                        style: FinanceTypography.body(
                          fontSize: 11,
                          color: c.textTertiary,
                        ),
                      ),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 144),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: monthlyPayments.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (context, idx) {
                          final mp = monthlyPayments[idx];
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: c.bgSecondary,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: c.separator),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: RichText(
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    text: TextSpan(
                                      style: FinanceTypography.body(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: c.textPrimary,
                                      ),
                                      children: [
                                        TextSpan(text: mp.monthLabel),
                                        if (mp.note != null && mp.note!.isNotEmpty)
                                          TextSpan(
                                            text: ' · ${mp.note}',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w400,
                                              color: c.textTertiary,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  formatFinanceCurrency(mp.amountPaid, currency),
                                  style: FinanceTypography.mono(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                                if (mp.discountApplied != null &&
                                    mp.discountApplied! > 0) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    '(-${formatFinanceCurrency(mp.discountApplied!, currency)})',
                                    style: FinanceTypography.mono(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: c.emerald,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ),

          const SizedBox(height: 12),
          Divider(height: 1, color: c.separator),
          const SizedBox(height: 10),

          // Footer 1-Tap Action
          if (isPaid)
            Container(
              height: 38,
              width: double.infinity,
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.separator),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(LucideIcons.checkCircle2, size: 14, color: c.emerald),
                  const SizedBox(width: 6),
                  Text(
                    'Expense logged in ledger',
                    style: FinanceTypography.body(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: c.emerald,
                    ),
                  ),
                ],
              ),
            )
          else
            TdPressable(
              onTap: isMutating ? null : onMarkPaid,
              child: Opacity(
                opacity: isMutating ? 0.6 : 1.0,
                child: Container(
                  height: 38,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(LucideIcons.checkCircle2, size: 16, color: Colors.white),
                      SizedBox(width: 6),
                      Text(
                        'Mark Paid',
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
            ),
        ],
      ),
    );
  }
}
