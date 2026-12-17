import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class FinancialAccount {
  final String id;
  final String name;
  final String type; // 'bank' | 'mobile_wallet' | 'online_wallet' | 'cash' | 'credit_card' | 'crypto' | 'investment' | 'custom'
  final String? subtype; // 'bkash' | 'nagad' | 'paypal' | 'wise' | 'stripe' | 'crypto' | 'revolut' | 'bank' | 'cash' | 'custom'
  final String currency; // 'BDT' | 'USD' | 'EUR' | 'GBP' | 'INR' | 'BTC' | 'ETH' | custom
  final double currentBalance;
  final double initialBalance;
  final double? creditLimit;
  final double? statementBalance;
  final double? minimumDue;
  final DateTime? dueDate;
  final double? unbilledAmount;
  final double? interestRate;
  final double? maturityAmount;
  final DateTime? maturityDate;
  final double? monthlyInstallment;
  final int? paidInstallments;
  final int? totalInstallments;
  final String colorHex;
  final String iconKey;
  final bool isActive;
  final bool excludeFromNetWorth;
  final String? createdAt;

  const FinancialAccount({
    required this.id,
    required this.name,
    required this.type,
    this.subtype,
    this.currency = 'BDT',
    this.currentBalance = 0.0,
    this.initialBalance = 0.0,
    this.creditLimit,
    this.statementBalance,
    this.minimumDue,
    this.dueDate,
    this.unbilledAmount,
    this.interestRate,
    this.maturityAmount,
    this.maturityDate,
    this.monthlyInstallment,
    this.paidInstallments,
    this.totalInstallments,
    this.colorHex = '#8B5CF6',
    this.iconKey = 'Wallet',
    this.isActive = true,
    this.excludeFromNetWorth = false,
    this.createdAt,
  });

  FinancialAccount copyWith({
    String? id,
    String? name,
    String? type,
    String? subtype,
    String? currency,
    double? currentBalance,
    double? initialBalance,
    double? creditLimit,
    double? statementBalance,
    double? minimumDue,
    DateTime? dueDate,
    double? unbilledAmount,
    double? interestRate,
    double? maturityAmount,
    DateTime? maturityDate,
    double? monthlyInstallment,
    int? paidInstallments,
    int? totalInstallments,
    String? colorHex,
    String? iconKey,
    bool? isActive,
    bool? excludeFromNetWorth,
    String? createdAt,
  }) {
    return FinancialAccount(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      subtype: subtype ?? this.subtype,
      currency: currency ?? this.currency,
      currentBalance: currentBalance ?? this.currentBalance,
      initialBalance: initialBalance ?? this.initialBalance,
      creditLimit: creditLimit ?? this.creditLimit,
      statementBalance: statementBalance ?? this.statementBalance,
      minimumDue: minimumDue ?? this.minimumDue,
      dueDate: dueDate ?? this.dueDate,
      unbilledAmount: unbilledAmount ?? this.unbilledAmount,
      interestRate: interestRate ?? this.interestRate,
      maturityAmount: maturityAmount ?? this.maturityAmount,
      maturityDate: maturityDate ?? this.maturityDate,
      monthlyInstallment: monthlyInstallment ?? this.monthlyInstallment,
      paidInstallments: paidInstallments ?? this.paidInstallments,
      totalInstallments: totalInstallments ?? this.totalInstallments,
      colorHex: colorHex ?? this.colorHex,
      iconKey: iconKey ?? this.iconKey,
      isActive: isActive ?? this.isActive,
      excludeFromNetWorth: excludeFromNetWorth ?? this.excludeFromNetWorth,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory FinancialAccount.fromJson(Map<String, dynamic> json) {
    return FinancialAccount(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Account',
      type: json['type']?.toString() ?? 'custom',
      subtype: json['subtype']?.toString(),
      currency: json['currency']?.toString() ?? 'BDT',
      currentBalance: (json['currentBalance'] as num?)?.toDouble() ?? 0.0,
      initialBalance: (json['initialBalance'] as num?)?.toDouble() ?? 0.0,
      creditLimit: (json['creditLimit'] as num?)?.toDouble(),
      statementBalance: (json['statementBalance'] as num?)?.toDouble(),
      minimumDue: (json['minimumDue'] as num?)?.toDouble(),
      dueDate: json['dueDate'] != null ? DateTime.tryParse(json['dueDate'].toString()) : null,
      unbilledAmount: (json['unbilledAmount'] as num?)?.toDouble(),
      interestRate: (json['interestRate'] as num?)?.toDouble(),
      maturityAmount: (json['maturityAmount'] as num?)?.toDouble(),
      maturityDate: json['maturityDate'] != null ? DateTime.tryParse(json['maturityDate'].toString()) : null,
      monthlyInstallment: (json['monthlyInstallment'] as num?)?.toDouble(),
      paidInstallments: (json['paidInstallments'] as num?)?.toInt(),
      totalInstallments: (json['totalInstallments'] as num?)?.toInt(),
      colorHex: json['color']?.toString() ?? json['colorHex']?.toString() ?? '#8B5CF6',
      iconKey: json['icon']?.toString() ?? json['iconKey']?.toString() ?? 'Wallet',
      isActive: json['isActive'] is int
          ? json['isActive'] == 1
          : (json['isActive'] as bool? ?? true),
      excludeFromNetWorth: json['excludeFromNetWorth'] is int
          ? json['excludeFromNetWorth'] == 1
          : (json['excludeFromNetWorth'] as bool? ?? false),
      createdAt: json['createdAt']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'subtype': subtype,
      'currency': currency,
      'currentBalance': currentBalance,
      'initialBalance': initialBalance,
      'creditLimit': creditLimit,
      'color': colorHex,
      'icon': iconKey,
      'isActive': isActive ? 1 : 0,
      'excludeFromNetWorth': excludeFromNetWorth ? 1 : 0,
      if (createdAt != null) 'createdAt': createdAt,
    };
  }

  Color get color {
    try {
      final hex = colorHex.replaceAll('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return const Color(0xFF6D28D9);
    }
  }

  /// Dynamic multi-tone card gradient shifting harmoniously across hue stops
  /// so no wallet card looks flat single-color (e.g. emerald->teal->cyan, pink->fuchsia->plum).
  LinearGradient get cardGradient {
    final hsl = HSLColor.fromColor(color);
    if (hsl.saturation < 0.08) {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF282B36),
          Color(0xFF1A1C24),
          Color(0xFF0E1015),
        ],
        stops: [0.0, 0.52, 1.0],
      );
    }

    final double h = hsl.hue;
    final double shift = (h >= 75 && h <= 185)
        ? 26.0
        : (h >= 295 || h <= 24)
            ? -28.0
            : (h >= 186 && h <= 294)
                ? 24.0
                : -22.0;

    final start = HSLColor.fromAHSL(
      1.0,
      h,
      (hsl.saturation * 0.92).clamp(0.45, 0.86),
      0.41,
    ).toColor();

    final mid = HSLColor.fromAHSL(
      1.0,
      (h + shift) % 360.0,
      (hsl.saturation * 0.88).clamp(0.42, 0.84),
      0.32,
    ).toColor();

    final end = HSLColor.fromAHSL(
      1.0,
      (h + shift * 1.8) % 360.0,
      (hsl.saturation * 0.80).clamp(0.38, 0.78),
      0.21,
    ).toColor();

    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [start, mid, end],
      stops: const [0.0, 0.54, 1.0],
    );
  }

  IconData get iconData => iconFromKey(iconKey, type: type, subtype: subtype);

  static IconData iconFromKey(String key, {String? type, String? subtype}) {
    switch (key) {
      case 'Building2':
        return LucideIcons.building2;
      case 'Smartphone':
        return LucideIcons.smartphone;
      case 'Globe':
        return LucideIcons.globe;
      case 'Landmark':
        return LucideIcons.landmark;
      case 'Coins':
        return LucideIcons.coins;
      case 'CreditCard':
        return LucideIcons.creditCard;
      case 'Banknote':
        return LucideIcons.banknote;
      case 'ShieldCheck':
        return LucideIcons.shieldCheck;
      case 'Wallet':
        return LucideIcons.wallet;
      default:
        final sub = (subtype ?? '').toLowerCase();
        if (sub == 'bkash' || sub == 'nagad' || type == 'mobile_wallet') {
          return LucideIcons.smartphone;
        }
        if (sub == 'paypal' || sub == 'wise' || sub == 'stripe' || type == 'online_wallet') {
          return LucideIcons.globe;
        }
        if (type == 'bank') return LucideIcons.landmark;
        if (type == 'cash') return LucideIcons.banknote;
        if (type == 'credit_card') return LucideIcons.creditCard;
        if (type == 'crypto') return LucideIcons.coins;
        return LucideIcons.wallet;
    }
  }

  String get currencySymbol {
    switch (currency.toUpperCase()) {
      case 'BDT':
        return '৳';
      case 'EUR':
        return '€';
      case 'GBP':
        return '£';
      case 'INR':
        return '₹';
      case 'CAD':
        return 'CA\$';
      case 'AUD':
        return 'A\$';
      case 'JPY':
      case 'CNY':
        return '¥';
      case 'BTC':
        return '₿';
      case 'ETH':
        return 'Ξ';
      case 'USD':
        return '\$';
      default:
        return currency.toUpperCase();
    }
  }

  static String formatAmount(double amount, String symbol, {bool showSign = false}) {
    final formatter = NumberFormat('#,##0.##');
    final formatted = formatter.format(amount.abs());
    if (amount < 0) return '-$symbol$formatted';
    if (showSign && amount > 0) return '+$symbol$formatted';
    return '$symbol$formatted';
  }

  String get formattedBalance => formatAmount(currentBalance, currencySymbol);

  String get typeLabel {
    switch (type) {
      case 'bank':
        return 'Bank';
      case 'mobile_wallet':
        return 'Mobile Wallet';
      case 'online_wallet':
        return 'Online Wallet';
      case 'cash':
        return 'Cash';
      case 'credit_card':
        return 'Credit Card';
      case 'crypto':
        return 'Crypto';
      case 'investment':
        return 'Investment';
      case 'savings':
        return 'Savings';
      case 'fdr':
        return 'FDR';
      case 'dps':
        return 'DPS';
      default:
        return 'Custom';
    }
  }

  String get groupKey {
    if (isSavings) return 'Savings';
    switch (type) {
      case 'mobile_wallet':
        return 'Mobile Wallets';
      case 'bank':
        return 'Banks';
      case 'cash':
        return 'Cash';
      case 'credit_card':
        return 'Credit Cards';
      default:
        return 'Online & Crypto';
    }
  }

  bool get isCreditCard => type == 'credit_card';
  bool get isFdr => (subtype ?? '').toLowerCase() == 'fdr' || type == 'fdr';
  bool get isDps => (subtype ?? '').toLowerCase() == 'dps' || type == 'dps';
  bool get isSavings => type == 'investment' || type == 'savings' || isFdr || isDps;

  double get creditUsed => (isCreditCard && currentBalance < 0)
      ? currentBalance.abs()
      : (isCreditCard ? currentBalance.abs() : 0.0);
  double get creditAvailable => ((creditLimit ?? 0) - creditUsed).clamp(0.0, double.infinity);
  double get creditUtilization =>
      (creditLimit ?? 0) > 0 ? (creditUsed / creditLimit!).clamp(0.0, 1.0) : 0.0;
  double get remainingStatement => (statementBalance ?? creditUsed).clamp(0.0, double.infinity);
  int get daysUntilMaturity =>
      maturityDate != null ? maturityDate!.difference(DateTime.now()).inDays.clamp(0, 99999) : 0;
  double get dpsProgress =>
      (totalInstallments ?? 0) > 0 ? ((paidInstallments ?? 0) / totalInstallments!).clamp(0.0, 1.0) : 0.0;
  double get fdrProgress => (1.0 - (daysUntilMaturity / 365.0)).clamp(0.05, 1.0);
}

class AccountsSummary {
  final double totalBalance;
  final double netWorth;
  final int accountsCount;

  const AccountsSummary({
    this.totalBalance = 0.0,
    this.netWorth = 0.0,
    this.accountsCount = 0,
  });

  factory AccountsSummary.fromJson(Map<String, dynamic> json) {
    return AccountsSummary(
      totalBalance: (json['totalBalance'] as num?)?.toDouble() ?? 0.0,
      netWorth: (json['netWorth'] as num?)?.toDouble() ?? 0.0,
      accountsCount: (json['accountsCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class AccountsResponse {
  final List<FinancialAccount> accounts;
  final AccountsSummary? summary;

  const AccountsResponse({required this.accounts, this.summary});
}
