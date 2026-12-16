class BillModel {
  final String id;
  final String name;
  final double amount;
  final String category;
  final String recurrencePeriod; // 'monthly' | 'yearly' | 'weekly'
  final String dueDate; // YYYY-MM-DD
  final int autoPay;
  final String status; // 'paid' | 'unpaid' | 'overdue'
  final int daysRemaining;
  final bool isOverdue;
  final String computedStatus;
  final String? createdAt;

  const BillModel({
    required this.id,
    required this.name,
    required this.amount,
    required this.category,
    this.recurrencePeriod = 'monthly',
    required this.dueDate,
    this.autoPay = 0,
    this.status = 'unpaid',
    this.daysRemaining = 0,
    this.isOverdue = false,
    this.computedStatus = 'unpaid',
    this.createdAt,
  });

  factory BillModel.fromJson(Map<String, dynamic> json) {
    final status = json['status']?.toString() ?? 'unpaid';
    return BillModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Bill',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      category: json['category']?.toString() ?? 'Subscriptions & Software',
      recurrencePeriod: json['recurrencePeriod']?.toString() ?? 'monthly',
      dueDate: json['dueDate']?.toString() ?? '',
      autoPay: (json['autoPay'] as num?)?.toInt() ?? 0,
      status: status,
      daysRemaining: (json['daysRemaining'] as num?)?.toInt() ?? 0,
      isOverdue: json['isOverdue'] as bool? ?? (status == 'overdue'),
      computedStatus: json['computedStatus']?.toString() ?? status,
      createdAt: json['createdAt']?.toString(),
    );
  }
}

class BillsSummary {
  final int totalBills;
  final double totalAmount;
  final double paidAmount;
  final double unpaidAmount;
  final int overdueCount;

  const BillsSummary({
    this.totalBills = 0,
    this.totalAmount = 0.0,
    this.paidAmount = 0.0,
    this.unpaidAmount = 0.0,
    this.overdueCount = 0,
  });

  factory BillsSummary.fromJson(Map<String, dynamic> json) {
    return BillsSummary(
      totalBills: (json['totalBills'] as num?)?.toInt() ?? 0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ?? 0.0,
      paidAmount: (json['paidAmount'] as num?)?.toDouble() ?? 0.0,
      unpaidAmount: (json['unpaidAmount'] as num?)?.toDouble() ?? 0.0,
      overdueCount: (json['overdueCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class BillsResponse {
  final List<BillModel> bills;
  final BillsSummary summary;

  const BillsResponse({
    required this.bills,
    required this.summary,
  });

  factory BillsResponse.fromJson(Map<String, dynamic> json) {
    final list = json['bills'] as List? ?? [];
    final sum = json['summary'] as Map<String, dynamic>? ?? const {};
    return BillsResponse(
      bills: list
          .whereType<Map<String, dynamic>>()
          .map(BillModel.fromJson)
          .toList(),
      summary: BillsSummary.fromJson(sum),
    );
  }
}
