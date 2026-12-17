import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/budget.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../utils/finance_custom_meta.dart';
import '../widgets/finance_ui_primitives.dart';

class BudgetSheet extends ConsumerStatefulWidget {
  final BudgetModel? budgetToEdit;

  const BudgetSheet({
    super.key,
    this.budgetToEdit,
  });

  static Future<void> show(
    BuildContext context, {
    BudgetModel? budgetToEdit,
  }) {
    return FinanceModalSheet.show(
      context,
      builder: (_) => BudgetSheet(budgetToEdit: budgetToEdit),
    );
  }

  @override
  ConsumerState<BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends ConsumerState<BudgetSheet> {
  static const List<String> _budgetCategories = [
    'Food & Dining',
    'Shopping',
    'Snacks & Coffee',
    'Travel & Transport',
    'Utilities & Bills',
    'Subscriptions & Software',
    'Entertainment',
    'Beauty & Health',
    'Home & Rent',
    'Pets',
    'Miscellaneous',
  ];

  static const List<int> _categoryLimitPresets = [1000, 3000, 5000, 10000];
  static const List<int> _overallLimitPresets = [3000, 5000, 10000, 20000, 50000];
  static const List<({String days, String label})> _durationPresets = [
    (days: '7', label: '7 days'),
    (days: '14', label: '14 days'),
    (days: '30', label: '30 days'),
    (days: '90', label: '90 days'),
  ];

  final _nameCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  final _customCatCtrl = TextEditingController();
  final _durationCtrl = TextEditingController(text: '30');
  final _notesCtrl = TextEditingController();

  String _budgetType = 'overall'; // 'overall' (Monthly/Period) | 'category'
  String _categoryMode = 'Food & Dining';
  String _period = 'monthly';
  String _startDate = DateTime.now().toIso8601String().substring(0, 10);
  String _warningThreshold = '80';
  bool _rollover = false;
  int _isSpecial = 0;
  bool _showAdvanced = false;
  bool _isSaving = false;
  String? _formError;

  bool get _isEditing => widget.budgetToEdit != null;

  List<String> _buildCategoryOptions() {
    final stored = FinanceCategoryUtils.getStoredCategories().map((c) => c.name);
    return <String>{..._budgetCategories, ...stored}.toList();
  }

  @override
  void initState() {
    super.initState();
    final b = widget.budgetToEdit;
    if (b != null) {
      _nameCtrl.text = b.name;
      _targetCtrl.text = b.targetAmount == b.targetAmount.roundToDouble()
          ? b.targetAmount.toStringAsFixed(0)
          : b.targetAmount.toStringAsFixed(2);
      _budgetType = b.isOverallPeriod ? 'overall' : 'category';
      final opts = _buildCategoryOptions();
      final cat = b.isOverallPeriod ? 'Food & Dining' : (b.category ?? 'Food & Dining');
      if (opts.contains(cat)) {
        _categoryMode = cat;
      } else {
        _categoryMode = '__custom__';
        _customCatCtrl.text = cat;
      }
      _period = b.period ?? 'monthly';
      _isSpecial = b.isSpecial;

      final byId = FinanceCustomMetaStore.getBudgetExtendedMeta(b.id);
      final meta = byId.durationDays != null
          ? byId
          : FinanceCustomMetaStore.getBudgetExtendedMeta(b.name);
      final fallbackDays = _period == 'weekly' ? 7 : (_period == 'yearly' ? 365 : 30);
      _durationCtrl.text = '${meta.durationDays ?? b.durationDays ?? fallbackDays}';
      _startDate = meta.startDate ?? b.startDate ?? DateTime.now().toIso8601String().substring(0, 10);
      _warningThreshold = '${meta.warningThreshold ?? b.warningThreshold ?? 80}';
      _rollover = meta.rollover ?? b.rollover;
      _notesCtrl.text = meta.notes ?? b.notes ?? '';
      _showAdvanced = _notesCtrl.text.isNotEmpty || _rollover;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    _customCatCtrl.dispose();
    _durationCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _addDaysIso(String startIso, int days) {
    final parsed = DateTime.tryParse(startIso) ?? DateTime.now();
    final dt = parsed.add(Duration(days: days < 1 ? 1 : days));
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  void _onPeriodChanged(String next) {
    setState(() {
      _period = next;
      if (next == 'weekly') {
        _durationCtrl.text = '7';
      } else if (next == 'monthly') {
        _durationCtrl.text = '30';
      } else {
        _durationCtrl.text = '365';
      }
    });
  }

  Future<void> _pickStartDate() async {
    final parsed = DateTime.tryParse(_startDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed,
      firstDate: DateTime(2018),
      lastDate: DateTime(2040),
    );
    if (picked != null && mounted) {
      setState(() {
        _startDate =
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _handleSubmit() async {
    final name = _nameCtrl.text.trim();
    final numAmount = double.tryParse(_targetCtrl.text.trim());
    if (name.isEmpty) {
      setState(() => _formError = 'Enter a budget label.');
      return;
    }
    if (numAmount == null || numAmount <= 0) {
      setState(() => _formError = 'Enter a valid target limit.');
      return;
    }

    final effectiveCategory = _budgetType == 'overall'
        ? BudgetModel.overallPeriodCategory
        : (_categoryMode == '__custom__'
            ? (_customCatCtrl.text.trim().isNotEmpty ? _customCatCtrl.text.trim() : name)
            : _categoryMode);
    final days = int.tryParse(_durationCtrl.text.trim()) ?? 30;
    final endDate = _addDaysIso(_startDate, days);
    final threshold = int.tryParse(_warningThreshold) ?? 80;
    final notesText = _notesCtrl.text.trim();

    setState(() {
      _formError = null;
      _isSaving = true;
    });

    try {
      final meta = BudgetExtendedMeta(
        durationDays: days,
        startDate: _startDate,
        endDate: endDate,
        warningThreshold: threshold,
        rollover: _rollover,
        notes: notesText.isEmpty ? null : notesText,
      );

      final payload = <String, dynamic>{
        'name': name,
        'targetAmount': numAmount,
        'category': effectiveCategory,
        'period': _period,
        'startDate': _startDate,
        'endDate': endDate,
        'durationDays': days,
        'warningThreshold': threshold,
        'rollover': _rollover,
        'notes': notesText.isEmpty ? null : notesText,
        'isSpecial': _isSpecial,
      };

      final notifier = ref.read(budgetsProvider.notifier);
      if (_isEditing && widget.budgetToEdit != null) {
        await notifier.updateBudget(widget.budgetToEdit!.id, payload);
        await FinanceCustomMetaStore.saveBudgetExtendedMeta(widget.budgetToEdit!.id, meta);
        await FinanceCustomMetaStore.saveBudgetExtendedMeta(name, meta);
      } else {
        final created = await notifier.createBudget(payload);
        if (created.id.isNotEmpty) {
          await FinanceCustomMetaStore.saveBudgetExtendedMeta(created.id, meta);
        }
        await FinanceCustomMetaStore.saveBudgetExtendedMeta(name, meta);
      }
      ref.read(financeMetaVersionProvider.notifier).state++;

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            '${_isEditing ? 'Budget updated' : 'Budget created'} · $name ($days days)',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _formError = e.toString().replaceFirst('Exception: ', '');
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final currency = ref.watch(financeCurrencyProvider);
    final budgetsData = ref.watch(budgetsProvider).valueOrNull;
    final monthlyBudget = budgetsData?.monthlyBudget;
    final existingAllocated = (budgetsData?.budgets ?? const <BudgetModel>[])
        .where((b) => b.id != widget.budgetToEdit?.id && !b.isOverallPeriod)
        .fold<double>(0.0, (sum, b) => sum + b.targetAmount);
    ref.watch(financeMetaVersionProvider);
    final categoryOptions = _buildCategoryOptions();
    final numFmt = NumberFormat('#,##0');
    final days = int.tryParse(_durationCtrl.text.trim()) ?? 30;
    final endDate = _addDaysIso(_startDate, days);
    final limitPresets = _budgetType == 'overall'
        ? _overallLimitPresets
        : _categoryLimitPresets;

    return FinanceModalSheet(
      title: _isEditing ? 'Edit Budget' : 'New Budget',
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          BoardButton(
            label: 'Cancel',
            variant: 'secondary',
            onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          BoardButton(
            label: _isSaving ? 'Saving...' : _isEditing ? 'Update Budget' : 'Save Budget',
            leadingIcon: _isEditing ? LucideIcons.check : LucideIcons.plus,
            variant: 'primary',
            loading: _isSaving,
            onPressed: _isSaving ? null : _handleSubmit,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (monthlyBudget != null) ...[
            AstryxInsetSurface(
              borderRadius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  Icon(LucideIcons.target, size: 14, color: c.amber),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Monthly Budget: ${formatFinanceCurrency(monthlyBudget.targetAmount, currency)} · Remaining to allocate: ${formatFinanceCurrency((monthlyBudget.targetAmount - existingAllocated).clamp(0.0, double.infinity), currency)}',
                      style: FinanceTypography.body(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_formError != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.roseSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.rose.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.circleAlert, size: 15, color: c.rose),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_formError!, style: TextStyle(fontSize: 12, color: c.rose)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Budget Type: Monthly Budget vs Category Budget
          const FieldLabel('Budget type'),
          BoardSegmentedControl<String>(
            value: _budgetType,
            items: [
              (
                value: 'overall',
                label: 'Monthly Budget',
                icon: LucideIcons.calendarDays,
                activeColor: c.amber,
              ),
              (
                value: 'category',
                label: 'Category Budget',
                icon: LucideIcons.tag,
                activeColor: c.accent,
              ),
            ],
            onChanged: (v) => setState(() => _budgetType = v),
          ),
          const SizedBox(height: 6),
          Text(
            _budgetType == 'overall'
                ? 'Overall spending budget for a month, week, or custom period (e.g. August Budget, This Week\'s Budget).'
                : 'Spending cap for a specific category such as Food & Dining or Shopping.',
            style: FinanceTypography.body(fontSize: 11.5, color: c.textSecondary),
          ),
          const SizedBox(height: 12),

          if (_budgetType == 'overall') ...[
            const FieldLabel('Budget label'),
            TextField(
              controller: _nameCtrl,
              style: TextStyle(fontSize: 13, color: c.textPrimary),
              decoration: InputDecoration(
                hintText: _period == 'weekly'
                    ? "e.g. This Week's Budget"
                    : (_period == 'yearly' ? 'e.g. 2026 Annual Budget' : 'e.g. August Budget'),
              ),
            ),
          ] else ...[
            // Label + Matched category
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FieldLabel('Budget label'),
                      TextField(
                        controller: _nameCtrl,
                        style: TextStyle(fontSize: 13, color: c.textPrimary),
                        decoration: const InputDecoration(
                          hintText: 'e.g. Dining Out & Takeaway',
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
                      const FieldLabel('Matched category'),
                      Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: c.bgTertiary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.borderButton),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _categoryMode == '__custom__' || categoryOptions.contains(_categoryMode)
                                ? _categoryMode
                                : categoryOptions.first,
                            isExpanded: true,
                            dropdownColor: c.bgPrimary,
                            icon: Icon(LucideIcons.chevronDown, size: 14, color: c.textSecondary),
                            items: [
                              ...categoryOptions.map((cat) {
                                final style = FinanceCategoryUtils.getCategoryStyle(cat);
                                return DropdownMenuItem<String>(
                                  value: cat,
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 20,
                                        height: 20,
                                        decoration: BoxDecoration(
                                          color: style.color.withValues(alpha: 0.14),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(style.icon, size: 11, color: style.color),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          cat,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 12, color: c.textPrimary),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                              DropdownMenuItem<String>(
                                value: '__custom__',
                                child: Text(
                                  '+ Custom category',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.accent),
                                ),
                              ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _categoryMode = v);
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_categoryMode == '__custom__') ...[
              const SizedBox(height: 12),
              const FieldLabel('Custom category name'),
              TextField(
                controller: _customCatCtrl,
                style: TextStyle(fontSize: 13, color: c.textPrimary),
                decoration: const InputDecoration(hintText: 'e.g. Freelance Gear'),
              ),
            ],
          ],

          const SizedBox(height: 12),

          // Spending limit + presets
          const FieldLabel('Spending limit'),
          TextField(
            controller: _targetCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: FinanceTypography.mono(fontSize: 15, fontWeight: FontWeight.w600, color: c.textPrimary),
            decoration: const InputDecoration(hintText: '5000.00'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: limitPresets.map((preset) {
              return TdPressable(
                onTap: () => setState(() => _targetCtrl.text = '$preset'),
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
                    style: FinanceTypography.mono(fontSize: 11, fontWeight: FontWeight.w600, color: c.textSecondary),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 14),

          // Budget Timeline & Duration
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.bgSecondary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.separator),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Budget Timeline',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.textSecondary),
                    ),
                    Text(
                      'Ends $endDate',
                      style: FinanceTypography.mono(fontSize: 11, color: c.textTertiary),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Cycle'),
                          Container(
                            height: 44,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: c.bgPrimary,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.borderButton),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _period,
                                isExpanded: true,
                                dropdownColor: c.bgPrimary,
                                style: TextStyle(fontSize: 13, color: c.textPrimary),
                                icon: Icon(LucideIcons.chevronDown, size: 14, color: c.textSecondary),
                                items: const [
                                  DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
                                  DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                                  DropdownMenuItem(value: 'yearly', child: Text('Yearly')),
                                ],
                                onChanged: (v) {
                                  if (v != null) _onPeriodChanged(v);
                                },
                              ),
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
                          const FieldLabel('Duration (days)'),
                          TextField(
                            controller: _durationCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) => setState(() {}),
                            style: FinanceTypography.mono(fontSize: 13, color: c.textPrimary),
                            decoration: InputDecoration(fillColor: c.bgPrimary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: _durationPresets.map((p) {
                    final active = _durationCtrl.text.trim() == p.days;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: p.days == '90' ? 0 : 6),
                        child: TdPressable(
                          onTap: () => setState(() => _durationCtrl.text = p.days),
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: active ? const Color(0xFFF59E0B) : c.bgPrimary,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: active ? Colors.transparent : c.separator),
                            ),
                            child: Text(
                              p.label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: active ? const Color(0xFF09090B) : c.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                const FieldLabel('Start date'),
                InkWell(
                  onTap: _pickStartDate,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: c.bgPrimary,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.borderButton),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_startDate, style: FinanceTypography.mono(fontSize: 12, color: c.textPrimary)),
                        Icon(LucideIcons.calendar, size: 14, color: c.textSecondary),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          GestureDetector(
            onTap: () => setState(() => _showAdvanced = !_showAdvanced),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _showAdvanced ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                  size: 16,
                  color: c.accent,
                ),
                const SizedBox(width: 5),
                Text(
                  _showAdvanced ? 'Hide advanced options' : 'Alert threshold, rollover & notes',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.accent),
                ),
              ],
            ),
          ),

          TdSectionCollapse(
            expanded: _showAdvanced,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.bgSecondary,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.separator),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Warning alert threshold'),
                    BoardSegmentedControl<String>(
                      value: _warningThreshold,
                      items: const [
                        (value: '75', label: '75%', icon: null, activeColor: null),
                        (value: '80', label: '80%', icon: null, activeColor: null),
                        (value: '90', label: '90%', icon: null, activeColor: null),
                      ],
                      onChanged: (v) => setState(() => _warningThreshold = v),
                    ),
                    const SizedBox(height: 12),

                    const FieldLabel('Budget scope'),
                    BoardSegmentedControl<int>(
                      value: _isSpecial,
                      items: const [
                        (value: 0, label: 'Regular Cashflow', icon: null, activeColor: null),
                        (value: 1, label: 'Capital', icon: null, activeColor: null),
                      ],
                      onChanged: (v) => setState(() => _isSpecial = v),
                    ),
                    const SizedBox(height: 12),

                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: c.bgPrimary,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.separator),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Rollover unused balance',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.textSecondary),
                          ),
                          Switch.adaptive(
                            value: _rollover,
                            activeTrackColor: c.accent,
                            onChanged: (v) => setState(() => _rollover = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    const FieldLabel('Notes (optional)'),
                    TextField(
                      controller: _notesCtrl,
                      style: TextStyle(fontSize: 13, color: c.textPrimary),
                      decoration: InputDecoration(
                        fillColor: c.bgPrimary,
                        hintText: 'e.g. Weekend dining cap only',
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
