import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class TransactionItem {
  final String id;
  final String type; // 'income' | 'expense'
  final double amount;
  final String category;
  final String? description;
  final String? payee;
  final String date; // YYYY-MM-DD
  final String? accountId;
  final String? accountName;
  final String? accountColor;
  final String? accountIcon;
  final String? transferId;
  final int isSpecial; // 0 = regular, 1 = capital
  final String? budgetId;
  final String? taskId;
  final String? receiptUrl;
  final List<String> tags;
  final String? createdAt;

  const TransactionItem({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    this.description,
    this.payee,
    required this.date,
    this.accountId,
    this.accountName,
    this.accountColor,
    this.accountIcon,
    this.transferId,
    this.isSpecial = 0,
    this.budgetId,
    this.taskId,
    this.receiptUrl,
    this.tags = const [],
    this.createdAt,
  });

  factory TransactionItem.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    final parsedTags = rawTags is List
        ? rawTags.map((e) => e.toString()).toList()
        : const <String>[];
    return TransactionItem(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'expense',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      category: json['category']?.toString() ?? 'Miscellaneous',
      description: json['description']?.toString(),
      payee: json['payee']?.toString(),
      date: json['date']?.toString() ?? DateTime.now().toIso8601String().split('T').first,
      accountId: json['accountId']?.toString(),
      accountName: json['accountName']?.toString(),
      accountColor: json['accountColor']?.toString(),
      accountIcon: json['accountIcon']?.toString(),
      transferId: json['transferId']?.toString(),
      isSpecial: (json['isSpecial'] as num?)?.toInt() ?? 0,
      budgetId: json['budgetId']?.toString(),
      taskId: json['taskId']?.toString(),
      receiptUrl: json['receiptUrl']?.toString(),
      tags: parsedTags,
      createdAt: json['createdAt']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'amount': amount,
      'category': category,
      'description': description,
      'payee': payee,
      'date': date,
      'accountId': accountId,
      'accountName': accountName,
      'accountColor': accountColor,
      'transferId': transferId,
      'isSpecial': isSpecial,
      'budgetId': budgetId,
      'taskId': taskId,
      if (receiptUrl != null) 'receiptUrl': receiptUrl,
      if (createdAt != null) 'createdAt': createdAt,
    };
  }

  bool get isIncome => type == 'income';

  /// Clean bill payment prefix matching Web Overview & LedgerTable.
  String get displayTitle {
    if (payee != null && payee!.trim().isNotEmpty) return payee!.trim();
    if (description != null && RegExp(r'^Bill Payment:', caseSensitive: false).hasMatch(description!)) {
      final cleaned = description!.replaceFirst(RegExp(r'^Bill Payment:\s*', caseSensitive: false), '').trim();
      if (cleaned.isNotEmpty) return cleaned;
    }
    return category;
  }

  String get displayNote {
    if (description != null && RegExp(r'^Bill Payment:', caseSensitive: false).hasMatch(description!)) {
      return 'Recurring bill payment';
    }
    return description ?? '';
  }

  Color get categoryColor {
    switch (category.toLowerCase()) {
      case 'shopping':
      case 'groceries':
        return const Color(0xFFF43F5E);
      case 'beauty':
      case 'beauty & health':
        return const Color(0xFFEC4899);
      case 'pet':
      case 'pets':
        return const Color(0xFF14B8A6);
      case 'entertainment':
        return const Color(0xFF8B5CF6);
      case 'home':
      case 'home & rent':
        return const Color(0xFF3B82F6);
      case 'donate':
      case 'donate & charity':
        return const Color(0xFFD946EF);
      case 'gift':
        return const Color(0xFFEC4899);
      case 'food':
      case 'food & dining':
        return const Color(0xFFF97316);
      case 'snacks':
      case 'snacks & coffee':
        return const Color(0xFFF59E0B);
      case 'salary':
      case 'salary / wages':
        return const Color(0xFF10B981);
      case 'investments':
        return const Color(0xFF10B981);
      default:
        return const Color(0xFF8B5CF6);
    }
  }

  Color get iconColor => categoryColor;
  Color get pastelColor => categoryColor.withValues(alpha: 0.16);
  IconData get iconData => categoryIcon;

  IconData get categoryIcon {
    switch (category.toLowerCase()) {
      case 'shopping':
        return LucideIcons.shoppingBag;
      case 'beauty':
      case 'beauty & health':
        return LucideIcons.sparkles;
      case 'pet':
      case 'pets':
        return LucideIcons.heart;
      case 'entertainment':
        return LucideIcons.tv;
      case 'home':
      case 'home & rent':
        return LucideIcons.home;
      case 'donate':
      case 'donate & charity':
        return LucideIcons.heartHandshake;
      case 'gift':
        return LucideIcons.gift;
      case 'food':
      case 'food & dining':
        return LucideIcons.utensils;
      case 'snacks':
      case 'snacks & coffee':
        return LucideIcons.coffee;
      case 'salary':
      case 'salary / wages':
        return LucideIcons.dollarSign;
      case 'investments':
        return LucideIcons.trendingUp;
      default:
        return LucideIcons.tag;
    }
  }
}

class LedgerSummary {
  final double totalBalance;
  final double regularBalance;
  final double regularIncome;
  final double regularExpense;
  final double specialBalance;
  final double specialIncome;
  final double specialExpense;
  final double monthlyIncome;
  final double monthlyExpense;
  final double netSavingsRate;

  const LedgerSummary({
    this.totalBalance = 0.0,
    this.regularBalance = 0.0,
    this.regularIncome = 0.0,
    this.regularExpense = 0.0,
    this.specialBalance = 0.0,
    this.specialIncome = 0.0,
    this.specialExpense = 0.0,
    this.monthlyIncome = 0.0,
    this.monthlyExpense = 0.0,
    this.netSavingsRate = 0.0,
  });

  factory LedgerSummary.fromJson(Map<String, dynamic> json) {
    return LedgerSummary(
      totalBalance: (json['totalBalance'] as num?)?.toDouble() ?? 0.0,
      regularBalance: (json['regularBalance'] as num?)?.toDouble() ?? 0.0,
      regularIncome: (json['regularIncome'] as num?)?.toDouble() ?? 0.0,
      regularExpense: (json['regularExpense'] as num?)?.toDouble() ?? 0.0,
      specialBalance: (json['specialBalance'] as num?)?.toDouble() ?? 0.0,
      specialIncome: (json['specialIncome'] as num?)?.toDouble() ?? 0.0,
      specialExpense: (json['specialExpense'] as num?)?.toDouble() ?? 0.0,
      monthlyIncome: (json['monthlyIncome'] as num?)?.toDouble() ?? 0.0,
      monthlyExpense: (json['monthlyExpense'] as num?)?.toDouble() ?? 0.0,
      netSavingsRate: (json['netSavingsRate'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class LedgerResponse {
  final List<TransactionItem> transactions;
  final String? nextCursor;
  final LedgerSummary summary;

  const LedgerResponse({
    required this.transactions,
    this.nextCursor,
    required this.summary,
  });

  factory LedgerResponse.fromJson(Map<String, dynamic> json) {
    final list = json['transactions'] as List? ?? [];
    final sumMap = json['summary'] as Map<String, dynamic>? ?? const {};
    return LedgerResponse(
      transactions: list
          .whereType<Map<String, dynamic>>()
          .map(TransactionItem.fromJson)
          .toList(),
      nextCursor: json['nextCursor']?.toString(),
      summary: LedgerSummary.fromJson(sumMap),
    );
  }
}
