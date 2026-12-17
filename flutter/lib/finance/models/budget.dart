class BudgetModel {
  static const String monthlyOverallCategory = '__monthly_overall__';
  static const String overallPeriodCategory = '__overall__';

  final String id;
  final String name;
  final String type; // 'budget' | 'savings'
  final double targetAmount;
  final double currentAmount;
  final String? period; // 'weekly' | 'monthly' | 'yearly'
  final String? category;
  final String? startDate;
  final String? endDate;
  final String? deadlineDate;
  final int? durationDays;
  final int? warningThreshold;
  final bool rollover;
  final String? notes;
  final int isSpecial;
  final String? createdAt;
  final double percentSpent;
  final String status; // 'on-track' | 'warning' | 'exceeded'
  final double remaining;

  bool get isMonthlyOverall =>
      (category ?? '').trim().toLowerCase() == monthlyOverallCategory;

  bool get isOverallPeriod {
    final cat = (category ?? '').trim().toLowerCase();
    return cat == monthlyOverallCategory || cat == overallPeriodCategory;
  }

  const BudgetModel({
    required this.id,
    required this.name,
    this.type = 'budget',
    required this.targetAmount,
    required this.currentAmount,
    this.period,
    this.category,
    this.startDate,
    this.endDate,
    this.deadlineDate,
    this.durationDays,
    this.warningThreshold,
    this.rollover = false,
    this.notes,
    this.isSpecial = 0,
    this.createdAt,
    required this.percentSpent,
    required this.status,
    required this.remaining,
  });

  factory BudgetModel.fromJson(Map<String, dynamic> json) {
    final target = (json['targetAmount'] as num?)?.toDouble() ?? 0.0;
    final current = (json['currentAmount'] as num?)?.toDouble() ?? 0.0;
    final pct = (json['percentSpent'] as num?)?.toDouble() ??
        (target > 0 ? (current / target) * 100.0 : 0.0);
    final rem = (json['remaining'] as num?)?.toDouble() ?? (target - current);
    final rawRollover = json['rollover'];
    final parsedRollover = rawRollover is bool
        ? rawRollover
        : ((rawRollover as num?)?.toInt() ?? 0) == 1;
    return BudgetModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Budget',
      type: json['type']?.toString() ?? 'budget',
      targetAmount: target,
      currentAmount: current,
      period: json['period']?.toString(),
      category: json['category']?.toString(),
      startDate: json['startDate']?.toString(),
      endDate: json['endDate']?.toString(),
      deadlineDate: json['deadlineDate']?.toString(),
      durationDays: (json['durationDays'] as num?)?.toInt(),
      warningThreshold: (json['warningThreshold'] as num?)?.toInt(),
      rollover: parsedRollover,
      notes: json['notes']?.toString(),
      isSpecial: (json['isSpecial'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt']?.toString(),
      percentSpent: pct,
      status: json['status']?.toString() ??
          (pct >= 100 ? 'exceeded' : pct >= 80 ? 'warning' : 'on-track'),
      remaining: rem,
    );
  }
}

class BudgetsOverview {
  final double totalTarget;
  final double totalSpent;
  final double totalRemaining;
  final double overallPercent;
  final double monthlyBudgetAmount;
  final double totalMonthlyExpenses;
  final double categoryAllocated;
  final double unallocatedBudget;

  const BudgetsOverview({
    required this.totalTarget,
    required this.totalSpent,
    required this.totalRemaining,
    required this.overallPercent,
    this.monthlyBudgetAmount = 0.0,
    this.totalMonthlyExpenses = 0.0,
    this.categoryAllocated = 0.0,
    this.unallocatedBudget = 0.0,
  });

  factory BudgetsOverview.fromJson(Map<String, dynamic> json) {
    return BudgetsOverview(
      totalTarget: (json['totalTarget'] as num?)?.toDouble() ?? 0.0,
      totalSpent: (json['totalSpent'] as num?)?.toDouble() ?? 0.0,
      totalRemaining: (json['totalRemaining'] as num?)?.toDouble() ?? 0.0,
      overallPercent: (json['overallPercent'] as num?)?.toDouble() ?? 0.0,
      monthlyBudgetAmount: (json['monthlyBudgetAmount'] as num?)?.toDouble() ?? 0.0,
      totalMonthlyExpenses: (json['totalMonthlyExpenses'] as num?)?.toDouble() ?? 0.0,
      categoryAllocated: (json['categoryAllocated'] as num?)?.toDouble() ?? 0.0,
      unallocatedBudget: (json['unallocatedBudget'] as num?)?.toDouble() ?? 0.0,
    );
  }

  /// Remaining allowance percentage (used by BudgetsPanel radial ring).
  double get balancePercentage =>
      totalTarget > 0 ? ((totalRemaining / totalTarget) * 100).clamp(0.0, 100.0) : 0.0;
}

class BudgetsResponse {
  final BudgetModel? monthlyBudget;
  final List<BudgetModel> budgets;
  final BudgetsOverview overview;

  const BudgetsResponse({
    this.monthlyBudget,
    required this.budgets,
    required this.overview,
  });

  factory BudgetsResponse.fromJson(Map<String, dynamic> json) {
    final rawMonthly = json['monthlyBudget'];
    BudgetModel? monthly = rawMonthly is Map<String, dynamic>
        ? BudgetModel.fromJson(rawMonthly)
        : null;

    final list = json['budgets'] as List? ?? [];
    final allParsed = list
        .whereType<Map<String, dynamic>>()
        .map(BudgetModel.fromJson)
        .toList();

    final categoryBudgets = <BudgetModel>[];
    for (final b in allParsed) {
      if (b.isMonthlyOverall) {
        monthly ??= b;
      } else {
        categoryBudgets.add(b);
      }
    }

    final ov = json['overview'] as Map<String, dynamic>? ?? const {};
    var overview = BudgetsOverview.fromJson(ov);
    if (monthly != null) {
      final categoryAllocated = categoryBudgets
          .where((b) => !b.isOverallPeriod)
          .fold<double>(0.0, (acc, b) => acc + b.targetAmount);
      final target = monthly.targetAmount;
      final spent = overview.totalMonthlyExpenses > 0
          ? overview.totalMonthlyExpenses
          : overview.totalSpent;
      final remaining = (target - spent).clamp(0.0, double.infinity);
      overview = BudgetsOverview(
        totalTarget: target,
        totalSpent: spent,
        totalRemaining: remaining,
        overallPercent: target > 0 ? ((spent / target) * 100).roundToDouble() : 0.0,
        monthlyBudgetAmount: target,
        totalMonthlyExpenses: spent,
        categoryAllocated: categoryAllocated,
        unallocatedBudget: (target - categoryAllocated).clamp(0.0, double.infinity),
      );
    }

    return BudgetsResponse(
      monthlyBudget: monthly,
      budgets: categoryBudgets,
      overview: overview,
    );
  }
}
