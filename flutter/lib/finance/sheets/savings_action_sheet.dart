import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/savings_pot.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../widgets/finance_ui_primitives.dart';

class SavingsActionSheet extends ConsumerStatefulWidget {
  final SavingsPot pot;
  final String action; // 'deposit' | 'withdraw'
  final String currency;

  const SavingsActionSheet({
    super.key,
    required this.pot,
    required this.action,
    required this.currency,
  });

  static Future<void> show(
    BuildContext context, {
    required SavingsPot pot,
    required String action,
    required String currency,
  }) {
    return FinanceModalSheet.show(
      context,
      builder: (_) => SavingsActionSheet(
        pot: pot,
        action: action,
        currency: currency,
      ),
    );
  }

  @override
  ConsumerState<SavingsActionSheet> createState() => _SavingsActionSheetState();
}

class _SavingsActionSheetState extends ConsumerState<SavingsActionSheet> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  bool _logToLedger = true;
  bool _isPending = false;
  String? _formError;

  bool get _isDeposit => widget.action == 'deposit';

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    final numAmount = double.tryParse(_amountCtrl.text.trim());
    if (numAmount == null || numAmount <= 0) {
      setState(() => _formError = 'Enter a valid amount.');
      return;
    }
    if (!_isDeposit && numAmount > widget.pot.currentAmount) {
      setState(() => _formError = 'Withdrawal exceeds available pot balance.');
      return;
    }

    setState(() {
      _formError = null;
      _isPending = true;
    });

    try {
      final notifier = ref.read(savingsProvider.notifier);
      final desc = _noteCtrl.text.trim();
      if (_isDeposit) {
        await notifier.deposit(
          widget.pot.id,
          amount: numAmount,
          description: desc.isEmpty ? null : desc,
          logToLedger: _logToLedger,
        );
      } else {
        await notifier.withdraw(
          widget.pot.id,
          amount: numAmount,
          description: desc.isEmpty ? null : desc,
          logToLedger: _logToLedger,
        );
      }

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            _isDeposit
                ? 'Deposited ${formatFinanceCurrency(numAmount, widget.currency)} → ${widget.pot.name}'
                : 'Withdrawn ${formatFinanceCurrency(numAmount, widget.currency)} ← ${widget.pot.name}',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _formError = e.toString().replaceFirst('Exception: ', '');
        _isPending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);

    return FinanceModalSheet(
      title: '${_isDeposit ? 'Deposit into Pot' : 'Withdraw from Pot'} · ${widget.pot.name}',
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          BoardButton(
            label: 'Cancel',
            variant: 'secondary',
            onPressed: _isPending ? null : () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          BoardButton(
            label: _isPending
                ? 'Processing...'
                : _isDeposit
                    ? 'Confirm Deposit'
                    : 'Confirm Withdrawal',
            variant: 'primary',
            loading: _isPending,
            onPressed: _isPending ? null : _handleSubmit,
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

          // Current pot balance banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: c.bgSecondary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.separator),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Current pot balance',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.textTertiary),
                ),
                Text(
                  formatFinanceCurrency(widget.pot.currentAmount, widget.currency),
                  style: FinanceTypography.mono(fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          FieldLabel(_isDeposit ? 'Deposit amount' : 'Withdrawal amount'),
          TextField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: FinanceTypography.mono(fontSize: 15, fontWeight: FontWeight.w600, color: c.textPrimary),
            decoration: const InputDecoration(hintText: '0.00'),
          ),
          const SizedBox(height: 12),

          const FieldLabel('Note (optional)'),
          TextField(
            controller: _noteCtrl,
            style: TextStyle(fontSize: 13, color: c.textPrimary),
            decoration: InputDecoration(
              hintText: _isDeposit ? 'e.g. Monthly savings transfer' : 'e.g. Unforeseen repair',
            ),
          ),
          const SizedBox(height: 12),

          InkWell(
            onTap: () => setState(() => _logToLedger = !_logToLedger),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.separator),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: Checkbox(
                      value: _logToLedger,
                      activeColor: c.accent,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      onChanged: (v) => setState(() => _logToLedger = v ?? true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isDeposit
                              ? 'Record as expense in cash ledger'
                              : 'Record as income in cash ledger',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isDeposit
                              ? 'Deducts from your operational cash balance.'
                              : 'Returns this amount to your everyday wallet.',
                          style: TextStyle(fontSize: 11, color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
