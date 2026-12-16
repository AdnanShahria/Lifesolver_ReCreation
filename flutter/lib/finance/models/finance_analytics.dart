import 'package:flutter/material.dart';

class CategorySpend {
  final String category;
  final double currentAmount;
  final double previousAmount;
  final double changePercent;
  final double percentageOfTotal;
  final Color color;

  const CategorySpend({
    required this.category,
    required this.currentAmount,
    this.previousAmount = 0.0,
    this.changePercent = 0.0,
    required this.percentageOfTotal,
    required this.color,
  });

  factory CategorySpend.fromJson(Map<String, dynamic> json, Color fallbackColor) {
    return CategorySpend(
      category: json['category']?.toString() ?? 'Other',
      currentAmount: (json['currentAmount'] as num?)?.toDouble() ?? 0.0,
      previousAmount: (json['previousAmount'] as num?)?.toDouble() ?? 0.0,
      changePercent: (json['changePercent'] as num?)?.toDouble() ?? 0.0,
      percentageOfTotal: (json['percentageOfTotal'] as num?)?.toDouble() ?? 0.0,
      color: fallbackColor,
    );
  }
}

class MonthOverMonth {
  final double currentIncome;
  final double currentExpense;
  final double currentNet;
  final double previousIncome;
  final double previousExpense;
  final double incomeChangePercent;
  final double expenseChangePercent;
  final double netSavingsRate;

  const MonthOverMonth({
    this.currentIncome = 0.0,
    this.currentExpense = 0.0,
    this.currentNet = 0.0,
    this.previousIncome = 0.0,
    this.previousExpense = 0.0,
    this.incomeChangePercent = 0.0,
    this.expenseChangePercent = 0.0,
    this.netSavingsRate = 0.0,
  });

  factory MonthOverMonth.fromJson(Map<String, dynamic> json) {
    return MonthOverMonth(
      currentIncome: (json['currentIncome'] as num?)?.toDouble() ?? 0.0,
      currentExpense: (json['currentExpense'] as num?)?.toDouble() ?? 0.0,
      currentNet: (json['currentNet'] as num?)?.toDouble() ?? 0.0,
      previousIncome: (json['previousIncome'] as num?)?.toDouble() ?? 0.0,
      previousExpense: (json['previousExpense'] as num?)?.toDouble() ?? 0.0,
      incomeChangePercent: (json['incomeChangePercent'] as num?)?.toDouble() ?? 0.0,
      expenseChangePercent: (json['expenseChangePercent'] as num?)?.toDouble() ?? 0.0,
      netSavingsRate: (json['netSavingsRate'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class CashflowPoint {
  final String month;
  final String label;
  final double income;
  final double expense;
  final double net;

  const CashflowPoint({
    required this.month,
    required this.label,
    required this.income,
    required this.expense,
    required this.net,
  });

  factory CashflowPoint.fromJson(Map<String, dynamic> json) {
    return CashflowPoint(
      month: json['month']?.toString() ?? '',
      label: json['label']?.toString() ?? json['month']?.toString() ?? '',
      income: (json['income'] as num?)?.toDouble() ?? 0.0,
      expense: (json['expense'] as num?)?.toDouble() ?? 0.0,
      net: (json['net'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class FinanceAnalyticsModel {
  final MonthOverMonth monthOverMonth;
  final double totalExpense;
  final double totalIncome;
  final List<CategorySpend> topCategories;
  final List<CashflowPoint> cashflowHistory;
  final String? topSpendingCategory;

  const FinanceAnalyticsModel({
    this.monthOverMonth = const MonthOverMonth(),
    required this.totalExpense,
    required this.totalIncome,
    required this.topCategories,
    this.cashflowHistory = const [],
    this.topSpendingCategory,
  });

  static const List<Color> chartPalette = [
    Color(0xFF8B5CF6),
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFF43F5E),
    Color(0xFFEC4899),
    Color(0xFF6366F1),
    Color(0xFF14B8A6),
    Color(0xFFF97316),
    Color(0xFF84CC16),
  ];

  factory FinanceAnalyticsModel.fromJson(Map<String, dynamic> json) {
    final momMap = json['monthOverMonth'] as Map<String, dynamic>? ?? const {};
    final mom = MonthOverMonth.fromJson(momMap);
    final rawCats = json['categoryBreakdown'] as List? ?? [];
    final rawFlow = json['cashflowHistory'] as List? ?? [];

    final cats = <CategorySpend>[];
    for (int i = 0; i < rawCats.length; i++) {
      final item = rawCats[i];
      if (item is Map<String, dynamic>) {
        cats.add(CategorySpend.fromJson(item, chartPalette[i % chartPalette.length]));
      }
    }

    final flow = rawFlow
        .whereType<Map<String, dynamic>>()
        .map(CashflowPoint.fromJson)
        .toList();

    return FinanceAnalyticsModel(
      monthOverMonth: mom,
      totalExpense: mom.currentExpense,
      totalIncome: mom.currentIncome,
      topCategories: cats,
      cashflowHistory: flow,
      topSpendingCategory: json['topSpendingCategory']?.toString(),
    );
  }
}
