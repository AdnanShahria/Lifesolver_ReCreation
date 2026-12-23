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

part 'bills/bill_widgets.dart';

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

