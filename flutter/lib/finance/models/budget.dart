class BudgetModel {
  final String id;
  final String name;
  final String type; // 'budget' | 'savings'
  final double targetAmount;
  final double currentAmount;
  final String? period; // 'weekly' | 'monthly' | 'yearly'
  final String? category;
  final String? startDate;
  final String? deadlineDate;
  final int isSpecial;
  final String? createdAt;
  final double percentSpent;
  final String status; // 'on-track' | 'warning' | 'exceeded'
  final double remaining;

  const BudgetModel({
    required this.id,
    required this.name,
    this.type = 'budget',
    required this.targetAmount,
    required this.currentAmount,
    this.period,
    this.category,
    this.startDate,
    this.deadlineDate,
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
    return BudgetModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Budget',
      type: json['type']?.toString() ?? 'budget',
      targetAmount: target,
      currentAmount: current,
      period: json['period']?.toString(),
      category: json['category']?.toString(),
      startDate: json['startDate']?.toString(),
      deadlineDate: json['deadlineDate']?.toString(),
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

  const BudgetsOverview({
    required this.totalTarget,
    required this.totalSpent,
    required this.totalRemaining,
    required this.overallPercent,
  });

  factory BudgetsOverview.fromJson(Map<String, dynamic> json) {
    return BudgetsOverview(
      totalTarget: (json['totalTarget'] as num?)?.toDouble() ?? 0.0,
      totalSpent: (json['totalSpent'] as num?)?.toDouble() ?? 0.0,
      totalRemaining: (json['totalRemaining'] as num?)?.toDouble() ?? 0.0,
      overallPercent: (json['overallPercent'] as num?)?.toDouble() ?? 0.0,
    );
  }

  /// Remaining allowance percentage (used by BudgetsPanel radial ring).
  double get balancePercentage =>
      totalTarget > 0 ? ((totalRemaining / totalTarget) * 100).clamp(0.0, 100.0) : 0.0;
}

class BudgetsResponse {
  final List<BudgetModel> budgets;
  final BudgetsOverview overview;

  const BudgetsResponse({
    required this.budgets,
    required this.overview,
  });

  factory BudgetsResponse.fromJson(Map<String, dynamic> json) {
    final list = json['budgets'] as List? ?? [];
    final ov = json['overview'] as Map<String, dynamic>? ?? const {};
    return BudgetsResponse(
      budgets: list
          .whereType<Map<String, dynamic>>()
          .map(BudgetModel.fromJson)
          .toList(),
      overview: BudgetsOverview.fromJson(ov),
    );
  }
}
