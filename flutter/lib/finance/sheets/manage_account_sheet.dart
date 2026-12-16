import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/financial_account.dart';
import '../providers/finance_providers.dart';
import '../theme/finance_theme.dart';
import '../utils/finance_categories.dart';
import '../widgets/finance_ui_primitives.dart';

class ManageAccountSheet extends ConsumerStatefulWidget {
  final FinancialAccount? accountToEdit;
  final String? initialType;
  final String? initialSubtype;
  final String initialSection;
  final VoidCallback? onSuccess;

  const ManageAccountSheet({
    super.key,
    this.accountToEdit,
    this.initialType,
    this.initialSubtype,
    this.initialSection = 'details',
    this.onSuccess,
  });

  static Future<void> show(
    BuildContext context, {
    FinancialAccount? account,
    FinancialAccount? accountToEdit,
    String? initialType,
    String? initialSubtype,
    String initialSection = 'details',
    VoidCallback? onSuccess,
  }) {
    return FinanceModalSheet.show(
      context,
      builder: (_) => ManageAccountSheet(
        accountToEdit: accountToEdit ?? account,
        initialType: initialType,
        initialSubtype: initialSubtype,
        initialSection: initialSection,
        onSuccess: onSuccess,
      ),
    );
  }

  @override
  ConsumerState<ManageAccountSheet> createState() => _ManageAccountSheetState();
}

class _ManageAccountSheetState extends ConsumerState<ManageAccountSheet> {
  static const List<({String name, String hex, String desc})> _applePalette = [
    (name: 'Emerald', hex: '#10b981', desc: 'Cash / Growth'),
    (name: 'Violet', hex: '#8b5cf6', desc: 'Primary'),
    (name: 'Blue', hex: '#0a84ff', desc: 'Checking / PayPal'),
    (name: 'Rose', hex: '#ec4899', desc: 'bKash / Lifestyle'),
    (name: 'Amber', hex: '#f97316', desc: 'Nagad / Crypto'),
    (name: 'Cyan', hex: '#06b6d4', desc: 'Digital'),
    (name: 'Indigo', hex: '#6366f1', desc: 'Vault'),
    (name: 'Slate', hex: '#64748b', desc: 'Neutral'),
  ];

  static const List<({String code, String symbol, String name})> _currencyOptions = [
    (code: 'BDT', symbol: '৳', name: 'BDT (৳)'),
    (code: 'USD', symbol: '\$', name: 'USD (\$)'),
    (code: 'EUR', symbol: '€', name: 'EUR (€)'),
    (code: 'GBP', symbol: '£', name: 'GBP (£)'),
    (code: 'INR', symbol: '₹', name: 'INR (₹)'),
    (code: 'BTC', symbol: '₿', name: 'BTC (₿)'),
    (code: 'ETH', symbol: 'Ξ', name: 'ETH (Ξ)'),
  ];

  static const List<({String id, String label})> _accountTypes = [
    (id: 'bank', label: 'Bank Account'),
    (id: 'mobile_wallet', label: 'Mobile Wallet (bKash/Nagad)'),
    (id: 'online_wallet', label: 'Online Wallet (PayPal/Wise)'),
    (id: 'cash', label: 'Cash'),
    (id: 'credit_card', label: 'Credit Card'),
    (id: 'crypto', label: 'Crypto'),
    (id: 'investment', label: 'Investment'),
    (id: 'savings', label: 'Savings (FDR/DPS)'),
    (id: 'fdr', label: 'FDR'),
    (id: 'dps', label: 'DPS'),
    (id: 'custom', label: 'Custom'),
  ];

  static const List<({String? id, String label, String defaultColor, String defaultIcon})> _subtypeOptions = [
    (id: null, label: 'None', defaultColor: '#0a84ff', defaultIcon: 'Wallet'),
    (id: 'bkash', label: 'bKash', defaultColor: '#ec4899', defaultIcon: 'Smartphone'),
    (id: 'nagad', label: 'Nagad', defaultColor: '#f97316', defaultIcon: 'Smartphone'),
    (id: 'paypal', label: 'PayPal', defaultColor: '#0a84ff', defaultIcon: 'Globe'),
    (id: 'wise', label: 'Wise', defaultColor: '#06b6d4', defaultIcon: 'Globe'),
    (id: 'stripe', label: 'Stripe', defaultColor: '#6366f1', defaultIcon: 'CreditCard'),
    (id: 'crypto', label: 'Crypto', defaultColor: '#f97316', defaultIcon: 'Coins'),
    (id: 'revolut', label: 'Revolut', defaultColor: '#8b5cf6', defaultIcon: 'CreditCard'),
  ];

  static const List<String> _availableIcons = [
    'Wallet',
    'Building2',
    'Smartphone',
    'Globe',
    'Landmark',
    'Coins',
    'CreditCard',
    'Banknote',
    'ShieldCheck',
  ];

  final _nameCtrl = TextEditingController();
  final _balanceCtrl = TextEditingController(text: '0');
  final _creditLimitCtrl = TextEditingController();
  final _customCurrencyCtrl = TextEditingController(text: 'XYZ');

  late String _activeSection;
  String _type = 'mobile_wallet';
  String? _subtype = 'bkash';
  String _currencyMode = 'BDT';
  String _colorHex = '#ec4899';
  String _iconKey = 'Smartphone';
  bool _excludeFromNetWorth = false;
  bool _confirmDelete = false;
  bool _isSaving = false;
  bool _isDeleting = false;
  String? _formError;

  bool get _isEditing => widget.accountToEdit != null;

  String get _effectiveCurrency {
    if (_currencyMode == 'CUSTOM') {
      final code = _customCurrencyCtrl.text.trim().toUpperCase();
      return code.isEmpty ? 'XYZ' : code;
    }
    return _currencyMode;
  }

  @override
  void initState() {
    super.initState();
    _activeSection = widget.initialSection == 'style' ? 'style' : 'details';
    final acc = widget.accountToEdit;
    if (acc != null) {
      _nameCtrl.text = acc.name;
      _type = acc.type;
      _subtype = acc.subtype;
      final known = _currencyOptions.any((c) => c.code == acc.currency.toUpperCase());
      if (known) {
        _currencyMode = acc.currency.toUpperCase();
      } else {
        _currencyMode = 'CUSTOM';
        _customCurrencyCtrl.text = acc.currency.toUpperCase();
      }
      _balanceCtrl.text = _formatInputNum(acc.currentBalance);
      if (acc.creditLimit != null && acc.creditLimit! > 0) {
        _creditLimitCtrl.text = _formatInputNum(acc.creditLimit!);
      }
      _colorHex = acc.colorHex;
      _iconKey = acc.iconKey;
      _excludeFromNetWorth = acc.excludeFromNetWorth;
    } else if (widget.initialType != null) {
      _type = widget.initialType!;
      _subtype = widget.initialSubtype;
      if (_subtype == 'bkash') {
        _colorHex = '#ec4899';
        _iconKey = 'Smartphone';
        _currencyMode = 'BDT';
      } else if (_subtype == 'nagad') {
        _colorHex = '#f97316';
        _iconKey = 'Smartphone';
        _currencyMode = 'BDT';
      } else if (_subtype == 'fdr') {
        _colorHex = '#0f766e';
        _iconKey = 'ShieldCheck';
        _currencyMode = 'BDT';
      } else if (_subtype == 'dps') {
        _colorHex = '#7c3aed';
        _iconKey = 'Coins';
        _currencyMode = 'BDT';
      }
    }
  }

  String _formatInputNum(double v) {
    if (v == v.roundToDouble()) return v.toStringAsFixed(0);
    return v.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    _creditLimitCtrl.dispose();
    _customCurrencyCtrl.dispose();
    super.dispose();
  }

  void _selectSubtype(String? sub) {
    final preset = _subtypeOptions.firstWhere((s) => s.id == sub);
    setState(() {
      _subtype = sub;
      _colorHex = preset.defaultColor;
      _iconKey = preset.defaultIcon;
      if (sub == 'bkash' || sub == 'nagad') {
        _type = 'mobile_wallet';
        _currencyMode = 'BDT';
      } else if (sub == 'paypal' || sub == 'wise' || sub == 'stripe' || sub == 'revolut') {
        _type = 'online_wallet';
      } else if (sub == 'crypto') {
        _type = 'crypto';
      }
    });
  }

  Future<void> _handleSubmit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() {
        _formError = 'Please enter an account name.';
        _activeSection = 'details';
      });
      return;
    }

    final numBalance = double.tryParse(_balanceCtrl.text.trim().replaceAll(',', ''));
    if (numBalance == null) {
      setState(() {
        _formError = 'Please enter a valid balance.';
        _activeSection = 'details';
      });
      return;
    }

    final creditText = _creditLimitCtrl.text.trim().replaceAll(',', '');
    final numCreditLimit = creditText.isEmpty ? null : double.tryParse(creditText);
    if (creditText.isNotEmpty && (numCreditLimit == null || numCreditLimit < 0)) {
      setState(() {
        _formError = 'Please enter a valid non-negative credit limit.';
        _activeSection = 'details';
      });
      return;
    }

    setState(() {
      _formError = null;
      _isSaving = true;
    });

    try {
      final notifier = ref.read(accountsProvider.notifier);
      if (_isEditing && widget.accountToEdit != null) {
        final existing = widget.accountToEdit!;
        await notifier.updateAccountData(existing.id, {
          'name': name,
          'type': _type,
          'subtype': _subtype,
          'currency': _effectiveCurrency,
          'currentBalance': numBalance,
          if (numCreditLimit != null) 'creditLimit': numCreditLimit,
          'color': _colorHex,
          'icon': _iconKey,
          'excludeFromNetWorth': _excludeFromNetWorth ? 1 : 0,
        });
      } else {
        await notifier.addAccount({
          'name': name,
          'type': _type,
          'subtype': _subtype,
          'currency': _effectiveCurrency,
          'initialBalance': numBalance,
          'currentBalance': numBalance,
          if (numCreditLimit != null) 'creditLimit': numCreditLimit,
          'color': _colorHex,
          'icon': _iconKey,
          'excludeFromNetWorth': _excludeFromNetWorth ? 1 : 0,
        });
      }

      if (!mounted) return;
      widget.onSuccess?.call();
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(_isEditing ? 'Account updated: $name' : 'Account created: $name'),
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

  Future<void> _handleDelete() async {
    final acc = widget.accountToEdit;
    if (acc == null) return;
    setState(() => _isDeleting = true);
    try {
      await ref.read(accountsProvider.notifier).deleteAccount(acc.id);
      if (!mounted) return;
      widget.onSuccess?.call();
      Navigator.of(context).pop();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Account deleted'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _formError = e.toString().replaceFirst('Exception: ', '');
        _isDeleting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final cardColor = FinanceCategoryUtils.parseColor(_colorHex, c.accent);
    final parsedBalance = double.tryParse(_balanceCtrl.text.trim()) ?? 0.0;
    final busy = _isSaving || _isDeleting;

    return FinanceModalSheet(
      title: _isEditing ? 'Edit Wallet / Card' : 'Create Wallet / Card',
      footer: Row(
        children: [
          if (_isEditing && !_confirmDelete)
            Flexible(
              child: BoardButton(
                label: 'Delete',
                leadingIcon: LucideIcons.trash2,
                variant: 'ghost',
                onPressed: busy ? null : () => setState(() => _confirmDelete = true),
              ),
            ),
          const Spacer(),
          BoardButton(
            label: 'Cancel',
            variant: 'secondary',
            onPressed: busy ? null : () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: BoardButton(
              label: _isSaving
                  ? 'Saving...'
                  : _isEditing
                      ? 'Update'
                      : 'Create Account',
              variant: 'primary',
              loading: _isSaving,
              onPressed: busy ? null : _handleSubmit,
            ),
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
                border: Border.all(color: c.rose.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.triangleAlert, size: 15, color: c.rose),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _formError!,
                      style: TextStyle(fontSize: 12, color: c.rose, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Compact Live Card Preview
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [cardColor, const Color(0xFF111827)],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
              boxShadow: [
                BoxShadow(
                  color: cardColor.withValues(alpha: 0.22),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                      ),
                      child: Icon(
                        FinancialAccount.iconFromKey(_iconKey, type: _type, subtype: _subtype),
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _nameCtrl.text.trim().isEmpty ? 'Account Name' : _nameCtrl.text.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            (_subtype ?? _type.replaceAll('_', ' ')).toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.4,
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _effectiveCurrency,
                        style: FinanceTypography.mono(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FlipCounter(
                  value: formatFinanceCurrency(parsedBalance, _effectiveCurrency),
                  style: FinanceTypography.mono(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          BoardSegmentedControl<String>(
            value: _activeSection,
            items: const [
              (value: 'details', label: 'Details & Balance', icon: null, activeColor: null),
              (value: 'style', label: 'Icon & Card Design', icon: null, activeColor: null),
            ],
            onChanged: (v) => setState(() => _activeSection = v),
          ),

          const SizedBox(height: 14),

          if (_activeSection == 'details')
            _buildDetailsSection(c)
          else
            _buildStyleSection(c),

          if (_isEditing && _confirmDelete) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.roseSoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.rose.withValues(alpha: 0.28)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Delete ${widget.accountToEdit?.name ?? 'Account'}?',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.rose),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Transactions stay intact, but this account card will be removed.',
                    style: TextStyle(fontSize: 11, color: c.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      BoardButton(
                        label: 'Keep',
                        variant: 'secondary',
                        height: 34,
                        onPressed: busy ? null : () => setState(() => _confirmDelete = false),
                      ),
                      const SizedBox(width: 8),
                      BoardButton(
                        label: _isDeleting ? 'Deleting...' : 'Confirm Delete',
                        variant: 'danger',
                        height: 34,
                        loading: _isDeleting,
                        onPressed: busy ? null : _handleDelete,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailsSection(FinanceColors c) {
    final safeType = _accountTypes.any((t) => t.id == _type) ? _type : 'custom';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldLabel('Account name'),
        TextField(
          controller: _nameCtrl,
          onChanged: (_) => setState(() {}),
          style: TextStyle(fontSize: 14, color: c.textPrimary),
          decoration: const InputDecoration(
            hintText: 'e.g. bKash Personal, Chase, PayPal',
          ),
        ),
        const SizedBox(height: 12),

        const FieldLabel('Quick service preset'),
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _subtypeOptions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (context, idx) {
              final sub = _subtypeOptions[idx];
              final active = _subtype == sub.id;
              final dotColor = FinanceCategoryUtils.parseColor(sub.defaultColor);
              return TdPressable(
                onTap: () => _selectSubtype(sub.id),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active ? c.accent : c.bgSecondary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: active ? Colors.transparent : c.separator),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: active ? Colors.white : dotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        sub.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: active ? Colors.white : c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Account type'),
                  _buildDropdown<String>(
                    c: c,
                    value: safeType,
                    items: _accountTypes
                        .map((t) => DropdownMenuItem(
                              value: t.id,
                              child: Text(t.label, overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _type = v);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FieldLabel('Currency'),
                  _buildDropdown<String>(
                    c: c,
                    value: _currencyMode,
                    items: [
                      ..._currencyOptions.map((opt) => DropdownMenuItem(
                            value: opt.code,
                            child: Text(opt.name, overflow: TextOverflow.ellipsis),
                          )),
                      const DropdownMenuItem(
                        value: 'CUSTOM',
                        child: Text('Custom (XYZ)'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _currencyMode = v);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),

        if (_currencyMode == 'CUSTOM') ...[
          const SizedBox(height: 12),
          const FieldLabel('Custom currency code'),
          TextField(
            controller: _customCurrencyCtrl,
            maxLength: 6,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            style: FinanceTypography.mono(fontSize: 14, color: c.textPrimary),
            decoration: const InputDecoration(
              counterText: '',
              hintText: 'e.g. XYZ, AED, SAR, CAD',
            ),
          ),
        ],

        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FieldLabel(_isEditing ? 'Current balance' : 'Initial balance'),
                  TextField(
                    controller: _balanceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                    onChanged: (_) => setState(() {}),
                    style: FinanceTypography.mono(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary),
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
                  const FieldLabel('Credit limit (optional)'),
                  TextField(
                    controller: _creditLimitCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: FinanceTypography.mono(fontSize: 14, color: c.textPrimary),
                    decoration: const InputDecoration(hintText: '5000'),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        InkWell(
          onTap: () => setState(() => _excludeFromNetWorth = !_excludeFromNetWorth),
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
                    value: _excludeFromNetWorth,
                    activeColor: c.accent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    onChanged: (v) => setState(() => _excludeFromNetWorth = v ?? false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Exclude from Net Worth total',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStyleSection(FinanceColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FieldLabel('Personal Icon'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _availableIcons.map((key) {
            final active = _iconKey == key;
            return TdPressable(
              onTap: () => setState(() => _iconKey = key),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: active ? c.accent : c.bgSecondary,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: active ? Colors.transparent : c.separator),
                ),
                child: Icon(
                  FinancialAccount.iconFromKey(key),
                  size: 18,
                  color: active ? Colors.white : c.textSecondary,
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        const FieldLabel('Card Color Tone'),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _applePalette.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 3.4,
          ),
          itemBuilder: (context, idx) {
            final pal = _applePalette[idx];
            final selected = _colorHex.toLowerCase() == pal.hex.toLowerCase();
            final swatchColor = FinanceCategoryUtils.parseColor(pal.hex);
            return TdPressable(
              onTap: () => setState(() => _colorHex = pal.hex),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: selected ? c.bgPrimary : c.bgSecondary,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected ? c.accent : c.separator,
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(color: swatchColor, shape: BoxShape.circle),
                      child: selected
                          ? const Icon(LucideIcons.check, size: 10, color: Colors.white)
                          : null,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        pal.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: selected ? c.textPrimary : c.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildDropdown<T>({
    required FinanceColors c,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: c.bgTertiary,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.borderButton),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          dropdownColor: c.bgPrimary,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.textPrimary),
          icon: Icon(LucideIcons.chevronDown, size: 15, color: c.textSecondary),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
