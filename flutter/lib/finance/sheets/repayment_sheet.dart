import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/loan.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../widgets/finance_ui_primitives.dart';

class RepaymentSheet extends ConsumerStatefulWidget {
  final LoanModel loan;
  final String currency;

  const RepaymentSheet({
    super.key,
    required this.loan,
    required this.currency,
  });

  static Future<void> show(
    BuildContext context, {
    required LoanModel loan,
    required String currency,
  }) {
    return FinanceModalSheet.show(
      context,
      builder: (_) => RepaymentSheet(loan: loan, currency: currency),
    );
  }

  @override
  ConsumerState<RepaymentSheet> createState() => _RepaymentSheetState();
}

class _RepaymentSheetState extends ConsumerState<RepaymentSheet> {
  final _amountCtrl = TextEditingController();
  bool _logToLedger = true;
  bool _isPending = false;
  String? _formError;

  bool get _isGiven => widget.loan.type == 'given';

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    final numAmount = double.tryParse(_amountCtrl.text.trim());
    if (numAmount == null || numAmount <= 0) {
      setState(() => _formError = 'Enter a valid repayment amount.');
      return;
    }
    if (numAmount > widget.loan.remainingAmount) {
      setState(() {
        _formError =
            'Repayment exceeds remaining balance (${formatFinanceCurrency(widget.loan.remainingAmount, widget.currency)}).';
      });
      return;
    }

    setState(() {
      _formError = null;
      _isPending = true;
    });

    try {
      await ref.read(loansProvider.notifier).repayLoan(
            widget.loan.id,
            repaymentAmount: numAmount,
            logToLedger: _logToLedger,
          );

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'Repayment recorded · ${widget.loan.personName} (${formatFinanceCurrency(numAmount, widget.currency)})',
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
    final remStr = widget.loan.remainingAmount == widget.loan.remainingAmount.roundToDouble()
        ? widget.loan.remainingAmount.toStringAsFixed(0)
        : widget.loan.remainingAmount.toStringAsFixed(2);

    return FinanceModalSheet(
      title: 'Record Repayment · ${widget.loan.personName}',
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
            label: _isPending ? 'Saving...' : 'Confirm Repayment',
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

          // Loan Summary Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.bgSecondary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.separator),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total principal', style: TextStyle(fontSize: 12, color: c.textTertiary)),
                    Text(
                      formatFinanceCurrency(widget.loan.principalAmount, widget.currency),
                      style: FinanceTypography.mono(fontSize: 12, fontWeight: FontWeight.w600, color: c.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Already repaid', style: TextStyle(fontSize: 12, color: c.textTertiary)),
                    Text(
                      formatFinanceCurrency(widget.loan.paidAmount, widget.currency),
                      style: FinanceTypography.mono(fontSize: 12, fontWeight: FontWeight.w500, color: c.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Divider(height: 1, color: c.separator),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Remaining',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textSecondary),
                    ),
                    Text(
                      formatFinanceCurrency(widget.loan.remainingAmount, widget.currency),
                      style: FinanceTypography.mono(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _isGiven ? c.emerald : c.rose,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const FieldLabel('Repayment amount'),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: GestureDetector(
                  onTap: () => setState(() => _amountCtrl.text = remStr),
                  child: Text(
                    'Pay full (${formatFinanceCurrency(widget.loan.remainingAmount, widget.currency)})',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.accent),
                  ),
                ),
              ),
            ],
          ),
          TextField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: FinanceTypography.mono(fontSize: 15, fontWeight: FontWeight.w600, color: c.textPrimary),
            decoration: const InputDecoration(hintText: '0.00'),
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
                          _isGiven
                              ? 'Record as income in cash ledger'
                              : 'Record as expense in cash ledger',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.textPrimary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isGiven
                              ? 'Adds this repayment into your active cash balance.'
                              : 'Deducts this repayment from your active cash balance.',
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
