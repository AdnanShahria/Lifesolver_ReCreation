import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/financial_account.dart';
import '../models/loan.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_custom_meta.dart';
import '../widgets/finance_ui_primitives.dart';

class LoanSheet extends ConsumerStatefulWidget {
  final LoanModel? loanToEdit;

  const LoanSheet({
    super.key,
    this.loanToEdit,
  });

  static Future<void> show(
    BuildContext context, {
    LoanModel? loanToEdit,
  }) {
    return FinanceModalSheet.show(
      context,
      builder: (_) => LoanSheet(loanToEdit: loanToEdit),
    );
  }

  @override
  ConsumerState<LoanSheet> createState() => _LoanSheetState();
}

class _LoanSheetState extends ConsumerState<LoanSheet> {
  final _personCtrl = TextEditingController();
  final _principalCtrl = TextEditingController();
  final _interestCtrl = TextEditingController(text: '0');
  final _contactCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String _type = 'given';
  String _installmentSchedule = 'one_time';
  String? _accountId;
  String _priority = 'normal';
  String _dueDate = '';
  bool _showOptional = false;
  bool _isSaving = false;
  String? _formError;

  bool get _isEditing => widget.loanToEdit != null;

  @override
  void initState() {
    super.initState();
    final l = widget.loanToEdit;
    if (l != null) {
      _type = l.type == 'taken' ? 'taken' : 'given';
      _personCtrl.text = l.personName;
      _principalCtrl.text = l.principalAmount == l.principalAmount.roundToDouble()
          ? l.principalAmount.toStringAsFixed(0)
          : l.principalAmount.toStringAsFixed(2);
      _interestCtrl.text = l.interestRate == l.interestRate.roundToDouble()
          ? l.interestRate.toStringAsFixed(0)
          : l.interestRate.toStringAsFixed(2);
      _contactCtrl.text = l.contactInfo ?? '';
      _dueDate = l.dueDate ?? '';
      _notesCtrl.text = l.notes ?? '';

      final byId = FinanceCustomMetaStore.getLoanExtendedMeta(l.id);
      final meta = byId.installmentSchedule != null
          ? byId
          : FinanceCustomMetaStore.getLoanExtendedMeta(l.personName);
      _installmentSchedule = meta.installmentSchedule ?? 'one_time';
      _accountId = meta.accountId;
      _priority = meta.priority ?? 'normal';
      _showOptional = l.interestRate > 0 ||
          (l.contactInfo?.isNotEmpty ?? false) ||
          (l.dueDate?.isNotEmpty ?? false) ||
          (l.notes?.isNotEmpty ?? false);
    }
  }

  @override
  void dispose() {
    _personCtrl.dispose();
    _principalCtrl.dispose();
    _interestCtrl.dispose();
    _contactCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final parsed = _dueDate.isNotEmpty ? DateTime.tryParse(_dueDate) : null;
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed ?? DateTime.now(),
      firstDate: DateTime(2018),
      lastDate: DateTime(2045),
    );
    if (picked != null && mounted) {
      setState(() {
        _dueDate =
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _handleSubmit(List<FinancialAccount> accounts) async {
    final personName = _personCtrl.text.trim();
    final numAmount = double.tryParse(_principalCtrl.text.trim());
    if (personName.isEmpty) {
      setState(() => _formError = 'Enter a person name.');
      return;
    }
    if (numAmount == null || numAmount <= 0) {
      setState(() => _formError = 'Enter a valid loan amount.');
      return;
    }

    setState(() {
      _formError = null;
      _isSaving = true;
    });

    final selectedAcc = accounts.where((a) => a.id == _accountId).firstOrNull;
    final contact = _contactCtrl.text.trim();
    final notesText = _notesCtrl.text.trim();
    final rate = double.tryParse(_interestCtrl.text.trim()) ?? 0.0;

    final meta = LoanExtendedMeta(
      installmentSchedule: _installmentSchedule,
      accountId: selectedAcc?.id,
      accountName: selectedAcc?.name,
      priority: _priority,
    );

    try {
      final notifier = ref.read(loansProvider.notifier);
      final payload = {
        'type': _type,
        'personName': personName,
        'contactInfo': contact.isEmpty ? null : contact,
        'principalAmount': numAmount,
        'interestRate': rate,
        'dueDate': _dueDate.isEmpty ? null : _dueDate,
        'notes': notesText.isEmpty ? null : notesText,
      };

      if (_isEditing && widget.loanToEdit != null) {
        await notifier.updateLoan(widget.loanToEdit!.id, payload);
        await FinanceCustomMetaStore.saveLoanExtendedMeta(widget.loanToEdit!.id, meta);
        await FinanceCustomMetaStore.saveLoanExtendedMeta(personName, meta);
      } else {
        final created = await notifier.createLoan(payload);
        if (created.id.isNotEmpty) {
          await FinanceCustomMetaStore.saveLoanExtendedMeta(created.id, meta);
        }
        await FinanceCustomMetaStore.saveLoanExtendedMeta(personName, meta);
      }
      ref.read(financeMetaVersionProvider.notifier).state++;

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Loan record updated: $personName'
                : '${_type == 'given' ? 'Lent loan recorded' : 'Borrowed loan recorded'}: $personName',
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
    final accounts = ref.watch(accountsProvider).valueOrNull ?? [];
    if (_accountId == null && accounts.isNotEmpty) {
      _accountId = accounts.first.id;
    }

    return FinanceModalSheet(
      title: _isEditing ? 'Edit Loan / Debt' : 'Record Loan / Debt',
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
            label: _isSaving ? 'Saving...' : _isEditing ? 'Update Loan' : 'Save Loan',
            leadingIcon: _isEditing ? LucideIcons.check : LucideIcons.plus,
            variant: 'primary',
            loading: _isSaving,
            onPressed: _isSaving ? null : () => _handleSubmit(accounts),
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

          BoardSegmentedControl<String>(
            value: _type,
            height: 40,
            items: [
              (value: 'given', label: 'I Lent Out', icon: LucideIcons.arrowDownLeft, activeColor: c.emerald),
              (value: 'taken', label: 'I Borrowed', icon: LucideIcons.arrowUpRight, activeColor: c.rose),
            ],
            onChanged: (v) => setState(() => _type = v),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FieldLabel(_type == 'given' ? 'Borrower name' : 'Lender name'),
                    TextField(
                      controller: _personCtrl,
                      style: TextStyle(fontSize: 13, color: c.textPrimary),
                      decoration: const InputDecoration(hintText: 'e.g. David Miller, Sarah Lin'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Principal amount'),
                    TextField(
                      controller: _principalCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: FinanceTypography.mono(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary),
                      decoration: const InputDecoration(hintText: '1000.00'),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          GestureDetector(
            onTap: () => setState(() => _showOptional = !_showOptional),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _showOptional ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                  size: 16,
                  color: c.accent,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    _showOptional
                        ? 'Hide advanced loan options'
                        : 'Interest, schedule, wallet, due date & notes (optional)',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.accent),
                  ),
                ),
              ],
            ),
          ),

          TdSectionCollapse(
            expanded: _showOptional,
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
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const FieldLabel('Interest rate (%)'),
                              TextField(
                                controller: _interestCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: FinanceTypography.mono(fontSize: 13, color: c.textPrimary),
                                decoration: InputDecoration(fillColor: c.bgPrimary, hintText: '0'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const FieldLabel('Repayment plan'),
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
                                    value: _installmentSchedule,
                                    isExpanded: true,
                                    dropdownColor: c.bgPrimary,
                                    style: TextStyle(fontSize: 12, color: c.textPrimary),
                                    icon: Icon(LucideIcons.chevronDown, size: 14, color: c.textSecondary),
                                    items: const [
                                      DropdownMenuItem(value: 'one_time', child: Text('One-time')),
                                      DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
                                      DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) setState(() => _installmentSchedule = v);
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

                    FieldLabel(_type == 'given' ? 'Lent from wallet' : 'Received into wallet'),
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
                          value: accounts.any((a) => a.id == _accountId) ? _accountId : null,
                          isExpanded: true,
                          dropdownColor: c.bgPrimary,
                          style: TextStyle(fontSize: 12, color: c.textPrimary),
                          icon: Icon(LucideIcons.chevronDown, size: 14, color: c.textSecondary),
                          items: accounts
                              .map((acc) => DropdownMenuItem(
                                    value: acc.id,
                                    child: Text(
                                      '${acc.name} (${acc.currency})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ))
                              .toList(),
                          onChanged: (v) => setState(() => _accountId = v),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    const FieldLabel('Priority'),
                    BoardSegmentedControl<String>(
                      value: _priority,
                      items: const [
                        (value: 'normal', label: 'Normal', icon: null, activeColor: null),
                        (value: 'urgent', label: 'Urgent', icon: null, activeColor: null),
                      ],
                      onChanged: (v) => setState(() => _priority = v),
                    ),
                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const FieldLabel('Contact phone or email'),
                              TextField(
                                controller: _contactCtrl,
                                style: TextStyle(fontSize: 12, color: c.textPrimary),
                                decoration: InputDecoration(fillColor: c.bgPrimary, hintText: '+1 555-0192'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const FieldLabel('Settlement due date'),
                              InkWell(
                                onTap: _pickDueDate,
                                borderRadius: BorderRadius.circular(10),
                                child: Container(
                                  height: 44,
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  decoration: BoxDecoration(
                                    color: c.bgPrimary,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: c.borderButton),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _dueDate.isEmpty ? 'Select date' : _dueDate,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: _dueDate.isEmpty
                                              ? TextStyle(fontSize: 12, color: c.textTertiary)
                                              : FinanceTypography.mono(fontSize: 12, color: c.textPrimary),
                                        ),
                                      ),
                                      if (_dueDate.isNotEmpty)
                                        GestureDetector(
                                          onTap: () => setState(() => _dueDate = ''),
                                          child: Padding(
                                            padding: const EdgeInsets.only(right: 4),
                                            child: Icon(LucideIcons.x, size: 13, color: c.textTertiary),
                                          ),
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

                    const FieldLabel('Agreement notes'),
                    TextField(
                      controller: _notesCtrl,
                      style: TextStyle(fontSize: 13, color: c.textPrimary),
                      decoration: InputDecoration(
                        fillColor: c.bgPrimary,
                        hintText: 'e.g. Zero-interest loan for laptop',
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
