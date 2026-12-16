import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/financial_account.dart';
import '../models/transaction.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../widgets/finance_ui_primitives.dart';

class AddTransactionSheet extends ConsumerStatefulWidget {
  final String? initialAccountId;
  final String initialType;
  final String? initialCategory;
  final double? initialAmount;
  final String? initialPayee;
  final int defaultIsSpecial;
  final TransactionItem? transactionToEdit;

  const AddTransactionSheet({
    super.key,
    this.initialAccountId,
    this.initialType = 'expense',
    this.initialCategory,
    this.initialAmount,
    this.initialPayee,
    this.defaultIsSpecial = 0,
    this.transactionToEdit,
  });

  static Future<void> show(
    BuildContext context, {
    String? accountId,
    String initialType = 'expense',
    String? initialCategory,
    double? initialAmount,
    String? initialPayee,
    int defaultIsSpecial = 0,
    TransactionItem? transactionToEdit,
  }) {
    return FinanceModalSheet.show(
      context,
      builder: (_) => AddTransactionSheet(
        initialAccountId: accountId,
        initialType: initialType,
        initialCategory: initialCategory,
        initialAmount: initialAmount,
        initialPayee: initialPayee,
        defaultIsSpecial: defaultIsSpecial,
        transactionToEdit: transactionToEdit,
      ),
    );
  }

  @override
  ConsumerState<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends ConsumerState<AddTransactionSheet> {
  static const List<int> _quickAddAmounts = [100, 500, 1000];

  final _amountCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  late String _type;
  late String _category;
  String? _accountId;
  late String _date;
  late int _isSpecial;
  bool _showMore = false;
  String? _amountError;
  bool _isSaving = false;

  bool get _isEditing => widget.transactionToEdit != null;

  @override
  void initState() {
    super.initState();
    final tx = widget.transactionToEdit;
    if (tx != null) {
      _type = tx.type == 'income' ? 'income' : 'expense';
      _amountCtrl.text = tx.amount == tx.amount.roundToDouble()
          ? tx.amount.toStringAsFixed(0)
          : tx.amount.toStringAsFixed(2);
      _category = tx.category;
      _accountId = tx.accountId;
      _titleCtrl.text = tx.payee ?? '';
      _notesCtrl.text = tx.description ?? '';
      _date = tx.date;
      _isSpecial = tx.isSpecial;
      _showMore = (tx.description?.trim().isNotEmpty ?? false) || tx.isSpecial == 1;
    } else {
      _type = widget.initialType == 'income' ? 'income' : 'expense';
      _category = widget.initialCategory ?? 'Shopping';
      _accountId = widget.initialAccountId;
      if (widget.initialAmount != null && widget.initialAmount! > 0) {
        _amountCtrl.text = widget.initialAmount!.toStringAsFixed(2);
      }
      if (widget.initialPayee != null && widget.initialPayee!.isNotEmpty) {
        _titleCtrl.text = widget.initialPayee!;
      }
      _date = _todayIso();
      _isSpecial = widget.defaultIsSpecial;
      _showMore = _isSpecial == 1;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _todayIso() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  FinancialAccount? _pickDefaultWallet(List<FinancialAccount> accounts, String preferredCurrency) {
    if (accounts.isEmpty) return null;
    return accounts.where((a) => a.name.toLowerCase().contains('cash')).firstOrNull ??
        accounts.where((a) => a.currency.toUpperCase() == preferredCurrency.toUpperCase()).firstOrNull ??
        accounts.first;
  }

  List<double> _getSmartQuickAmounts(List<TransactionItem> transactions, String txType) {
    final relevant = transactions.where((t) => t.type == txType && t.amount > 0).toList();
    final pool = relevant.isNotEmpty
        ? relevant
        : transactions.where((t) => t.amount > 0).toList();
    if (pool.isEmpty) return const [];

    final stats = <double, ({int count, int lastIndex})>{};
    for (var i = 0; i < pool.length; i++) {
      final val = (pool[i].amount * 100).round() / 100;
      if (val <= 0) continue;
      final prev = stats[val];
      if (prev == null) {
        stats[val] = (count: 1, lastIndex: i);
      } else {
        stats[val] = (count: prev.count + 1, lastIndex: prev.lastIndex);
      }
    }

    final entries = stats.entries.toList()
      ..sort((a, b) {
        final scoreA = a.value.count * 3 + (a.value.lastIndex == 0 ? 2 : a.value.lastIndex < 3 ? 1 : 0);
        final scoreB = b.value.count * 3 + (b.value.lastIndex == 0 ? 2 : b.value.lastIndex < 3 ? 1 : 0);
        if (scoreB != scoreA) return scoreB.compareTo(scoreA);
        return a.value.lastIndex.compareTo(b.value.lastIndex);
      });

    return entries.take(2).map((e) => e.key).toList();
  }

  Future<void> _pickDate() async {
    final parsed = DateTime.tryParse(_date) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed,
      firstDate: DateTime(2018),
      lastDate: DateTime(2040),
    );
    if (picked != null && mounted) {
      setState(() {
        _date = '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _handleSubmit(
    List<FinancialAccount> accounts,
    List<FinanceCategoryItem> categories,
    String displayCurrency,
  ) async {
    final trimmed = _amountCtrl.text.trim();
    final numAmount = double.tryParse(trimmed);
    if (numAmount == null || numAmount <= 0) {
      setState(() => _amountError = 'Enter an amount greater than zero.');
      return;
    }

    setState(() {
      _amountError = null;
      _isSaving = true;
    });

    final selectedAcc = accounts.where((a) => a.id == _accountId).firstOrNull;
    final finalCategory = _category.isNotEmpty ? _category : (categories.firstOrNull?.name ?? 'Miscellaneous');
    final title = _titleCtrl.text.trim();
    final desc = _notesCtrl.text.trim();

    try {
      final ledgerNotifier = ref.read(ledgerProvider.notifier);
      if (_isEditing && widget.transactionToEdit != null) {
        await ledgerNotifier.updateTransaction(widget.transactionToEdit!.id, {
          'type': _type,
          'amount': numAmount,
          'category': finalCategory,
          'description': desc,
          'payee': title.isEmpty ? null : title,
          'accountId': _accountId,
          'accountName': selectedAcc?.name,
          'accountColor': selectedAcc?.colorHex,
          'date': _date,
          'isSpecial': _isSpecial,
        });
      } else {
        await ledgerNotifier.createTransaction({
          'type': _type,
          'amount': numAmount,
          'category': finalCategory,
          if (desc.isNotEmpty) 'description': desc,
          if (title.isNotEmpty) 'payee': title,
          if (_accountId != null && _accountId!.isNotEmpty) 'accountId': _accountId,
          if (selectedAcc != null) 'accountName': selectedAcc.name,
          if (selectedAcc != null) 'accountColor': selectedAcc.colorHex,
          'date': _date,
          'isSpecial': _isSpecial,
        });
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            '${_isEditing ? 'Transaction updated' : (_type == 'income' ? 'Income recorded' : 'Expense recorded')} · ${formatFinanceCurrency(numAmount, displayCurrency)}',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final preferredCurrency = ref.watch(financeCurrencyProvider);
    final accounts = ref.watch(accountsProvider).valueOrNull ?? [];
    final transactions = ref.watch(ledgerProvider).valueOrNull?.transactions ?? [];
    ref.watch(financeMetaVersionProvider);

    if (_accountId == null && accounts.isNotEmpty) {
      _accountId = _pickDefaultWallet(accounts, preferredCurrency)?.id;
    }

    final txCategoryNames = transactions.map((t) => t.category).where((s) => s.isNotEmpty).toSet().toList();
    final categories = FinanceCategoryUtils.getStoredCategories(txCategoryNames);
    if (categories.isNotEmpty && !categories.any((cat) => cat.name == _category)) {
      _category = categories.first.name;
    }

    final isIncome = _type == 'income';
    final currencySymbol = financeCurrencySymbol(preferredCurrency);
    final smartAmounts = _getSmartQuickAmounts(transactions, _type);
    final quickAddChips = smartAmounts.isNotEmpty ? _quickAddAmounts : [..._quickAddAmounts, 2500];
    final numFmt = NumberFormat('#,##0.##');

    final headerText = _isEditing
        ? (isIncome ? 'Edit Income' : 'Edit Expense')
        : (isIncome ? 'Record Income' : 'Record Expense');

    return FinanceModalSheet(
      title: headerText,
      titleLeading: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: isIncome ? c.emerald : c.rose,
          shape: BoxShape.circle,
        ),
      ),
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
            label: _isSaving
                ? 'Saving...'
                : _isEditing
                    ? (isIncome ? 'Update Income' : 'Update Expense')
                    : (isIncome ? 'Save Income' : 'Save Expense'),
            leadingIcon: LucideIcons.check,
            customColor: isIncome ? c.emerald : c.rose,
            loading: _isSaving,
            onPressed: _isSaving ? null : () => _handleSubmit(accounts, categories, preferredCurrency),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Expense / Income Switcher
          BoardSegmentedControl<String>(
            value: _type,
            height: 40,
            items: [
              (value: 'expense', label: 'Expense', icon: LucideIcons.arrowUp, activeColor: c.rose),
              (value: 'income', label: 'Income', icon: LucideIcons.arrowDown, activeColor: c.emerald),
            ],
            onChanged: (next) => setState(() => _type = next),
          ),
          const SizedBox(height: 12),

          // 2. AstryxInsetSurface Amount Card
          AstryxInsetSurface(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            borderColor: _amountError != null
                ? c.rose.withValues(alpha: 0.65)
                : (isIncome ? c.emerald.withValues(alpha: 0.28) : c.rose.withValues(alpha: 0.28)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Amount ($preferredCurrency)',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: c.textSecondary),
                    ),
                    if (_amountCtrl.text.isNotEmpty)
                      GestureDetector(
                        onTap: () => setState(() => _amountCtrl.clear()),
                        child: Text(
                          'Clear',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.textSecondary),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isIncome ? c.emeraldSoft : c.roseSoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        currencySymbol,
                        style: FinanceTypography.mono(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: isIncome ? c.emerald : c.rose,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _amountCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) {
                          setState(() {
                            if (_amountError != null) _amountError = null;
                          });
                        },
                        style: FinanceTypography.mono(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                        decoration: InputDecoration(
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                          isDense: true,
                          hintText: smartAmounts.isNotEmpty ? _fmtChipNum(smartAmounts.first) : '0.00',
                          hintStyle: FinanceTypography.mono(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: c.textTertiary.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_amountError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _amountError!,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.rose),
                  ),
                ],
                const SizedBox(height: 10),
                SizedBox(
                  height: 28,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      ...smartAmounts.map((val) {
                        final strVal = _fmtChipNum(val);
                        final selected = _amountCtrl.text.trim() == strVal;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: TdPressable(
                            onTap: () {
                              setState(() {
                                _amountCtrl.text = strVal;
                                _amountError = null;
                              });
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: selected
                                    ? (isIncome ? c.emeraldSoft : c.roseSoft)
                                    : c.accentSoft,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: selected
                                      ? (isIncome ? c.emerald : c.rose).withValues(alpha: 0.45)
                                      : c.accent.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Text(
                                '$currencySymbol${numFmt.format(val)}',
                                style: FinanceTypography.mono(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: selected ? (isIncome ? c.emerald : c.rose) : c.accent,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                      ...quickAddChips.map((delta) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: TdPressable(
                            onTap: () {
                              final current = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
                              setState(() {
                                _amountCtrl.text = _fmtChipNum(current + delta);
                                _amountError = null;
                              });
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: c.bgPrimary,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: c.separator),
                              ),
                              child: Text(
                                '+${numFmt.format(delta)}',
                                style: FinanceTypography.mono(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // 3. Title + Wallet
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Title'),
                    TextField(
                      controller: _titleCtrl,
                      style: TextStyle(fontSize: 13, color: c.textPrimary),
                      decoration: const InputDecoration(
                        hintText: 'e.g. Netflix, Coffee',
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
                    const FieldLabel('Wallet'),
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
                          value: accounts.any((a) => a.id == _accountId) ? _accountId : null,
                          isExpanded: true,
                          dropdownColor: c.bgPrimary,
                          hint: Text('Select wallet', style: TextStyle(fontSize: 12, color: c.textTertiary)),
                          icon: Icon(LucideIcons.chevronDown, size: 14, color: c.textSecondary),
                          items: accounts.map((acc) {
                            return DropdownMenuItem<String>(
                              value: acc.id,
                              child: Row(
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(color: acc.color, shape: BoxShape.circle),
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      acc.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.textPrimary),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (v) => setState(() => _accountId = v),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // 4. Category + Date
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Category'),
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
                          value: categories.where((cat) => cat.name == _category).length == 1
                              ? _category
                              : (categories.isNotEmpty ? categories.first.name : null),
                          isExpanded: true,
                          dropdownColor: c.bgPrimary,
                          hint: Text('Select category', style: TextStyle(fontSize: 12, color: c.textTertiary)),
                          icon: Icon(LucideIcons.chevronDown, size: 14, color: c.textSecondary),
                          items: categories.map((cat) {
                            final style = FinanceCategoryUtils.getCategoryStyle(cat.name);
                            return DropdownMenuItem<String>(
                              value: cat.name,
                              child: Row(
                                children: [
                                  Container(
                                    width: 22,
                                    height: 22,
                                    decoration: BoxDecoration(
                                      color: style.color.withValues(alpha: 0.14),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(style.icon, size: 12, color: style.color),
                                  ),
                                  const SizedBox(width: 7),
                                  Expanded(
                                    child: Text(
                                      cat.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.textPrimary),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _category = v);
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
                    const FieldLabel('Date'),
                    InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: c.bgTertiary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.borderButton),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _date,
                              style: FinanceTypography.mono(fontSize: 12, color: c.textPrimary),
                            ),
                            Icon(LucideIcons.calendar, size: 14, color: c.textSecondary),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // 5. Progressive Disclosure
          GestureDetector(
            onTap: () => setState(() => _showMore = !_showMore),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _showMore ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                  size: 16,
                  color: c.accent,
                ),
                const SizedBox(width: 5),
                Text(
                  _showMore ? 'Hide notes & capital tag' : 'Add notes or capital tag (optional)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.accent),
                ),
              ],
            ),
          ),

          TdSectionCollapse(
            expanded: _showMore,
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.bgSecondary,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.separator),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Notes'),
                    TextField(
                      controller: _notesCtrl,
                      style: TextStyle(fontSize: 13, color: c.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'Add any extra details...',
                        fillColor: c.bgPrimary,
                        prefixIcon: Icon(LucideIcons.fileText, size: 15, color: c.textTertiary),
                      ),
                    ),
                    const SizedBox(height: 12),

                    const FieldLabel('Ledger classification'),
                    Row(
                      children: [
                        _buildClassificationCard(c, 0, 'Regular', c.emerald),
                        const SizedBox(width: 8),
                        _buildClassificationCard(c, 1, 'Capital', c.indigo),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isSpecial == 1
                          ? 'Capital — Assets, savings transfers, or long-term investments.'
                          : 'Regular — Daily cashflow counted in monthly budgets.',
                      style: TextStyle(fontSize: 11, color: c.textSecondary),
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

  Widget _buildClassificationCard(FinanceColors c, int val, String label, Color dotColor) {
    final selected = _isSpecial == val;
    return Expanded(
      child: TdPressable(
        onTap: () => setState(() => _isSpecial = val),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? c.bgPrimary : c.bgPrimary.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? c.accent : c.separator,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: selected ? dotColor : c.textTertiary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: selected ? c.textPrimary : c.textSecondary,
                  ),
                ),
              ),
              if (selected) Icon(LucideIcons.check, size: 15, color: c.accent),
            ],
          ),
        ),
      ),
    );
  }

  String _fmtChipNum(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toStringAsFixed(2);
  }
}
