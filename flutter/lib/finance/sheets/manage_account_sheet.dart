import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';

class ManageAccountSheet extends ConsumerStatefulWidget {
  final FinancialAccount? accountToEdit;
  final String? initialType;
  final String? initialSubtype;

  const ManageAccountSheet({
    super.key,
    this.accountToEdit,
    this.initialType,
    this.initialSubtype,
  });

  static Future<void> show(
    BuildContext context, {
    FinancialAccount? account,
    String? initialType,
    String? initialSubtype,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: CyberNoirTheme.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => ManageAccountSheet(
        accountToEdit: account,
        initialType: initialType,
        initialSubtype: initialSubtype,
      ),
    );
  }

  @override
  ConsumerState<ManageAccountSheet> createState() => _ManageAccountSheetState();
}

class _ManageAccountSheetState extends ConsumerState<ManageAccountSheet> {
  final _nameController = TextEditingController();
  final _balanceController = TextEditingController();

  // Credit Card fields
  final _creditLimitController = TextEditingController();
  final _statementBalanceController = TextEditingController();
  final _minimumDueController = TextEditingController();
  final _unbilledController = TextEditingController();

  // FDR / DPS fields
  final _interestRateController = TextEditingController();
  final _maturityAmountController = TextEditingController();
  final _monthlyInstallmentController = TextEditingController();
  final _paidInstallmentsController = TextEditingController();
  final _totalInstallmentsController = TextEditingController();

  String _type = 'bank';
  String? _subtype;
  String _currency = 'BDT';
  String _colorHex = '#10B981';
  DateTime? _dueDate;
  DateTime? _maturityDate;

  static const List<Map<String, dynamic>> _typeOptions = [
    {'type': 'bank', 'label': 'Bank Account', 'icon': LucideIcons.landmark, 'color': '#1D4ED8', 'curr': 'BDT'},
    {'type': 'mobile_wallet', 'subtype': 'bkash', 'label': 'bKash Wallet', 'icon': LucideIcons.smartphone, 'color': '#BE123C', 'curr': 'BDT'},
    {'type': 'mobile_wallet', 'subtype': 'nagad', 'label': 'Nagad Wallet', 'icon': LucideIcons.smartphone, 'color': '#EA580C', 'curr': 'BDT'},
    {'type': 'cash', 'label': 'Cash', 'icon': LucideIcons.banknote, 'color': '#059669', 'curr': 'BDT'},
    {'type': 'credit_card', 'label': 'Credit Card', 'icon': LucideIcons.creditCard, 'color': '#1E293B', 'curr': 'BDT'},
    {'type': 'savings', 'subtype': 'fdr', 'label': 'Fixed Deposit (FDR)', 'icon': LucideIcons.lock, 'color': '#0F766E', 'curr': 'BDT'},
    {'type': 'savings', 'subtype': 'dps', 'label': 'DPS Savings', 'icon': LucideIcons.piggyBank, 'color': '#7C3AED', 'curr': 'BDT'},
    {'type': 'online_wallet', 'subtype': 'paypal', 'label': 'PayPal USD', 'icon': LucideIcons.globe, 'color': '#0284C7', 'curr': 'USD'},
    {'type': 'crypto', 'label': 'Crypto / Web3', 'icon': LucideIcons.coins, 'color': '#F59E0B', 'curr': 'USDT'},
  ];

  static const List<String> _colors = [
    '#0F766E',
    '#10B981',
    '#1D4ED8',
    '#7C3AED',
    '#BE123C',
    '#1E293B',
    '#F59E0B',
    '#06B6D4',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.accountToEdit != null) {
      final a = widget.accountToEdit!;
      _nameController.text = a.name;
      _balanceController.text = a.currentBalance.toStringAsFixed(0);
      _type = a.type;
      _subtype = a.subtype;
      _currency = a.currency;
      _colorHex = a.colorHex;
      _dueDate = a.dueDate;
      _maturityDate = a.maturityDate;
      if (a.creditLimit != null) _creditLimitController.text = a.creditLimit!.toStringAsFixed(0);
      if (a.statementBalance != null) _statementBalanceController.text = a.statementBalance!.toStringAsFixed(0);
      if (a.minimumDue != null) _minimumDueController.text = a.minimumDue!.toStringAsFixed(0);
      if (a.unbilledAmount != null) _unbilledController.text = a.unbilledAmount!.toStringAsFixed(0);
      if (a.interestRate != null) _interestRateController.text = a.interestRate!.toStringAsFixed(1);
      if (a.maturityAmount != null) _maturityAmountController.text = a.maturityAmount!.toStringAsFixed(0);
      if (a.monthlyInstallment != null) _monthlyInstallmentController.text = a.monthlyInstallment!.toStringAsFixed(0);
      if (a.paidInstallments != null) _paidInstallmentsController.text = a.paidInstallments.toString();
      if (a.totalInstallments != null) _totalInstallmentsController.text = a.totalInstallments.toString();
    } else if (widget.initialType != null) {
      _type = widget.initialType!;
      _subtype = widget.initialSubtype;
      final match = _typeOptions.where((o) => o['type'] == _type && o['subtype'] == _subtype).firstOrNull;
      if (match != null) {
        _colorHex = match['color'] as String;
        if (match['curr'] != null) _currency = match['curr'] as String;
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    _creditLimitController.dispose();
    _statementBalanceController.dispose();
    _minimumDueController.dispose();
    _unbilledController.dispose();
    _interestRateController.dispose();
    _maturityAmountController.dispose();
    _monthlyInstallmentController.dispose();
    _paidInstallmentsController.dispose();
    _totalInstallmentsController.dispose();
    super.dispose();
  }

  bool get _isCard => _type == 'credit_card';
  bool get _isFdr => (_subtype ?? '').toLowerCase() == 'fdr';
  bool get _isDps => (_subtype ?? '').toLowerCase() == 'dps';

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.accountToEdit != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isEditing ? 'Edit Account' : 'Add Financial Account',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: CyberNoirTheme.textPrimary),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x, size: 20, color: CyberNoirTheme.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 14),

            const Text(
              'CHOOSE ACCOUNT TYPE',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: CyberNoirTheme.textSecondary),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _typeOptions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final opt = _typeOptions[idx];
                  final isSel = _type == opt['type'] && _subtype == opt['subtype'];
                  return InkWell(
                    onTap: () {
                      setState(() {
                        _type = opt['type'] as String;
                        _subtype = opt['subtype'] as String?;
                        _colorHex = opt['color'] as String;
                        if (opt['curr'] != null) {
                          _currency = opt['curr'] as String;
                        }
                        if (!isEditing && _nameController.text.isEmpty) {
                          _nameController.text = opt['label'] as String;
                        }
                      });
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isSel ? CyberNoirTheme.emeraldGreen : CyberNoirTheme.surfaceCardElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSel ? CyberNoirTheme.emeraldGreen : Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            opt['icon'] as IconData,
                            size: 14,
                            color: isSel ? Colors.black : CyberNoirTheme.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            opt['label'] as String,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                              color: isSel ? Colors.black : CyberNoirTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            TextField(
              controller: _nameController,
              style: const TextStyle(fontSize: 14, color: CyberNoirTheme.textPrimary),
              decoration: _fieldDecoration(
                label: 'Account Name',
                hint: 'e.g. bKash, CityBank Visa, DBBL FDR',
              ),
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _balanceController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                    decoration: _fieldDecoration(
                      label: _isCard
                          ? 'Outstanding Due'
                          : (_isFdr ? 'Principal Amount' : (isEditing ? 'Current Balance' : 'Starting Balance')),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: CyberNoirTheme.surfaceCardElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _currency,
                        isExpanded: true,
                        dropdownColor: CyberNoirTheme.surfaceCardElevated,
                        items: ['BDT', 'USD', 'EUR', 'GBP', 'INR', 'USDT'].map((c) {
                          return DropdownMenuItem<String>(
                            value: c,
                            child: Text(c, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => _currency = val);
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Conditional Metadata Fields (Transitions.dev smooth size transition)
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: const Cubic(0.16, 1, 0.3, 1),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_isCard) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _creditLimitController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _fieldDecoration(label: 'Credit Limit'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _statementBalanceController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _fieldDecoration(label: 'Statement Balance'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _minimumDueController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _fieldDecoration(label: 'Minimum Due'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _unbilledController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _fieldDecoration(label: 'Unbilled Amount'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildDateTile(
                      label: 'Payment Due Date',
                      date: _dueDate,
                      onPick: (picked) => setState(() => _dueDate = picked),
                    ),
                  ],
                  if (_isFdr) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _interestRateController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _fieldDecoration(label: 'Interest Rate (%)'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _maturityAmountController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _fieldDecoration(label: 'Maturity Amount'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildDateTile(
                      label: 'Maturity Date',
                      date: _maturityDate,
                      onPick: (picked) => setState(() => _maturityDate = picked),
                    ),
                  ],
                  if (_isDps) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _monthlyInstallmentController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _fieldDecoration(label: 'Monthly Installment'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _maturityAmountController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: _fieldDecoration(label: 'Projected Maturity'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _paidInstallmentsController,
                            keyboardType: TextInputType.number,
                            decoration: _fieldDecoration(label: 'Paid Count'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _totalInstallmentsController,
                            keyboardType: TextInputType.number,
                            decoration: _fieldDecoration(label: 'Total Installments'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildDateTile(
                      label: 'Next Installment Date',
                      date: _dueDate,
                      onPick: (picked) => setState(() => _dueDate = picked),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            const Text(
              'ACCOUNT COLOR THEME',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: CyberNoirTheme.textSecondary),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: _colors.map((hex) {
                final isSelected = _colorHex.toUpperCase() == hex.toUpperCase();
                final c = Color(int.parse('FF${hex.replaceAll('#', '')}', radix: 16));
                return InkWell(
                  onTap: () => setState(() => _colorHex = hex),
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? Colors.white : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _handleSubmit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: CyberNoirTheme.emeraldGreen,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: Text(
                  isEditing ? 'Save Changes' : 'Create Account',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration({required String label, String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: CyberNoirTheme.textSecondary, fontSize: 13),
      filled: true,
      fillColor: CyberNoirTheme.surfaceCardElevated,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
    );
  }

  Widget _buildDateTile({
    required String label,
    required DateTime? date,
    required ValueChanged<DateTime> onPick,
  }) {
    final text = date != null ? DateFormat('dd MMM yyyy').format(date) : 'Select date';
    return InkWell(
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: date ?? now,
          firstDate: DateTime(now.year - 2),
          lastDate: DateTime(now.year + 15),
        );
        if (picked != null) onPick(picked);
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: CyberNoirTheme.surfaceCardElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontSize: 13, color: CyberNoirTheme.textSecondary)),
            Row(
              children: [
                Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: CyberNoirTheme.textPrimary)),
                const SizedBox(width: 8),
                const Icon(LucideIcons.calendar, size: 15, color: CyberNoirTheme.emeraldGreen),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _handleSubmit() {
    final name = _nameController.text.trim();
    final balance = double.tryParse(_balanceController.text.trim()) ?? 0.0;
    if (name.isEmpty) return;

    final creditLimit = double.tryParse(_creditLimitController.text.trim());
    final statementBalance = double.tryParse(_statementBalanceController.text.trim());
    final minimumDue = double.tryParse(_minimumDueController.text.trim());
    final unbilledAmount = double.tryParse(_unbilledController.text.trim());
    final interestRate = double.tryParse(_interestRateController.text.trim());
    final maturityAmount = double.tryParse(_maturityAmountController.text.trim());
    final monthlyInstallment = double.tryParse(_monthlyInstallmentController.text.trim());
    final paidInstallments = int.tryParse(_paidInstallmentsController.text.trim());
    final totalInstallments = int.tryParse(_totalInstallmentsController.text.trim());

    if (widget.accountToEdit != null) {
      final updated = widget.accountToEdit!.copyWith(
        name: name,
        type: _type,
        subtype: _subtype,
        currency: _currency,
        currentBalance: balance,
        creditLimit: creditLimit,
        statementBalance: statementBalance,
        minimumDue: minimumDue,
        unbilledAmount: unbilledAmount,
        dueDate: _dueDate,
        interestRate: interestRate,
        maturityAmount: maturityAmount,
        maturityDate: _maturityDate,
        monthlyInstallment: monthlyInstallment,
        paidInstallments: paidInstallments,
        totalInstallments: totalInstallments,
        colorHex: _colorHex,
      );
      ref.read(accountsProvider.notifier).updateAccount(updated);
    } else {
      ref.read(accountsProvider.notifier).addAccount({
        'id': 'acc_${DateTime.now().millisecondsSinceEpoch}',
        'name': name,
        'type': _type,
        'subtype': _subtype,
        'currency': _currency,
        'currentBalance': balance,
        'initialBalance': balance,
        if (creditLimit != null) 'creditLimit': creditLimit,
        if (statementBalance != null) 'statementBalance': statementBalance,
        if (minimumDue != null) 'minimumDue': minimumDue,
        if (unbilledAmount != null) 'unbilledAmount': unbilledAmount,
        if (_dueDate != null) 'dueDate': _dueDate!.toIso8601String(),
        if (interestRate != null) 'interestRate': interestRate,
        if (maturityAmount != null) 'maturityAmount': maturityAmount,
        if (_maturityDate != null) 'maturityDate': _maturityDate!.toIso8601String(),
        if (monthlyInstallment != null) 'monthlyInstallment': monthlyInstallment,
        if (paidInstallments != null) 'paidInstallments': paidInstallments,
        if (totalInstallments != null) 'totalInstallments': totalInstallments,
        'color': _colorHex,
        'icon': 'Wallet',
      });
    }

    Navigator.pop(context);
  }
}
