class SavingsTransaction {
  final String id;
  final String savingsId;
  final String type; // 'deposit' | 'withdraw'
  final double amount;
  final String? description;
  final String date;
  final String? createdAt;

  const SavingsTransaction({
    required this.id,
    required this.savingsId,
    required this.type,
    required this.amount,
    this.description,
    required this.date,
    this.createdAt,
  });

  factory SavingsTransaction.fromJson(Map<String, dynamic> json) {
    return SavingsTransaction(
      id: json['id']?.toString() ?? '',
      savingsId: json['savingsId']?.toString() ?? '',
      type: json['type']?.toString() ?? 'deposit',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      description: json['description']?.toString(),
      date: json['date']?.toString() ?? '',
      createdAt: json['createdAt']?.toString(),
    );
  }
}

class SavingsPot {
  final String id;
  final String name;
  final double targetAmount;
  final double currentAmount;
  final String? period;
  final String? category;
  final String? startDate;
  final String? deadlineDate;
  final int isSpecial;
  final String? createdAt;
  final double progressPercentage;
  final double remainingTarget;
  final List<SavingsTransaction> transactions;

  const SavingsPot({
    required this.id,
    required this.name,
    required this.targetAmount,
    required this.currentAmount,
    this.period,
    this.category,
    this.startDate,
    this.deadlineDate,
    this.isSpecial = 0,
    this.createdAt,
    required this.progressPercentage,
    required this.remainingTarget,
    this.transactions = const [],
  });

  factory SavingsPot.fromJson(Map<String, dynamic> json) {
    final target = (json['targetAmount'] as num?)?.toDouble() ?? 0.0;
    final current = (json['currentAmount'] as num?)?.toDouble() ?? 0.0;
    final pct = (json['progressPercentage'] as num?)?.toDouble() ??
        (target > 0 ? ((current / target) * 100.0).clamp(0.0, 100.0) : 0.0);
    final rem = (json['remainingTarget'] as num?)?.toDouble() ??
        (target - current).clamp(0.0, double.infinity);
    final txRaw = json['transactions'] as List? ?? [];
    return SavingsPot(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Savings Pot',
      targetAmount: target,
      currentAmount: current,
      period: json['period']?.toString(),
      category: json['category']?.toString(),
      startDate: json['startDate']?.toString(),
      deadlineDate: json['deadlineDate']?.toString(),
      isSpecial: (json['isSpecial'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt']?.toString(),
      progressPercentage: pct,
      remainingTarget: rem,
      transactions: txRaw
          .whereType<Map<String, dynamic>>()
          .map(SavingsTransaction.fromJson)
          .toList(),
    );
  }
}

class SavingsSummary {
  final double totalSaved;
  final double totalTarget;
  final double totalRemaining;
  final double overallProgress;
  final int activePotsCount;

  const SavingsSummary({
    this.totalSaved = 0.0,
    this.totalTarget = 0.0,
    this.totalRemaining = 0.0,
    this.overallProgress = 0.0,
    this.activePotsCount = 0,
  });

  factory SavingsSummary.fromJson(Map<String, dynamic> json) {
    return SavingsSummary(
      totalSaved: (json['totalSaved'] as num?)?.toDouble() ?? 0.0,
      totalTarget: (json['totalTarget'] as num?)?.toDouble() ?? 0.0,
      totalRemaining: (json['totalRemaining'] as num?)?.toDouble() ?? 0.0,
      overallProgress: (json['overallProgress'] as num?)?.toDouble() ?? 0.0,
      activePotsCount: (json['activePotsCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class SavingsResponse {
  final List<SavingsPot> savings;
  final SavingsSummary summary;

  const SavingsResponse({
    required this.savings,
    required this.summary,
  });

  factory SavingsResponse.fromJson(Map<String, dynamic> json) {
    final list = json['savings'] as List? ?? [];
    final sum = json['summary'] as Map<String, dynamic>? ?? const {};
    return SavingsResponse(
      savings: list
          .whereType<Map<String, dynamic>>()
          .map(SavingsPot.fromJson)
          .toList(),
      summary: SavingsSummary.fromJson(sum),
    );
  }
}
