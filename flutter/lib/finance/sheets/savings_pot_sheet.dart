import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/savings_pot.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../widgets/finance_ui_primitives.dart';

class SavingsPotSheet extends ConsumerStatefulWidget {
  final SavingsPot? potToEdit;

  const SavingsPotSheet({
    super.key,
    this.potToEdit,
  });

  static Future<void> show(
    BuildContext context, {
    SavingsPot? potToEdit,
  }) {
    return FinanceModalSheet.show(
      context,
      builder: (_) => SavingsPotSheet(potToEdit: potToEdit),
    );
  }

  @override
  ConsumerState<SavingsPotSheet> createState() => _SavingsPotSheetState();
}

class _SavingsPotSheetState extends ConsumerState<SavingsPotSheet> {
  final _nameCtrl = TextEditingController();
  final _targetCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController(text: 'Emergency Fund');

  String _deadlineDate = '';
  String _isSpecial = '0';
  bool _isSaving = false;
  String? _formError;

  bool get _isEditing => widget.potToEdit != null;

  @override
  void initState() {
    super.initState();
    final pot = widget.potToEdit;
    if (pot != null) {
      _nameCtrl.text = pot.name;
      _targetCtrl.text = pot.targetAmount == pot.targetAmount.roundToDouble()
          ? pot.targetAmount.toStringAsFixed(0)
          : pot.targetAmount.toStringAsFixed(2);
      _categoryCtrl.text = pot.category ?? 'Emergency Fund';
      _deadlineDate = pot.deadlineDate ?? '';
      _isSpecial = '${pot.isSpecial}';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    _categoryCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTargetDate() async {
    final parsed = _deadlineDate.isNotEmpty ? DateTime.tryParse(_deadlineDate) : null;
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: parsed ?? now,
      firstDate: DateTime(2018),
      lastDate: DateTime(2045),
    );
    if (picked != null && mounted) {
      setState(() {
        _deadlineDate =
            '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _handleSubmit() async {
    final name = _nameCtrl.text.trim();
    final numAmount = double.tryParse(_targetCtrl.text.trim());
    if (name.isEmpty) {
      setState(() => _formError = 'Enter a pot name.');
      return;
    }
    if (numAmount == null || numAmount <= 0) {
      setState(() => _formError = 'Enter a valid target amount.');
      return;
    }

    final cat = _categoryCtrl.text.trim().isEmpty ? 'Savings' : _categoryCtrl.text.trim();
    final specialInt = int.tryParse(_isSpecial) ?? 0;

    setState(() {
      _formError = null;
      _isSaving = true;
    });

    try {
      final notifier = ref.read(savingsProvider.notifier);
      final payload = {
        'name': name,
        'targetAmount': numAmount,
        'category': cat,
        'deadlineDate': _deadlineDate.isEmpty ? null : _deadlineDate,
        'isSpecial': specialInt,
      };

      if (_isEditing && widget.potToEdit != null) {
        await notifier.updatePot(widget.potToEdit!.id, payload);
      } else {
        await notifier.createPot(payload);
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text('${_isEditing ? 'Savings pot updated' : 'Savings pot created'}: $name'),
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

    return FinanceModalSheet(
      title: _isEditing ? 'Edit Savings Pot' : 'New Savings Pot',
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
            label: _isSaving ? 'Saving...' : _isEditing ? 'Update Pot' : 'Create Pot',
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

          const FieldLabel('Goal or pot name'),
          TextField(
            controller: _nameCtrl,
            style: TextStyle(fontSize: 13, color: c.textPrimary),
            decoration: const InputDecoration(hintText: 'e.g. 6-Month Emergency Runway'),
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Target goal'),
                    TextField(
                      controller: _targetCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      style: FinanceTypography.mono(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary),
                      decoration: const InputDecoration(hintText: '10000.00'),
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
                    TextField(
                      controller: _categoryCtrl,
                      style: TextStyle(fontSize: 13, color: c.textPrimary),
                      decoration: const InputDecoration(hintText: 'e.g. Emergency, Travel'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Target date (optional)'),
                    InkWell(
                      onTap: _pickTargetDate,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: c.bgTertiary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.borderButton),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _deadlineDate.isEmpty ? 'Select date' : _deadlineDate,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: _deadlineDate.isEmpty
                                    ? TextStyle(fontSize: 12, color: c.textTertiary)
                                    : FinanceTypography.mono(fontSize: 12, color: c.textPrimary),
                              ),
                            ),
                            if (_deadlineDate.isNotEmpty)
                              GestureDetector(
                                onTap: () => setState(() => _deadlineDate = ''),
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
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Vault type'),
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
                          value: _isSpecial,
                          isExpanded: true,
                          dropdownColor: c.bgPrimary,
                          style: TextStyle(fontSize: 12, color: c.textPrimary),
                          icon: Icon(LucideIcons.chevronDown, size: 14, color: c.textSecondary),
                          items: const [
                            DropdownMenuItem(
                              value: '0',
                              child: Text('Liquid Reserve (Regular)', overflow: TextOverflow.ellipsis),
                            ),
                            DropdownMenuItem(
                              value: '1',
                              child: Text('Capital Vault (Special)', overflow: TextOverflow.ellipsis),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _isSpecial = v);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
