import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/transaction.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../widgets/finance_ui_primitives.dart';

class _CategoryStatsRow {
  final FinanceCategoryItem item;
  final double income;
  final double expense;
  final double net;
  final int count;
  final double volume;

  const _CategoryStatsRow({
    required this.item,
    required this.income,
    required this.expense,
    required this.net,
    required this.count,
    required this.volume,
  });
}

/// 1-to-1 port of Web `CategoriesPanel.tsx` for mobile Finance.
class FinanceCategoriesTab extends ConsumerStatefulWidget {
  const FinanceCategoriesTab({super.key});

  /// Opens the Create / Edit Category Bottom Sheet (also triggered by FinanceActionDock).
  static Future<void> showCategoryEditorSheet(
    BuildContext context,
    WidgetRef ref, {
    FinanceCategoryItem? editingCategory,
    List<String> existingCategoryNames = const [],
  }) async {
    await FinanceCategoryUtils.loadOverrides();
    if (!context.mounted) return;

    final initialStyle = editingCategory != null
        ? FinanceCategoryUtils.getCategoryStyle(editingCategory.name)
        : null;
    final nameCtrl = TextEditingController(text: editingCategory?.name ?? '');
    String catColor = editingCategory?.color ??
        (initialStyle != null
            ? '#${initialStyle.color.toARGB32().toRadixString(16).substring(2)}'
            : FinanceCategoryUtils.categoryColorPresets[5]);
    String catIconKey = editingCategory?.iconKey ?? 'Tag';
    bool saving = false;

    await FinanceModalSheet.show(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final c = FinanceColors.of(context);
          final previewColor = FinanceCategoryUtils.parseColor(catColor);
          final previewIcon =
              FinanceCategoryUtils.categoryIconMap[catIconKey] ?? LucideIcons.tags;
          final iconEntries = FinanceCategoryUtils.categoryIconMap.entries.toList();

          return FinanceModalSheet(
            title: editingCategory != null ? 'Edit Category' : 'Create Category',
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
                    label: saving
                        ? 'Saving...'
                        : (editingCategory != null
                            ? 'Update Category'
                            : 'Create Category'),
                    variant: 'primary',
                    loading: saving,
                    onPressed: () async {
                      final trimmed = nameCtrl.text.trim();
                      if (trimmed.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Enter a category name')),
                        );
                        return;
                      }
                      setModalState(() => saving = true);
                      try {
                        if (editingCategory != null) {
                          final oldName = editingCategory.name;
                          if (oldName.trim() != trimmed) {
                            await ref
                                .read(financeApiServiceProvider)
                                .renameCategory(oldName, trimmed);
                            ref.invalidate(ledgerProvider);
                            ref.invalidate(allLedgerTransactionsProvider);
                            ref.invalidate(budgetsProvider);
                            ref.invalidate(financeAnalyticsProvider);
                          }
                          await FinanceCategoryUtils.updateCategoryMeta(
                            oldName: oldName,
                            newName: trimmed,
                            iconKey: catIconKey,
                            color: catColor,
                          );
                        } else {
                          final allCats = FinanceCategoryUtils.getStoredCategories(
                            existingCategoryNames,
                          );
                          final duplicate = allCats.any(
                            (item) =>
                                item.name.trim().toLowerCase() ==
                                trimmed.toLowerCase(),
                          );
                          if (duplicate) {
                            setModalState(() => saving = false);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Category already exists: $trimmed'),
                                ),
                              );
                            }
                            return;
                          }
                          await FinanceCategoryUtils.createCategoryMeta(
                            name: trimmed,
                            iconKey: catIconKey,
                            color: catColor,
                          );
                        }
                        ref.read(financeMetaVersionProvider.notifier).state++;
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      } catch (e) {
                        setModalState(() => saving = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Could not save category: $e')),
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
                // Live Preview
                AstryxInsetSurface(
                  borderRadius: 16,
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: previewColor.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: previewColor.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Icon(previewIcon, size: 18, color: previewColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: nameCtrl,
                              builder: (_, val, __) {
                                final text = val.text.trim();
                                return Text(
                                  text.isEmpty ? 'Category Name' : text,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: FinanceTypography.display(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                );
                              },
                            ),
                            Text(
                              'Expense & Analytics category',
                              style: FinanceTypography.body(
                                fontSize: 11,
                                color: c.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                const FieldLabel('Category name'),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Tuition, Gym, Groceries',
                  ),
                ),
                const SizedBox(height: 14),

                const FieldLabel('Accent color'),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: FinanceCategoryUtils.categoryColorPresets.map((hex) {
                    final col = FinanceCategoryUtils.parseColor(hex);
                    final selected = catColor.toLowerCase() == hex.toLowerCase();
                    return TdPressable(
                      onTap: () => setModalState(() => catColor = hex),
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: col.withValues(alpha: selected ? 1.0 : 0.85),
                          shape: BoxShape.circle,
                          border: selected
                              ? Border.all(color: c.textPrimary, width: 2.2)
                              : null,
                        ),
                        child: selected
                            ? const Icon(
                                LucideIcons.check,
                                size: 14,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                const FieldLabel('Icon'),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: iconEntries.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 1.35,
                  ),
                  itemBuilder: (context, index) {
                    final entry = iconEntries[index];
                    final selected = catIconKey == entry.key;
                    return TdPressable(
                      onTap: () => setModalState(() => catIconKey = entry.key),
                      child: Container(
                        decoration: BoxDecoration(
                          color: selected ? c.accent : c.bgSecondary,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? c.accent : c.separator,
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            entry.value,
                            size: 16,
                            color: selected ? Colors.white : c.textSecondary,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
    nameCtrl.dispose();
  }

  @override
  ConsumerState<FinanceCategoriesTab> createState() =>
      _FinanceCategoriesTabState();
}

class _FinanceCategoriesTabState extends ConsumerState<FinanceCategoriesTab> {
  String _filterMode = 'all'; // 'all' | 'active' | 'custom'
  final _searchCtrl = TextEditingController();
  String _searchTerm = '';

  @override
  void initState() {
    super.initState();
    FinanceCategoryUtils.loadOverrides();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final currency = ref.watch(financeCurrencyProvider);
    ref.watch(financeMetaVersionProvider);
    final txAsync = ref.watch(allLedgerTransactionsProvider);
    final transactions = txAsync.valueOrNull ?? const <TransactionItem>[];
    final isLoading = txAsync.isLoading && transactions.isEmpty;

    final txCategoryNames = <String>{
      for (final t in transactions)
        if (t.category.trim().isNotEmpty) t.category,
    }.toList();

    final categories = FinanceCategoryUtils.getStoredCategories(txCategoryNames);

    final statsMap = <String, ({double income, double expense, int count})>{};
    for (final tx in transactions) {
      final key = (tx.category.isNotEmpty ? tx.category : 'Miscellaneous')
          .trim()
          .toLowerCase();
      final prev = statsMap[key] ?? (income: 0.0, expense: 0.0, count: 0);
      statsMap[key] = (
        income: prev.income + (tx.isIncome ? tx.amount : 0.0),
        expense: prev.expense + (!tx.isIncome ? tx.amount : 0.0),
        count: prev.count + 1,
      );
    }

    final rows = categories.map((item) {
      final st = statsMap[item.name.trim().toLowerCase()] ??
          (income: 0.0, expense: 0.0, count: 0);
      return _CategoryStatsRow(
        item: item,
        income: st.income,
        expense: st.expense,
        net: st.income - st.expense,
        count: st.count,
        volume: st.income + st.expense,
      );
    }).toList();

    double totalInflow = 0.0;
    double totalOutflow = 0.0;
    int activeCount = 0;
    double maxVolume = 1.0;
    for (final r in rows) {
      totalInflow += r.income;
      totalOutflow += r.expense;
      if (r.count > 0) activeCount++;
      if (r.volume > maxVolume) maxVolume = r.volume;
    }
    final netFlow = totalInflow - totalOutflow;

    final q = _searchTerm.trim().toLowerCase();
    final filteredRows = rows.where((r) {
      if (_filterMode == 'active' && r.count == 0) return false;
      if (_filterMode == 'custom' && !r.item.isCustom) return false;
      if (q.isNotEmpty && !r.item.name.toLowerCase().contains(q)) return false;
      return true;
    }).toList()
      ..sort((a, b) {
        final cmp = b.volume.compareTo(a.volume);
        if (cmp != 0) return cmp;
        return a.item.name.compareTo(b.item.name);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── 3-Col Categories | Inflow | Net Total SpotlightCard ──
        SpotlightCard(
          spotlightColor: c.fuchsia.withValues(alpha: 0.14),
          borderRadius: 24,
          tintGradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              c.fuchsia.withValues(alpha: 0.04),
              Colors.transparent,
              c.emerald.withValues(alpha: 0.03),
            ],
          ),
          child: IntrinsicHeight(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(LucideIcons.tags, size: 12, color: c.fuchsia),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Categories',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FinanceTypography.body(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '${categories.length}',
                              style: FinanceTypography.mono(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                '$activeCount active',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FinanceTypography.mono(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: c.textTertiary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                VerticalDivider(width: 1, color: c.separator),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              LucideIcons.arrowDownLeft,
                              size: 12,
                              color: c.emerald,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Inflow',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FinanceTypography.body(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '+${formatFinanceCurrency(totalInflow, currency)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FinanceTypography.mono(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: c.emerald,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                VerticalDivider(width: 1, color: c.separator),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(LucideIcons.arrowUpRight, size: 12, color: c.rose),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Net Total',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FinanceTypography.body(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${netFlow > 0 ? '+' : netFlow < 0 ? '-' : ''}${formatFinanceCurrency(netFlow.abs(), currency)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FinanceTypography.mono(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: netFlow >= 0 ? c.emerald : c.rose,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // ── Filter, Search & Add Toolbar ──
        FinanceGlassCard(
          borderRadius: 16,
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              BoardSegmentedControl<String>(
                value: _filterMode,
                items: [
                  (value: 'all', label: 'All (${rows.length})', icon: null, activeColor: null),
                  (value: 'active', label: 'Active ($activeCount)', icon: null, activeColor: null),
                  (value: 'custom', label: 'Custom', icon: null, activeColor: null),
                ],
                onChanged: (v) => setState(() => _filterMode = v),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 36,
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _searchTerm = v),
                        style: FinanceTypography.body(fontSize: 13, color: c.textPrimary),
                        decoration: InputDecoration(
                          hintText: 'Find category...',
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          prefixIcon: Icon(
                            LucideIcons.search,
                            size: 15,
                            color: c.textTertiary,
                          ),
                          suffixIcon: _searchTerm.isNotEmpty
                              ? IconButton(
                                  icon: Icon(
                                    LucideIcons.x,
                                    size: 14,
                                    color: c.textTertiary,
                                  ),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _searchTerm = '');
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  BoardButton(
                    label: 'Add',
                    height: 36,
                    leadingIcon: LucideIcons.plus,
                    onPressed: () => FinanceCategoriesTab.showCategoryEditorSheet(
                      context,
                      ref,
                      existingCategoryNames: txCategoryNames,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // ── Categories List ──
        if (isLoading)
          FinanceGlassCard(
            borderRadius: 24,
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                'Loading category ledger...',
                style: FinanceTypography.body(fontSize: 13, color: c.textSecondary),
              ),
            ),
          )
        else if (filteredRows.isEmpty)
          FinanceGlassCard(
            borderRadius: 24,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 30),
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.separator),
                  ),
                  child: Icon(LucideIcons.layers, size: 20, color: c.accent),
                ),
                const SizedBox(height: 10),
                Text(
                  'No matching categories',
                  style: FinanceTypography.display(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Create a custom category to organize your expenses and income.',
                  textAlign: TextAlign.center,
                  style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                ),
                const SizedBox(height: 14),
                BoardButton(
                  label: '+ Create Category',
                  variant: 'secondary',
                  height: 36,
                  onPressed: () => FinanceCategoriesTab.showCategoryEditorSheet(
                    context,
                    ref,
                    existingCategoryNames: txCategoryNames,
                  ),
                ),
              ],
            ),
          )
        else
          ...filteredRows.map((row) {
            final style = FinanceCategoryUtils.getCategoryStyle(row.item.name);
            final int sharePercent = row.volume > 0
                ? math.max(4, ((row.volume / maxVolume) * 100).round())
                : 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FinanceGlassCard(
                borderRadius: 16,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: c.isDark ? style.darkBg : style.lightBg,
                            shape: BoxShape.circle,
                            border: Border.all(color: style.borderColor),
                          ),
                          child: Icon(style.icon, size: 16, color: style.color),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      row.item.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: FinanceTypography.display(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: c.textPrimary,
                                      ),
                                    ),
                                  ),
                                  if (row.item.isCustom) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.skySoft,
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(
                                          color: c.sky.withValues(alpha: 0.25),
                                        ),
                                      ),
                                      child: Text(
                                        'Custom',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: c.sky,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${row.count} ${row.count == 1 ? 'transaction' : 'transactions'}',
                                style: FinanceTypography.mono(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w400,
                                  color: c.textTertiary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TdPressable(
                          onTap: () => FinanceCategoriesTab.showCategoryEditorSheet(
                            context,
                            ref,
                            editingCategory: row.item,
                            existingCategoryNames: txCategoryNames,
                          ),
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
                          onTap: () => _confirmDelete(row),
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
                    const SizedBox(height: 10),
                    Divider(height: 1, color: c.separator),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Net Transaction',
                          style: FinanceTypography.body(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: c.textSecondary,
                          ),
                        ),
                        Text(
                          '${row.net > 0 ? '+' : row.net < 0 ? '-' : ''}${formatFinanceCurrency(row.net.abs(), currency)}',
                          style: FinanceTypography.mono(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: row.net > 0
                                ? c.emerald
                                : (row.net < 0 ? c.rose : c.textTertiary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'In +${formatFinanceCurrency(row.income, currency)}',
                          style: FinanceTypography.mono(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: c.emerald,
                          ),
                        ),
                        Text(
                          'Out -${formatFinanceCurrency(row.expense, currency)}',
                          style: FinanceTypography.mono(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: c.rose,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        height: 6,
                        width: double.infinity,
                        color: c.bgTertiary,
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: (sharePercent / 100.0).clamp(0.0, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              color: style.color,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _confirmDelete(_CategoryStatsRow row) async {
    final c = FinanceColors.of(context);
    final msg = row.count > 0
        ? 'Hide "${row.item.name}" from your category list? Existing ${row.count} transactions will remain in your ledger.'
        : 'Delete category "${row.item.name}"?';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.bgFull,
        title: Text(
          'Remove Category',
          style: FinanceTypography.display(fontSize: 17, color: c.textPrimary),
        ),
        content: Text(
          msg,
          style: FinanceTypography.body(fontSize: 14, color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Remove', style: TextStyle(color: c.rose, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await FinanceCategoryUtils.deleteCategoryMeta(row.item.name);
      ref.read(financeMetaVersionProvider.notifier).state++;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Category removed: ${row.item.name}')),
        );
      }
    }
  }
}
