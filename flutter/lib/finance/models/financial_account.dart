import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

class FinancialAccount {
  final String id;
  final String name;
  final String type; // 'bank' | 'mobile_wallet' | 'online_wallet' | 'cash' | 'credit_card' | 'crypto' | 'investment' | 'custom'
  final String? subtype; // 'bkash' | 'nagad' | 'paypal' | 'wise' | 'stripe' | 'crypto'
  final String currency; // 'BDT' | 'USD' | 'EUR' | 'GBP' | 'BTC' | 'ETH'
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

  const FinancialAccount({
    required this.id,
    required this.name,
    required this.type,
    this.subtype,
    this.currency = 'USD',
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
    );
  }

  factory FinancialAccount.fromJson(Map<String, dynamic> json) {
    return FinancialAccount(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Account',
      type: json['type'] as String? ?? 'custom',
      subtype: json['subtype'] as String?,
      currency: json['currency'] as String? ?? 'USD',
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
      colorHex: json['color'] as String? ?? json['colorHex'] as String? ?? '#8B5CF6',
      iconKey: json['icon'] as String? ?? json['iconKey'] as String? ?? 'Wallet',
      isActive: (json['isActive'] is int ? json['isActive'] == 1 : json['isActive'] as bool? ?? true),
      excludeFromNetWorth: (json['excludeFromNetWorth'] is int ? json['excludeFromNetWorth'] == 1 : json['excludeFromNetWorth'] as bool? ?? false),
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
      if (statementBalance != null) 'statementBalance': statementBalance,
      if (minimumDue != null) 'minimumDue': minimumDue,
      if (dueDate != null) 'dueDate': dueDate!.toIso8601String(),
      if (unbilledAmount != null) 'unbilledAmount': unbilledAmount,
      if (interestRate != null) 'interestRate': interestRate,
      if (maturityAmount != null) 'maturityAmount': maturityAmount,
      if (maturityDate != null) 'maturityDate': maturityDate!.toIso8601String(),
      if (monthlyInstallment != null) 'monthlyInstallment': monthlyInstallment,
      if (paidInstallments != null) 'paidInstallments': paidInstallments,
      if (totalInstallments != null) 'totalInstallments': totalInstallments,
      'color': colorHex,
      'icon': iconKey,
      'isActive': isActive ? 1 : 0,
      'excludeFromNetWorth': excludeFromNetWorth ? 1 : 0,
    };
  }

  Color get color {
    try {
      final hex = colorHex.replaceAll('#', '');
      return Color(int.parse('FF$hex', radix: 16));
    } catch (_) {
      return const Color(0xFF8B5CF6);
    }
  }

  IconData get iconData {
    final sub = (subtype ?? '').toLowerCase();
    if (isDps) return LucideIcons.piggyBank;
    if (isFdr) return LucideIcons.lock;
    if (isSavings) return LucideIcons.trendingUp;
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
      case 'BTC':
        return '₿';
      case 'ETH':
        return 'Ξ';
      case 'USD':
      default:
        return '\$';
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
    if (isDps) return 'DPS';
    if (isFdr) return 'Fixed Deposit';
    if (isSavings) return 'Savings';
    switch (type) {
      case 'mobile_wallet':
        return 'Mobile Wallet';
      case 'bank':
        return 'Bank';
      case 'cash':
        return 'Cash';
      case 'credit_card':
        return 'Credit Card';
      case 'online_wallet':
        return 'Online Wallet';
      case 'crypto':
        return 'Crypto';
      default:
        return 'Account';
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

  double get creditUsed => currentBalance.abs();
  double get creditAvailable => ((creditLimit ?? 0) - creditUsed).clamp(0.0, double.infinity);
  double get creditUtilization => (creditLimit ?? 0) > 0 ? (creditUsed / creditLimit!).clamp(0.0, 1.0) : 0.0;
  double get remainingStatement => (statementBalance ?? creditUsed).clamp(0.0, double.infinity);
  int get daysUntilMaturity => maturityDate != null ? maturityDate!.difference(DateTime.now()).inDays.clamp(0, 99999) : 0;
  double get dpsProgress => (totalInstallments ?? 0) > 0 ? ((paidInstallments ?? 0) / totalInstallments!).clamp(0.0, 1.0) : 0.0;
  double get fdrProgress => (1.0 - (daysUntilMaturity / 365.0)).clamp(0.05, 1.0);
}
