import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/budget.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../widgets/finance_ui_primitives.dart';

/// 1-to-1 port of Web `BudgetsPanel.tsx` for mobile Finance.
class FinanceBudgetsTab extends ConsumerWidget {
  final VoidCallback? onAddBudget;
  final ValueChanged<BudgetModel>? onEditBudget;

  const FinanceBudgetsTab({
    super.key,
    this.onAddBudget,
    this.onEditBudget,
  });

  /// Opens the Budget Settings bottom sheet (triggered from FinanceActionDock or header).
  static Future<void> showSettingsSheet(
    BuildContext context,
    WidgetRef ref,
    VoidCallback onNewBudget,
  ) {
    return FinanceModalSheet.show(
      context,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final c = FinanceColors.of(context);
          final settings = ref.watch(budgetSettingsProvider);
          final notifier = ref.read(budgetSettingsProvider.notifier);

          return FinanceModalSheet(
            title: 'Budget Settings',
            footer: Row(
              children: [
                Expanded(
                  child: BoardButton(
                    label: 'New Budget',
                    variant: 'secondary',
                    leadingIcon: LucideIcons.plus,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      onNewBudget();
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: BoardButton(
                    label: 'Done',
                    variant: 'primary',
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Configure budget warning thresholds and notifications.',
                  style: FinanceTypography.body(
                    fontSize: 13,
                    color: c.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Warning threshold',
                  style: FinanceTypography.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Highlight categories when spending crosses this percentage.',
                  style: FinanceTypography.body(
                    fontSize: 12,
                    color: c.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                BoardSegmentedControl<int>(
                  value: settings.warnThreshold,
                  items: const [
                    (value: 75, label: '75%', icon: null, activeColor: null),
                    (value: 80, label: '80%', icon: null, activeColor: null),
                    (value: 85, label: '85%', icon: null, activeColor: null),
                    (value: 90, label: '90%', icon: null, activeColor: null),
                  ],
                  onChanged: notifier.setWarnThreshold,
                ),
                const SizedBox(height: 16),
                AstryxInsetSurface(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Budget warnings',
                              style: FinanceTypography.body(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Show Near limit & Over badges on budget cards',
                              style: FinanceTypography.body(
                                fontSize: 12,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Switch.adaptive(
                        value: settings.alertsEnabled,
                        activeTrackColor: c.accent,
                        onChanged: notifier.setAlertsEnabled,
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
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final currency = ref.watch(financeCurrencyProvider);
    final settings = ref.watch(budgetSettingsProvider);
    final budgetsAsync = ref.watch(budgetsProvider);
    final ledgerSummary = ref.watch(ledgerProvider).valueOrNull?.summary;
    final budgetsData = budgetsAsync.valueOrNull;
    final budgets = budgetsData?.budgets ?? const <BudgetModel>[];
    final monthlyBudget = budgetsData?.monthlyBudget;
    final overview = budgetsData?.overview;
    final isLoading = budgetsAsync.isLoading && budgetsData == null;

    final double categoryAllocated = budgets
        .where((b) => !b.isOverallPeriod)
        .fold<double>(0.0, (sum, b) => sum + b.targetAmount);
    final double totalTarget = monthlyBudget != null
        ? monthlyBudget.targetAmount
        : ((overview != null && overview.totalTarget > 0)
            ? overview.totalTarget
            : categoryAllocated);
    final double rawMonthlyExpenses = math.max(
      overview?.totalMonthlyExpenses ?? 0.0,
      ledgerSummary?.monthlyExpense ?? 0.0,
    );
    final double totalSpent = monthlyBudget != null
        ? rawMonthlyExpenses
        : math.max(overview?.totalSpent ?? 0.0, rawMonthlyExpenses);
    final double balanceRemaining = math.max(0.0, totalTarget - totalSpent);
    final double overSpent = math.max(0.0, totalSpent - totalTarget);
    final double rawPct =
        totalTarget > 0 ? (balanceRemaining / totalTarget) * 100.0 : 0.0;
    final double progressPct = rawPct.clamp(0.0, 100.0);
    final int warnBuffer = 100 - settings.warnThreshold;

    final bool hasTarget = totalTarget > 0;
    final Color ringColor = !hasTarget
        ? c.textTertiary
        : overSpent > 0
            ? c.rose
            : rawPct > 40
                ? c.emerald
                : (rawPct > warnBuffer ? c.amber : c.rose);
    final String allowanceLabel = !hasTarget
        ? 'Not set'
        : overSpent > 0
            ? 'Exceeded'
            : rawPct > 40
                ? 'Safe'
                : (rawPct > warnBuffer ? 'Near limit' : 'Low buffer');
    final Color allowanceBg = !hasTarget
        ? c.bgTertiary
        : overSpent > 0
            ? c.roseSoft
            : rawPct > 40
                ? c.emeraldSoft
                : (rawPct > warnBuffer ? c.amberSoft : c.roseSoft);

    final String currentMonthLabel = DateFormat('MMM yyyy').format(DateTime.now());
    final double allocationRatio = (monthlyBudget != null && monthlyBudget.targetAmount > 0)
        ? (categoryAllocated / monthlyBudget.targetAmount).clamp(0.0, 1.0)
        : 0.0;
    final double unallocated = monthlyBudget != null
        ? (monthlyBudget.targetAmount - categoryAllocated)
        : 0.0;

    final masterBudgetCard = SpotlightCard(
          spotlightColor: c.amber.withValues(alpha: 0.14),
          borderRadius: 24,
          padding: const EdgeInsets.all(16),
          tintGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              c.amber.withValues(alpha: 0.05),
              Colors.transparent,
              c.emerald.withValues(alpha: 0.04),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header row: Monthly Budget + Month Badge + Set/Edit CTA
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          'Monthly Budget',
                          style: FinanceTypography.display(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: c.bgTertiary,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: c.separator),
                          ),
                          child: Text(
                            currentMonthLabel,
                            style: FinanceTypography.mono(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TdPressable(
                    onTap: () => _showMonthlyBudgetSheet(
                      context,
                      ref,
                      existing: monthlyBudget,
                      currency: currency,
                    ),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: monthlyBudget != null ? c.bgTertiary : c.amberSoft,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: monthlyBudget != null
                              ? c.borderButton
                              : c.amber.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            monthlyBudget != null ? LucideIcons.pencil : LucideIcons.plus,
                            size: 12,
                            color: monthlyBudget != null ? c.textPrimary : c.amber,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            monthlyBudget != null ? 'Edit' : 'Set Budget',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: monthlyBudget != null ? c.textPrimary : c.amber,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  SizedBox(
                    width: 112,
                    height: 112,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: progressPct / 100.0),
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.easeOutCubic,
                          builder: (context, animVal, _) {
                            return CustomPaint(
                              size: const Size(112, 112),
                              painter: _BudgetBalanceRingPainter(
                                progress: animVal,
                                ringColor: ringColor,
                                trackColor: c.bgTertiary,
                              ),
                            );
                          },
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FlipCounter(
                                value: '${rawPct.toStringAsFixed(1)}%',
                                style: FinanceTypography.mono(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: allowanceBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  allowanceLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: ringColor,
                                    height: 1.1,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _OverviewMetricRow(
                          leading: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.target, size: 14, color: c.accent),
                              const SizedBox(width: 6),
                              Text(
                                'Budget',
                                style: FinanceTypography.body(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          value: formatFinanceCurrency(totalTarget, currency),
                          valueColor: c.textPrimary,
                        ),
                        Divider(height: 16, color: c.separator),
                        _OverviewMetricRow(
                          leading: Text(
                            'Expenses',
                            style: FinanceTypography.body(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: c.textSecondary,
                            ),
                          ),
                          value: formatFinanceCurrency(totalSpent, currency),
                          valueColor: c.rose,
                        ),
                        Divider(height: 16, color: c.separator),
                        _OverviewMetricRow(
                          leading: Text(
                            overSpent > 0 ? 'Over by' : 'Remaining',
                            style: FinanceTypography.body(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: c.textSecondary,
                            ),
                          ),
                          value: formatFinanceCurrency(
                            overSpent > 0 ? overSpent : balanceRemaining,
                            currency,
                          ),
                          valueColor: overSpent > 0 ? c.rose : c.emerald,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (monthlyBudget != null) ...[
                const SizedBox(height: 14),
                Divider(height: 1, color: c.separator),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Allocated to categories: ${formatFinanceCurrency(categoryAllocated, currency)} / ${formatFinanceCurrency(monthlyBudget.targetAmount, currency)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FinanceTypography.mono(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      unallocated >= 0
                          ? '${formatFinanceCurrency(unallocated, currency)} free'
                          : '+${formatFinanceCurrency(unallocated.abs(), currency)} over',
                      style: FinanceTypography.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: unallocated < 0 ? c.amber : c.emerald,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 5,
                    width: double.infinity,
                    color: c.bgTertiary,
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: allocationRatio,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: FinanceCategoryUtils.dynamicGradient(
                            unallocated < 0 ? c.amber : c.accent,
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );

    final activeBudgetsSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Active Budgets ──
        if (isLoading)
          FinanceGlassCard(
            borderRadius: 24,
            padding: const EdgeInsets.all(28),
            child: Center(
              child: Text(
                'Loading budgets...',
                style: FinanceTypography.body(fontSize: 13, color: c.textSecondary),
              ),
            ),
          )
        else if (budgets.isEmpty)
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
                  child: Icon(LucideIcons.pieChart, size: 18, color: c.amber),
                ),
                const SizedBox(height: 10),
                Text(
                  'No budgets yet',
                  style: FinanceTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Tap + below to add a monthly, weekly, or category budget.',
                  textAlign: TextAlign.center,
                  style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                ),
                if (onAddBudget != null) ...[
                  const SizedBox(height: 14),
                  BoardButton(
                    label: 'New Budget',
                    variant: 'secondary',
                    height: 36,
                    leadingIcon: LucideIcons.plus,
                    onPressed: onAddBudget,
                  ),
                ],
              ],
            ),
          )
        else ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Active Budgets',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FinanceTypography.display(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: c.textPrimary,
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: c.bgPrimary,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: c.separator),
                      ),
                      child: Text(
                        '${budgets.length} ${budgets.length == 1 ? 'budget' : 'budgets'}',
                        style: FinanceTypography.mono(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                    if (onAddBudget != null) ...[
                      const SizedBox(width: 6),
                      TdPressable(
                        onTap: onAddBudget,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                          decoration: BoxDecoration(
                            color: c.amberSoft,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: c.amber.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.plus, size: 11, color: c.amber),
                              const SizedBox(width: 3),
                              Text(
                                'Add',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: c.amber,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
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
                  for (final b in budgets)
                    SizedBox(
                      width: itemW,
                      child: _BudgetCard(
                        budget: b,
                        currency: currency,
                        settings: settings,
                        onEdit:
                            onEditBudget != null ? () => onEditBudget!(b) : null,
                        onDelete: () => _confirmDelete(context, ref, b),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 640) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: masterBudgetCard),
              const SizedBox(width: 16),
              Expanded(flex: 7, child: activeBudgetsSection),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            masterBudgetCard,
            const SizedBox(height: 16),
            activeBudgetsSection,
          ],
        );
      },
    );
  }

  static Future<void> _showMonthlyBudgetSheet(
    BuildContext context,
    WidgetRef ref, {
    BudgetModel? existing,
    required String currency,
  }) {
    final ctrl = TextEditingController(
      text: existing != null
          ? (existing.targetAmount == existing.targetAmount.roundToDouble()
              ? existing.targetAmount.toStringAsFixed(0)
              : existing.targetAmount.toStringAsFixed(2))
          : '',
    );
    const presets = [3000, 5000, 10000, 20000, 50000];
    final numFmt = NumberFormat('#,##0');

    return FinanceModalSheet.show(
      context,
      builder: (ctx) {
        bool saving = false;
        String? error;
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final c = FinanceColors.of(sheetCtx);
            return FinanceModalSheet(
              title: existing != null ? 'Edit Monthly Budget' : 'Set Monthly Budget',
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
                      label: saving ? 'Saving...' : 'Save Monthly Budget',
                      variant: 'primary',
                      loading: saving,
                      onPressed: saving
                          ? null
                          : () async {
                              final amount = double.tryParse(ctrl.text.trim());
                              if (amount == null || amount <= 0) {
                                setSheetState(() => error = 'Enter a valid monthly budget.');
                                return;
                              }
                              setSheetState(() {
                                error = null;
                                saving = true;
                              });
                              try {
                                await ref
                                    .read(budgetsProvider.notifier)
                                    .saveMonthlyBudget(amount);
                                if (ctx.mounted) Navigator.of(ctx).pop();
                              } catch (e) {
                                if (sheetCtx.mounted) {
                                  setSheetState(() {
                                    error = e.toString().replaceFirst('Exception: ', '');
                                    saving = false;
                                  });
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
                  Text(
                    'Set your overall monthly spending cap. Category budgets below fit under this total.',
                    style: FinanceTypography.body(fontSize: 12.5, color: c.textSecondary),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 10),
                    Text(error!, style: TextStyle(fontSize: 12, color: c.rose)),
                  ],
                  const SizedBox(height: 14),
                  FieldLabel('Monthly limit (${financeCurrencySymbol(currency)})'),
                  TextField(
                    controller: ctrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: FinanceTypography.mono(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                    decoration: const InputDecoration(hintText: '5000'),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: presets.map((preset) {
                      return TdPressable(
                        onTap: () => setSheetState(() => ctrl.text = '$preset'),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: c.bgSecondary,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: c.separator),
                          ),
                          child: Text(
                            numFmt.format(preset),
                            style: FinanceTypography.mono(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(ctrl.dispose);
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    BudgetModel budget,
  ) async {
    final c = FinanceColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.bgFull,
        title: Text(
          'Delete Budget',
          style: FinanceTypography.display(fontSize: 17, color: c.textPrimary),
        ),
        content: Text(
          'Are you sure you want to delete the budget for "${budget.name}"?',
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
        await ref.read(budgetsProvider.notifier).deleteBudget(budget.id);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete budget: $e')),
          );
        }
      }
    }
  }
}

class _BudgetBalanceRingPainter extends CustomPainter {
  final double progress;
  final Color ringColor;
  final Color trackColor;

  const _BudgetBalanceRingPainter({
    required this.progress,
    required this.ringColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 10;
    const strokeWidth = 10.0;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final sweep = 2 * math.pi * progress.clamp(0.0, 1.0);
    final gradColors = FinanceCategoryUtils.dynamicGradient(ringColor).colors;
    final arcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0.0,
        endAngle: math.max(0.05, sweep),
        colors: gradColors,
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(_BudgetBalanceRingPainter old) =>
      old.progress != progress ||
      old.ringColor != ringColor ||
      old.trackColor != trackColor;
}

class _OverviewMetricRow extends StatelessWidget {
  final Widget leading;
  final String value;
  final Color valueColor;

  const _OverviewMetricRow({
    required this.leading,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        leading,
        const SizedBox(width: 8),
        Flexible(
          child: FlipCounter(
            value: value,
            style: FinanceTypography.mono(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _BudgetCard extends StatelessWidget {
  final BudgetModel budget;
  final String currency;
  final BudgetGuardrailSettings settings;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;

  const _BudgetCard({
    required this.budget,
    required this.currency,
    required this.settings,
    this.onEdit,
    required this.onDelete,
  });

  String _periodLabel() {
    switch ((budget.period ?? 'monthly').toLowerCase()) {
      case 'weekly':
        return 'Weekly';
      case 'yearly':
        return 'Yearly';
      default:
        return 'Monthly';
    }
  }

  String? _dateWindowLabel() {
    final start = budget.startDate;
    if (start == null || start.isEmpty) return null;
    final parsedStart = DateTime.tryParse(start);
    if (parsedStart == null) return null;
    final period = (budget.period ?? 'monthly').toLowerCase();
    if (period == 'monthly' && (budget.durationDays == null || budget.durationDays == 30)) {
      return DateFormat('MMM yyyy').format(parsedStart);
    }
    if (period == 'yearly' && (budget.durationDays == null || budget.durationDays == 365)) {
      return DateFormat('yyyy').format(parsedStart);
    }
    final end = budget.endDate ?? budget.deadlineDate;
    final parsedEnd = end != null ? DateTime.tryParse(end) : null;
    final fmt = DateFormat('MMM d');
    if (parsedEnd != null) {
      return '${fmt.format(parsedStart)} – ${fmt.format(parsedEnd)}';
    }
    return fmt.format(parsedStart);
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final double percentSpent = budget.percentSpent;
    final bool isExceeded = settings.alertsEnabled &&
        (budget.status == 'exceeded' || percentSpent >= 100.0);
    final bool isWarning = settings.alertsEnabled &&
        !isExceeded &&
        (budget.status == 'warning' || percentSpent >= settings.warnThreshold);

    final Color statusColor =
        isExceeded ? c.rose : (isWarning ? c.amber : c.emerald);
    final Color statusBg =
        isExceeded ? c.roseSoft : (isWarning ? c.amberSoft : c.emeraldSoft);
    final String statusLabel =
        isExceeded ? 'Over' : (isWarning ? 'Near limit' : 'On track');
    final IconData statusIcon = isExceeded
        ? LucideIcons.xCircle
        : (isWarning ? LucideIcons.alertTriangle : LucideIcons.checkCircle2);

    final Color barColor = isExceeded
        ? c.rose
        : (isWarning ? c.amber : c.accent);

    final String pctStr = percentSpent % 1 == 0
        ? percentSpent.toStringAsFixed(0)
        : percentSpent.toStringAsFixed(1);

    return FinanceGlassCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      borderColor: isExceeded
          ? c.rose.withValues(alpha: 0.40)
          : (isWarning ? c.amber.withValues(alpha: 0.40) : null),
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
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          budget.name,
                          style: FinanceTypography.display(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        if (budget.isSpecial == 1)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.indigoSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: c.indigo.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Text(
                              'Capital',
                              style: FinanceTypography.mono(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: c.indigo,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    RichText(
                      text: TextSpan(
                        style: FinanceTypography.body(
                          fontSize: 12,
                          color: c.textSecondary,
                        ),
                        children: budget.isOverallPeriod
                            ? [
                                TextSpan(
                                  text: '${_periodLabel()} Budget',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                                TextSpan(
                                  text: _dateWindowLabel() != null
                                      ? ' · ${_dateWindowLabel()}'
                                      : ' · All categories',
                                ),
                              ]
                            : [
                                const TextSpan(text: 'Category: '),
                                TextSpan(
                                  text: (budget.category != null && budget.category!.isNotEmpty)
                                      ? budget.category!
                                      : 'General',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ],
                      ),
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
                      color: statusBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: statusColor.withValues(alpha: 0.28)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusIcon, size: 12, color: statusColor),
                        const SizedBox(width: 4),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onEdit != null) ...[
                    const SizedBox(width: 4),
                    TdPressable(
                      onTap: onEdit,
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: Center(
                          child: Icon(
                            LucideIcons.pencil,
                            size: 14,
                            color: c.textTertiary,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 2),
                  TdPressable(
                    onTap: onDelete,
                    child: SizedBox(
                      width: 28,
                      height: 28,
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
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              RichText(
                text: TextSpan(
                  style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                  children: [
                    const TextSpan(text: 'Spent '),
                    TextSpan(
                      text: formatFinanceCurrency(budget.currentAmount, currency),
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
                '$pctStr%',
                style: FinanceTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isExceeded
                      ? c.rose
                      : (isWarning ? c.amber : c.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 8,
              width: double.infinity,
              color: c.bgTertiary,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: (percentSpent / 100.0).clamp(0.0, 1.0),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    gradient: FinanceCategoryUtils.dynamicGradient(barColor),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: c.separator),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              RichText(
                text: TextSpan(
                  style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                  children: [
                    const TextSpan(text: 'Limit '),
                    TextSpan(
                      text: formatFinanceCurrency(budget.targetAmount, currency),
                      style: FinanceTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                budget.remaining >= 0
                    ? '${formatFinanceCurrency(budget.remaining, currency)} left'
                    : '+${formatFinanceCurrency(budget.remaining.abs(), currency)} over',
                style: FinanceTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: budget.remaining < 0 ? c.rose : c.emerald,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
