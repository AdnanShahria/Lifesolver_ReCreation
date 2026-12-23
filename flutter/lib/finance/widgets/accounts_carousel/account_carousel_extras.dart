part of '../accounts_carousel_widget.dart';

class _CardActionPill extends StatelessWidget {
  final IconData icon;
  final String? label;
  final String? tooltip;
  final VoidCallback onTap;

  const _CardActionPill({
    required this.icon,
    this.label,
    this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final pill = TdPressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        constraints: BoxConstraints(
          minHeight: 34,
          minWidth: label == null ? 34 : 0,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: label == null ? 8 : 10,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 12, color: Colors.white),
            if (label != null) ...[
              const SizedBox(width: 4),
              Text(
                label!,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ],
        ),
      ),
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: pill);
    }
    return pill;
  }
}

class _SpecRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isMono;

  const _SpecRow({
    required this.label,
    required this.value,
    this.isMono = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: c.textSecondary,
            ),
          ),
          Text(
            value,
            style: isMono
                ? FinanceTypography.mono(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  )
                : TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: c.textPrimary,
                  ),
          ),
        ],
      ),
    );
  }
}

class _QuickAddFundsSheetBody extends ConsumerStatefulWidget {
  final FinancialAccount account;

  const _QuickAddFundsSheetBody({required this.account});

  @override
  ConsumerState<_QuickAddFundsSheetBody> createState() =>
      _QuickAddFundsSheetBodyState();
}

class _QuickAddFundsSheetBodyState
    extends ConsumerState<_QuickAddFundsSheetBody> {
  final _amountCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController(text: 'Top-up funds');
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amountNum = double.tryParse(_amountCtrl.text.trim());
    if (amountNum == null || amountNum <= 0) {
      setState(() => _error = 'Please enter an amount greater than zero');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final newTotal = widget.account.currentBalance + amountNum;
      final reasonText = _reasonCtrl.text.trim();
      await ref.read(accountsProvider.notifier).adjustBalance(
            widget.account.id,
            newTotal,
            reason: reasonText.isEmpty ? 'Quick funds deposit' : reasonText,
            logTransaction: true,
          );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (err) {
      if (mounted) {
        setState(() {
          _error = err.toString().replaceFirst('Exception: ', '');
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final parsedAmount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;

    return FinanceModalSheet(
      title: 'Add Funds · ${widget.account.name}',
      footer: Row(
        children: [
          BoardButton(
            label: 'Cancel',
            variant: 'secondary',
            onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: BoardButton(
              label: _submitting ? 'Depositing...' : 'Confirm Deposit',
              leadingIcon: LucideIcons.check,
              variant: 'primary',
              loading: _submitting,
              onPressed: _submit,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.roseSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.rose.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.alertCircle, size: 16, color: c.rose),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(fontSize: 12, color: c.rose),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          FieldLabel('Amount (${widget.account.currency})'),
          TextField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: FinanceTypography.mono(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
            decoration: const InputDecoration(hintText: 'e.g. 500'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          const FieldLabel('Reason / Note'),
          TextField(
            controller: _reasonCtrl,
            decoration: const InputDecoration(
              hintText: 'e.g. Bank deposit, Salary split',
            ),
          ),
          if (parsedAmount > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.emeraldSoft,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.emerald.withValues(alpha: 0.25)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Updated balance',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: c.emerald,
                    ),
                  ),
                  Text(
                    formatFinanceCurrency(
                      widget.account.currentBalance + parsedAmount,
                      widget.account.currency,
                    ),
                    style: FinanceTypography.mono(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.emerald,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

