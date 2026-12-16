import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../widgets/finance_ui_primitives.dart';

class TransferFundsSheet extends ConsumerStatefulWidget {
  final FinancialAccount? initialSourceAccount;
  final FinancialAccount? destinationAccount;
  final double? initialAmount;
  final String? title;
  final VoidCallback? onSuccess;

  const TransferFundsSheet({
    super.key,
    this.initialSourceAccount,
    this.destinationAccount,
    this.initialAmount,
    this.title,
    this.onSuccess,
  });

  static Future<void> show(
    BuildContext context, {
    FinancialAccount? sourceAccount,
    FinancialAccount? destinationAccount,
    double? initialAmount,
    String? title,
    VoidCallback? onSuccess,
  }) {
    return FinanceModalSheet.show(
      context,
      builder: (_) => TransferFundsSheet(
        initialSourceAccount: sourceAccount,
        destinationAccount: destinationAccount,
        initialAmount: initialAmount,
        title: title,
        onSuccess: onSuccess,
      ),
    );
  }

  @override
  ConsumerState<TransferFundsSheet> createState() => _TransferFundsSheetState();
}

class _TransferFundsSheetState extends ConsumerState<TransferFundsSheet> {
  static const Map<String, Map<String, double>> _defaultExchangeRates = {
    'USD': {'BDT': 121.5, 'EUR': 0.92, 'GBP': 0.78, 'INR': 86.5, 'BTC': 0.000015, 'ETH': 0.00038, 'CAD': 1.38, 'AUD': 1.52},
    'BDT': {'USD': 0.0082, 'EUR': 0.0076, 'GBP': 0.0064, 'INR': 0.71},
    'EUR': {'USD': 1.08, 'BDT': 131.2, 'GBP': 0.85, 'INR': 93.8},
    'GBP': {'USD': 1.28, 'BDT': 155.5, 'EUR': 1.18, 'INR': 110.4},
    'BTC': {'USD': 68500, 'BDT': 8322750, 'EUR': 63400, 'GBP': 53500},
    'ETH': {'USD': 2650, 'BDT': 321975, 'EUR': 2450, 'GBP': 2070},
  };

  static double _getEstimatedRate(String sourceCurr, String destCurr) {
    final s = sourceCurr.toUpperCase();
    final d = destCurr.toUpperCase();
    if (s == d) return 1.0;
    final direct = _defaultExchangeRates[s]?[d];
    if (direct != null) return direct;
    final inverse = _defaultExchangeRates[d]?[s];
    if (inverse != null && inverse != 0) return 1.0 / inverse;
    return 1.0;
  }

  final _amountCtrl = TextEditingController();
  final _feeCtrl = TextEditingController(text: '0');
  final _rateCtrl = TextEditingController(text: '1.0');
  final _notesCtrl = TextEditingController();

  String? _sourceAccountId;
  String? _destAccountId;
  String _date = DateTime.now().toIso8601String().slice(0, 10);
  bool _isSubmitting = false;
  String? _errorMsg;
  bool _initializedAccounts = false;

  @override
  void initState() {
    super.initState();
    _sourceAccountId = widget.initialSourceAccount?.id;
    _destAccountId = widget.destinationAccount?.id;
    if (widget.initialAmount != null && widget.initialAmount! > 0) {
      _amountCtrl.text = widget.initialAmount!.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _feeCtrl.dispose();
    _rateCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _syncExchangeRate(FinancialAccount? src, FinancialAccount? dst) {
    if (src == null || dst == null) return;
    if (src.currency.toUpperCase() == dst.currency.toUpperCase()) {
      _rateCtrl.text = '1.0';
    } else {
      final rate = _getEstimatedRate(src.currency, dst.currency);
      _rateCtrl.text = double.parse(rate.toStringAsFixed(6)).toString();
    }
  }

  void _ensureInitialAccounts(List<FinancialAccount> active) {
    if (_initializedAccounts || active.isEmpty) return;
    _initializedAccounts = true;

    String? src = _sourceAccountId;
    if (src == null || !active.any((a) => a.id == src)) {
      final candidate = active.where((a) => a.id != _destAccountId && !a.isCreditCard && !a.isSavings).firstOrNull ??
          active.where((a) => a.id != _destAccountId).firstOrNull ??
          active.first;
      src = candidate.id;
    }
    _sourceAccountId = src;

    String? dst = _destAccountId;
    if (dst == null || dst == src || !active.any((a) => a.id == dst)) {
      final other = active.where((a) => a.id != src).firstOrNull;
      dst = other?.id ?? '';
    }
    _destAccountId = dst;

    final srcAcc = active.where((a) => a.id == _sourceAccountId).firstOrNull;
    final dstAcc = active.where((a) => a.id == _destAccountId).firstOrNull;
    _syncExchangeRate(srcAcc, dstAcc);
  }

  void _setPercentage(FinancialAccount? src, double pct) {
    if (src == null) return;
    final fee = double.tryParse(_feeCtrl.text.trim()) ?? 0.0;
    final maxAvail = (src.currentBalance - fee).clamp(0.0, double.infinity);
    final val = (maxAvail * (pct / 100.0)).toStringAsFixed(2);
    setState(() => _amountCtrl.text = val);
  }

  void _swapAccounts(List<FinancialAccount> active) {
    setState(() {
      final tmp = _sourceAccountId;
      _sourceAccountId = _destAccountId;
      _destAccountId = tmp;
      final src = active.where((a) => a.id == _sourceAccountId).firstOrNull;
      final dst = active.where((a) => a.id == _destAccountId).firstOrNull;
      _syncExchangeRate(src, dst);
    });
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

  Future<void> _handleSubmit(FinancialAccount? src, FinancialAccount? dst) async {
    final parsedAmount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final parsedFee = double.tryParse(_feeCtrl.text.trim()) ?? 0.0;
    final parsedRate = double.tryParse(_rateCtrl.text.trim()) ?? 1.0;

    if (src == null || dst == null) {
      setState(() => _errorMsg = 'Please select both source and destination accounts.');
      return;
    }
    if (src.id == dst.id || parsedAmount <= 0 || parsedAmount + parsedFee > src.currentBalance) {
      return;
    }

    setState(() {
      _errorMsg = null;
      _isSubmitting = true;
    });

    try {
      await ref.read(financeApiServiceProvider).createTransfer({
        'fromAccountId': src.id,
        'toAccountId': dst.id,
        'amount': parsedAmount,
        'destinationAmount': parsedAmount * parsedRate,
        'exchangeRate': parsedRate,
        'feeAmount': parsedFee,
        'date': _date,
        if (_notesCtrl.text.trim().isNotEmpty) 'notes': _notesCtrl.text.trim(),
      });

      await ref.read(accountsProvider.notifier).refresh();
      ref.invalidate(transfersProvider);
      ref.invalidate(ledgerProvider);
      ref.invalidate(financeAnalyticsProvider);

      if (!mounted) return;
      widget.onSuccess?.call();
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text('Transferred ${formatFinanceCurrency(parsedAmount, src.currency)} to ${dst.name}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMsg = e.toString().replaceFirst('Exception: ', '');
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final preferredCurrency = ref.watch(financeCurrencyProvider);
    final allAccounts = ref.watch(accountsProvider).valueOrNull ?? [];
    final activeAccounts = allAccounts.where((a) => a.isActive).toList();
    _ensureInitialAccounts(activeAccounts);

    final srcAcc = activeAccounts.where((a) => a.id == _sourceAccountId).firstOrNull;
    final dstAcc = activeAccounts.where((a) => a.id == _destAccountId).firstOrNull;

    final parsedAmount = double.tryParse(_amountCtrl.text.trim()) ?? 0.0;
    final parsedFee = double.tryParse(_feeCtrl.text.trim()) ?? 0.0;
    final parsedRate = double.tryParse(_rateCtrl.text.trim()) ?? 1.0;

    final totalDeducted = parsedAmount + parsedFee;
    final destConverted = parsedAmount * parsedRate;

    final srcOld = srcAcc?.currentBalance ?? 0.0;
    final srcNew = srcOld - totalDeducted;
    final dstOld = dstAcc?.currentBalance ?? 0.0;
    final dstNew = dstOld + destConverted;

    final isSameAccount = srcAcc != null && dstAcc != null && srcAcc.id == dstAcc.id;
    final isInsufficient = srcAcc != null && totalDeducted > srcAcc.currentBalance;
    final isCrossCurrency = srcAcc != null && dstAcc != null && srcAcc.currency.toUpperCase() != dstAcc.currency.toUpperCase();
    final canSubmit = !isSameAccount && !isInsufficient && parsedAmount > 0 && !_isSubmitting && srcAcc != null && dstAcc != null;

    return FinanceModalSheet(
      title: widget.title ?? 'Transfer Funds',
      titleLeading: Icon(LucideIcons.arrowRightLeft, size: 17, color: c.accent),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          BoardButton(
            label: 'Cancel',
            variant: 'secondary',
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          BoardButton(
            label: _isSubmitting ? 'Transferring...' : 'Confirm Transfer',
            variant: 'primary',
            loading: _isSubmitting,
            onPressed: canSubmit ? () => _handleSubmit(srcAcc, dstAcc) : null,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_errorMsg != null) ...[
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
                    child: Text(_errorMsg!, style: TextStyle(fontSize: 12, color: c.rose)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Instant Balance Preview Banner
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.sparkles, size: 13, color: c.accent),
                  const SizedBox(width: 5),
                  Text(
                    'Instant Balance Preview',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: c.textSecondary),
                  ),
                ],
              ),
              if (parsedFee > 0)
                Text(
                  'Fee: ${srcAcc != null ? formatFinanceCurrency(parsedFee, srcAcc.currency) : parsedFee}',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: c.amber),
                ),
            ],
          ),
          const SizedBox(height: 6),

          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.bgSecondary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.separator),
            ),
            child: Column(
              children: [
                // Source Out card
                _buildPreviewCard(
                  c: c,
                  account: srcAcc,
                  fallbackName: 'Select Source',
                  fallbackColor: c.accent,
                  badgeLabel: 'OUT',
                  badgeColor: c.rose,
                  badgeIcon: LucideIcons.trendingDown,
                  oldBalance: srcOld,
                  newBalance: srcNew,
                  currency: srcAcc?.currency ?? preferredCurrency,
                  newColor: srcNew < 0 ? c.rose : c.textPrimary,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: c.accent,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(LucideIcons.arrowDown, size: 13, color: Colors.white),
                      ),
                      if (isCrossCurrency) ...[
                        const SizedBox(width: 6),
                        Text(
                          'FX $parsedRate',
                          style: FinanceTypography.mono(fontSize: 10, color: c.accent),
                        ),
                      ],
                    ],
                  ),
                ),
                // Destination In card
                _buildPreviewCard(
                  c: c,
                  account: dstAcc,
                  fallbackName: 'Select Destination',
                  fallbackColor: c.emerald,
                  badgeLabel: 'IN',
                  badgeColor: c.emerald,
                  badgeIcon: LucideIcons.trendingUp,
                  oldBalance: dstOld,
                  newBalance: dstNew,
                  currency: dstAcc?.currency ?? preferredCurrency,
                  newColor: c.emerald,
                ),

                if (isInsufficient) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.roseSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.rose.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.circleAlert, size: 14, color: c.rose),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Insufficient balance: total needed is ${formatFinanceCurrency(totalDeducted, srcAcc.currency)}, available ${formatFinanceCurrency(srcOld, srcAcc.currency)}.',
                            style: TextStyle(fontSize: 11, color: c.rose),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (isSameAccount) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.amberSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.amber.withValues(alpha: 0.25)),
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.triangleAlert, size: 14, color: c.amber),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Source and Destination accounts cannot be the same.',
                            style: TextStyle(fontSize: 11, color: c.amber),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 14),

          // From / Swap / To
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('From'),
                    _buildAccountSelect(
                      c: c,
                      value: _sourceAccountId,
                      accounts: activeAccounts,
                      onChanged: (v) {
                        setState(() {
                          _sourceAccountId = v;
                          final s = activeAccounts.where((a) => a.id == v).firstOrNull;
                          _syncExchangeRate(s, dstAcc);
                        });
                      },
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: TdPressable(
                  onTap: () => _swapAccounts(activeAccounts),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 38,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.separator),
                    ),
                    child: Icon(LucideIcons.arrowRightLeft, size: 15, color: c.textSecondary),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('To'),
                    _buildAccountSelect(
                      c: c,
                      value: _destAccountId,
                      accounts: activeAccounts,
                      onChanged: (v) {
                        setState(() {
                          _destAccountId = v;
                          final d = activeAccounts.where((a) => a.id == v).firstOrNull;
                          _syncExchangeRate(srcAcc, d);
                        });
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Transfer Amount + Percentages
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              FieldLabel('Transfer Amount (${srcAcc?.currency ?? preferredCurrency})'),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [25, 50, 75, 100].map((pct) {
                    return Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: TdPressable(
                        onTap: () => _setPercentage(srcAcc, pct.toDouble()),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: c.bgSecondary,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: c.separator),
                          ),
                          child: Text(
                            pct == 100 ? 'MAX' : '$pct%',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: c.textSecondary),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
          TextField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            style: FinanceTypography.mono(fontSize: 20, fontWeight: FontWeight.w700, color: c.textPrimary),
            decoration: const InputDecoration(hintText: '0.00'),
          ),

          if (isCrossCurrency) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.separator),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Cross-Currency Conversion',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textSecondary),
                      ),
                      Text(
                        '1 ${srcAcc.currency} = $parsedRate ${dstAcc.currency}',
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
                            const FieldLabel('Exchange Rate'),
                            TextField(
                              controller: _rateCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(() {}),
                              style: FinanceTypography.mono(fontSize: 13, fontWeight: FontWeight.w700, color: c.textPrimary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FieldLabel('Destination Receives (${dstAcc.currency})'),
                            Container(
                              height: 44,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              alignment: Alignment.centerLeft,
                              decoration: BoxDecoration(
                                color: c.emeraldSoft,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: c.emerald.withValues(alpha: 0.25)),
                              ),
                              child: Text(
                                formatFinanceCurrency(destConverted, dstAcc.currency),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FinanceTypography.mono(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: c.emerald,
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
            ),
          ],

          const SizedBox(height: 12),

          // Fee & Date
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const FieldLabel('Fee (Optional)'),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              GestureDetector(
                                onTap: () => setState(() => _feeCtrl.text = '0'),
                                child: Text(
                                  '0',
                                  style: TextStyle(fontSize: 10, color: c.textSecondary, fontWeight: FontWeight.w600),
                                ),
                              ),
                              Text(' · ', style: TextStyle(fontSize: 10, color: c.textTertiary)),
                              GestureDetector(
                                onTap: () {
                                  final fee = (parsedAmount * 0.0185).toStringAsFixed(2);
                                  setState(() => _feeCtrl.text = fee);
                                },
                                child: const Text(
                                  'bKash 1.85%',
                                  style: TextStyle(fontSize: 10, color: Color(0xFFEC4899), fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    TextField(
                      controller: _feeCtrl,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => setState(() {}),
                      style: FinanceTypography.mono(fontSize: 13, fontWeight: FontWeight.w600, color: c.textPrimary),
                      decoration: const InputDecoration(hintText: '0.00'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('Transfer Date'),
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

          const FieldLabel('Notes / Memo (Optional)'),
          TextField(
            controller: _notesCtrl,
            style: TextStyle(fontSize: 13, color: c.textPrimary),
            decoration: const InputDecoration(
              hintText: 'e.g. Freelance payout, Monthly savings transfer',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewCard({
    required FinanceColors c,
    required FinancialAccount? account,
    required String fallbackName,
    required Color fallbackColor,
    required String badgeLabel,
    required Color badgeColor,
    required IconData badgeIcon,
    required double oldBalance,
    required double newBalance,
    required String currency,
    required Color newColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.bgPrimary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.separator),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: account?.color ?? fallbackColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  account?.name ?? fallbackName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textPrimary),
                ),
              ),
              Icon(badgeIcon, size: 12, color: badgeColor),
              const SizedBox(width: 3),
              Text(
                badgeLabel,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: badgeColor),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatFinanceCurrency(oldBalance, currency),
                style: FinanceTypography.mono(fontSize: 12, fontWeight: FontWeight.w500, color: c.textTertiary),
              ),
              Icon(LucideIcons.arrowRight, size: 12, color: c.textTertiary),
              FlipCounter(
                value: formatFinanceCurrency(newBalance, currency),
                style: FinanceTypography.mono(fontSize: 13, fontWeight: FontWeight.w700, color: newColor),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAccountSelect({
    required FinanceColors c,
    required String? value,
    required List<FinancialAccount> accounts,
    required ValueChanged<String?> onChanged,
  }) {
    final validVal = accounts.any((a) => a.id == value) ? value : null;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: c.bgSecondary,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.borderButton),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: validVal,
          isExpanded: true,
          dropdownColor: c.bgPrimary,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textPrimary),
          icon: Icon(LucideIcons.chevronDown, size: 14, color: c.textSecondary),
          items: accounts
              .map((acc) => DropdownMenuItem<String>(
                    value: acc.id,
                    child: Text(
                      '${acc.name} (${formatFinanceCurrency(acc.currentBalance, acc.currency)})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

extension on String {
  String slice(int start, int end) => substring(start, end.clamp(0, length));
}
