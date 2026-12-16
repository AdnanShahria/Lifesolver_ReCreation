import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/bill.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../utils/finance_custom_meta.dart';
import '../widgets/finance_ui_primitives.dart';

class BillSheet extends ConsumerStatefulWidget {
  final BillModel? billToEdit;

  const BillSheet({
    super.key,
    this.billToEdit,
  });

  static Future<void> show(
    BuildContext context, {
    BillModel? billToEdit,
  }) {
    return FinanceModalSheet.show(
      context,
      builder: (_) => BillSheet(billToEdit: billToEdit),
    );
  }

  @override
  ConsumerState<BillSheet> createState() => _BillSheetState();
}

class _BillSheetState extends ConsumerState<BillSheet> {
  static const List<String> _billCategories = [
    'Subscriptions & Software',
    'Utilities & Bills',
    'Home & Rent',
    'Entertainment',
    'Internet & Phone',
    'Insurance',
    'Miscellaneous',
  ];

  static const List<int> _durationPresets = [1, 3, 6, 12];

  final _nameCtrl = TextEditingController();
  final _baseCtrl = TextEditingController();
  final _discountCtrl = TextEditingController(text: '0');
  final _monthsCtrl = TextEditingController(text: '12');
  final _notesCtrl = TextEditingController();

  String _category = 'Subscriptions & Software';
  String _recurrencePeriod = 'monthly';
  String _startedAt = _todayIso();
  String _dueDate = _todayIso();
  String? _accountId;
  bool _autoPay = false;
  String _reminderDays = '3';
  bool _showAdvanced = false;
  bool _isSaving = false;
  String? _formError;

  bool get _isEditing => widget.billToEdit != null;

  static String _todayIso() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  List<String> _buildCategoryOptions() {
    final stored = FinanceCategoryUtils.getStoredCategories().map((c) => c.name);
    return <String>{..._billCategories, ...stored}.toList();
  }

  @override
  void initState() {
    super.initState();
    final b = widget.billToEdit;
    if (b != null) {
      final byId = FinanceCustomMetaStore.getBillExtendedMeta(b.id);
      final meta = (byId.startedAt != null || byId.accountId != null)
          ? byId
          : FinanceCustomMetaStore.getBillExtendedMeta(b.name);

      final disc = meta.discountAmount ?? 0.0;
      final base = (meta.baseAmount != null && meta.baseAmount! > 0)
          ? meta.baseAmount!
          : b.amount + disc;

      _nameCtrl.text = b.name;
      _baseCtrl.text = _fmtNum(base);
      _discountCtrl.text = _fmtNum(disc);
      _category = b.category.isNotEmpty ? b.category : 'Subscriptions & Software';
      _recurrencePeriod = b.recurrencePeriod;
      _dueDate = b.dueDate.isNotEmpty ? b.dueDate : _todayIso();
      _startedAt = meta.startedAt ??
          (b.createdAt != null && b.createdAt!.length >= 10 ? b.createdAt!.substring(0, 10) : _todayIso());
      _monthsCtrl.text = '${meta.durationMonths ?? 12}';
      _autoPay = b.autoPay == 1;
      _reminderDays = '${meta.reminderDays ?? 3}';
      _notesCtrl.text = meta.notes ?? '';
      _accountId = meta.accountId;
      _showAdvanced = (meta.notes?.isNotEmpty ?? false) || meta.reminderDays != null;
    }
  }

  String _fmtNum(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _baseCtrl.dispose();
    _discountCtrl.dispose();
    _monthsCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate(String current, ValueChanged<String> onPicked) async {
    final parsed = DateTime.tryParse(current) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed,
      firstDate: DateTime(2018),
      lastDate: DateTime(2045),
    );
    if (picked != null && mounted) {
      onPicked(
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}',
      );
    }
  }

  Future<void> _handleSubmit(List<FinancialAccount> accounts, String preferredCurrency) async {
    final name = _nameCtrl.text.trim();
    final parsedBase = double.tryParse(_baseCtrl.text.trim()) ?? 0.0;
    final parsedDiscount = (double.tryParse(_discountCtrl.text.trim()) ?? 0.0).clamp(0.0, double.infinity);
    final netCycleAmount = (parsedBase - parsedDiscount).clamp(0.0, double.infinity);
    final parsedMonths = (int.tryParse(_monthsCtrl.text.trim()) ?? 1).clamp(1, 999);

    if (name.isEmpty) {
      setState(() => _formError = 'Enter a service or deal name.');
      return;
    }
    if (netCycleAmount <= 0) {
      setState(() => _formError = 'Net payable amount must be greater than zero.');
      return;
    }
    if (_dueDate.isEmpty) {
      setState(() => _formError = 'Select a due date.');
      return;
    }

    setState(() {
      _formError = null;
      _isSaving = true;
    });

    final selectedAcc = accounts.where((a) => a.id == _accountId).firstOrNull;
    final existingBill = widget.billToEdit;
    final existingMeta = existingBill != null
        ? (FinanceCustomMetaStore.getBillExtendedMeta(existingBill.id).startedAt != null
            ? FinanceCustomMetaStore.getBillExtendedMeta(existingBill.id)
            : FinanceCustomMetaStore.getBillExtendedMeta(existingBill.name))
        : const BillExtendedMeta();

    final prevHistory = existingMeta.priceHistory;
    final List<BillPricePoint> nextHistory;
    if (existingBill != null && existingBill.amount != netCycleAmount) {
      nextHistory = [
        ...prevHistory,
        BillPricePoint(
          date: _todayIso(),
          price: netCycleAmount,
          note: 'Updated from ${existingBill.amount}',
        ),
      ];
    } else if (prevHistory.isNotEmpty) {
      nextHistory = prevHistory;
    } else {
      nextHistory = [
        BillPricePoint(
          date: _startedAt.isNotEmpty ? _startedAt : _todayIso(),
          price: netCycleAmount,
          note: 'Initial price',
        ),
      ];
    }

    final notesText = _notesCtrl.text.trim();
    final meta = BillExtendedMeta(
      accountId: selectedAcc?.id,
      accountName: selectedAcc?.name,
      accountColor: selectedAcc?.colorHex,
      reminderDays: int.tryParse(_reminderDays) ?? 3,
      notes: notesText.isEmpty ? null : notesText,
      startedAt: _startedAt.isNotEmpty ? _startedAt : _todayIso(),
      durationMonths: parsedMonths,
      baseAmount: parsedBase,
      discountAmount: parsedDiscount,
      priceHistory: nextHistory,
      monthlyPayments: existingMeta.monthlyPayments,
    );

    try {
      final notifier = ref.read(billsProvider.notifier);
      final payload = {
        'name': name,
        'amount': netCycleAmount,
        'category': _category.trim().isEmpty ? 'Subscriptions & Software' : _category.trim(),
        'recurrencePeriod': _recurrencePeriod,
        'dueDate': _dueDate,
        'autoPay': _autoPay,
      };

      if (_isEditing && existingBill != null) {
        await notifier.updateBill(existingBill.id, payload);
        await FinanceCustomMetaStore.saveBillExtendedMeta(existingBill.id, meta);
        await FinanceCustomMetaStore.saveBillExtendedMeta(name, meta);
      } else {
        final created = await notifier.createBill(payload);
        if (created.id.isNotEmpty) {
          await FinanceCustomMetaStore.saveBillExtendedMeta(created.id, meta);
        }
        await FinanceCustomMetaStore.saveBillExtendedMeta(name, meta);
      }
      ref.read(financeMetaVersionProvider.notifier).state++;

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Deal / bill updated · $name (${formatFinanceCurrency(netCycleAmount, preferredCurrency)})'
                : 'Deal / bill saved · $name (${parsedMonths}m plan)',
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
    ref.watch(financeMetaVersionProvider);
    final preferredCurrency = ref.watch(financeCurrencyProvider);
    final accounts = ref.watch(accountsProvider).valueOrNull ?? [];
    final categoryOptions = _buildCategoryOptions();

    if (_accountId == null && accounts.isNotEmpty) {
      final defAcc = accounts.where((a) => a.name.toLowerCase().contains('cash')).firstOrNull ??
          accounts.where((a) => a.currency.toUpperCase() == preferredCurrency.toUpperCase()).firstOrNull ??
          accounts.first;
      _accountId = defAcc.id;
    }

    final parsedBase = double.tryParse(_baseCtrl.text.trim()) ?? 0.0;
    final parsedDiscount = (double.tryParse(_discountCtrl.text.trim()) ?? 0.0).clamp(0.0, double.infinity);
    final netCycleAmount = (parsedBase - parsedDiscount).clamp(0.0, double.infinity);
    final parsedMonths = (int.tryParse(_monthsCtrl.text.trim()) ?? 1).clamp(1, 999);
    final projectedOverall = netCycleAmount * parsedMonths;
    final totalSavings = parsedDiscount * parsedMonths;

    return FinanceModalSheet(
      title: _isEditing ? 'Edit Bill / Subscription Deal' : 'Add Bill / Subscription Deal',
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
            label: _isSaving ? 'Saving...' : _isEditing ? 'Update Deal' : 'Save Deal',
            leadingIcon: _isEditing ? LucideIcons.check : LucideIcons.plus,
            variant: 'primary',
            loading: _isSaving,
            onPressed: _isSaving ? null : () => _handleSubmit(accounts, preferredCurrency),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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

          // Service / Deal name + Category
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Service / Deal name'),
                    TextField(
                      controller: _nameCtrl,
                      style: TextStyle(fontSize: 13, color: c.textPrimary),
                      decoration: const InputDecoration(hintText: 'e.g. Netflix, Wi-Fi, Gym'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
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
                          value: categoryOptions.contains(_category) ? _category : categoryOptions.first,
                          isExpanded: true,
                          dropdownColor: c.bgPrimary,
                          style: TextStyle(fontSize: 12, color: c.textPrimary),
                          icon: Icon(LucideIcons.chevronDown, size: 14, color: c.textSecondary),
                          items: categoryOptions
                              .map((cat) => DropdownMenuItem(
                                    value: cat,
                                    child: Text(cat, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _category = v);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Pricing & Discount box
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.bgSecondary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.separator),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Base Price'),
                          TextField(
                            controller: _baseCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (_) => setState(() {}),
                            style: FinanceTypography.mono(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary),
                            decoration: InputDecoration(fillColor: c.bgPrimary, hintText: '1500'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('Discount (optional)'),
                          TextField(
                            controller: _discountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            onChanged: (_) => setState(() {}),
                            style: FinanceTypography.mono(fontSize: 14, color: c.textPrimary),
                            decoration: InputDecoration(fillColor: c.bgPrimary, hintText: '0'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (parsedBase > 0) ...[
                  const SizedBox(height: 10),
                  Divider(height: 1, color: c.separator),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text.rich(
                          TextSpan(
                            text: 'Net per cycle: ',
                            style: TextStyle(fontSize: 11, color: c.textSecondary),
                            children: [
                              TextSpan(
                                text: formatFinanceCurrency(netCycleAmount, preferredCurrency),
                                style: FinanceTypography.mono(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          '${parsedMonths}m total: ${formatFinanceCurrency(projectedOverall, preferredCurrency)}'
                          '${totalSavings > 0 ? ' (Save ${formatFinanceCurrency(totalSavings, preferredCurrency)})' : ''}',
                          textAlign: TextAlign.end,
                          style: FinanceTypography.mono(fontSize: 11, fontWeight: FontWeight.w600, color: c.emerald),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Started on + Plan duration (months)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Started on'),
                    InkWell(
                      onTap: () => _pickDate(_startedAt, (v) => setState(() => _startedAt = v)),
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
                            Text(_startedAt, style: FinanceTypography.mono(fontSize: 12, color: c.textPrimary)),
                            Icon(LucideIcons.calendar, size: 14, color: c.textSecondary),
                          ],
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
                    const FieldLabel('Plan duration (months)'),
                    TextField(
                      controller: _monthsCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      style: FinanceTypography.mono(fontSize: 14, color: c.textPrimary),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),
          Row(
            children: _durationPresets.map((m) {
              final active = (int.tryParse(_monthsCtrl.text.trim()) ?? 0) == m;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: m == 12 ? 0 : 6),
                  child: TdPressable(
                    onTap: () => setState(() => _monthsCtrl.text = '$m'),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active ? c.rose : c.bgSecondary,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: active ? Colors.transparent : c.separator),
                      ),
                      child: Text(
                        '$m ${m == 1 ? 'mo' : 'mos'}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: active ? Colors.white : c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 12),

          // Pay from Wallet
          const FieldLabel('Pay from Wallet'),
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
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
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(color: acc.color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            acc.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.textPrimary),
                          ),
                        ),
                        Text(
                          formatFinanceCurrency(acc.currentBalance, acc.currency),
                          style: FinanceTypography.mono(fontSize: 11, color: c.textSecondary),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: (v) => setState(() => _accountId = v),
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Cycle + Next due date
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Cycle'),
                    Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: c.bgTertiary,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.borderButton),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: const ['monthly', 'weekly', 'yearly'].contains(_recurrencePeriod)
                              ? _recurrencePeriod
                              : 'monthly',
                          isExpanded: true,
                          dropdownColor: c.bgPrimary,
                          style: TextStyle(fontSize: 13, color: c.textPrimary),
                          icon: Icon(LucideIcons.chevronDown, size: 14, color: c.textSecondary),
                          items: const [
                            DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                            DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
                            DropdownMenuItem(value: 'yearly', child: Text('Yearly')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _recurrencePeriod = v);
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
                    const FieldLabel('Next due date'),
                    InkWell(
                      onTap: () => _pickDate(_dueDate, (v) => setState(() => _dueDate = v)),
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
                            Text(_dueDate, style: FinanceTypography.mono(fontSize: 12, color: c.textPrimary)),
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

          InkWell(
            onTap: () => setState(() => _autoPay = !_autoPay),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.separator),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: Checkbox(
                      value: _autoPay,
                      activeColor: c.accent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      onChanged: (v) => setState(() => _autoPay = v ?? false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Automatic renewal (Auto-Pay)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.textSecondary),
                  ),
                ],
              ),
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
                  _showAdvanced ? 'Hide reminder & notes' : 'Reminder lead time & notes (optional)',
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
                    const FieldLabel('Remind before due date'),
                    Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: c.bgPrimary,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: c.borderButton),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: const ['1', '3', '7'].contains(_reminderDays)
                              ? _reminderDays
                              : '3',
                          isExpanded: true,
                          dropdownColor: c.bgPrimary,
                          style: TextStyle(fontSize: 13, color: c.textPrimary),
                          icon: Icon(LucideIcons.chevronDown, size: 14, color: c.textSecondary),
                          items: const [
                            DropdownMenuItem(value: '1', child: Text('1 day before')),
                            DropdownMenuItem(value: '3', child: Text('3 days before')),
                            DropdownMenuItem(value: '7', child: Text('7 days before')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _reminderDays = v);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    const FieldLabel('Deal or billing note'),
                    TextField(
                      controller: _notesCtrl,
                      style: TextStyle(fontSize: 13, color: c.textPrimary),
                      decoration: InputDecoration(
                        fillColor: c.bgPrimary,
                        hintText: 'e.g. Family UHD plan, 10% promo for 6 months',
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
