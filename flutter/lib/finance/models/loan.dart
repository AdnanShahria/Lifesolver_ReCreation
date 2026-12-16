class LoanModel {
  final String id;
  final String type; // 'given' | 'taken'
  final String personName;
  final String? contactInfo;
  final double principalAmount;
  final double paidAmount;
  final double interestRate;
  final String? dueDate;
  final String status; // 'active' | 'settled' | 'overdue'
  final String? notes;
  final String? createdAt;
  final double remainingAmount;
  final double progressPercent;

  const LoanModel({
    required this.id,
    required this.type,
    required this.personName,
    this.contactInfo,
    required this.principalAmount,
    this.paidAmount = 0.0,
    this.interestRate = 0.0,
    this.dueDate,
    this.status = 'active',
    this.notes,
    this.createdAt,
    required this.remainingAmount,
    required this.progressPercent,
  });

  factory LoanModel.fromJson(Map<String, dynamic> json) {
    final principal = (json['principalAmount'] as num?)?.toDouble() ?? 0.0;
    final paid = (json['paidAmount'] as num?)?.toDouble() ?? 0.0;
    final rem = (json['remainingAmount'] as num?)?.toDouble() ??
        (principal - paid).clamp(0.0, double.infinity);
    final pct = (json['progressPercent'] as num?)?.toDouble() ??
        (principal > 0 ? ((paid / principal) * 100.0).clamp(0.0, 100.0) : 0.0);
    return LoanModel(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'given',
      personName: json['personName']?.toString() ?? 'Person',
      contactInfo: json['contactInfo']?.toString(),
      principalAmount: principal,
      paidAmount: paid,
      interestRate: (json['interestRate'] as num?)?.toDouble() ?? 0.0,
      dueDate: json['dueDate']?.toString(),
      status: json['status']?.toString() ?? 'active',
      notes: json['notes']?.toString(),
      createdAt: json['createdAt']?.toString(),
      remainingAmount: rem,
      progressPercent: pct,
    );
  }
}

class LoansSummary {
  final double totalReceivable;
  final double totalPayable;
  final double netDebt;
  final int totalLoansCount;
  final int settledCount;

  const LoansSummary({
    this.totalReceivable = 0.0,
    this.totalPayable = 0.0,
    this.netDebt = 0.0,
    this.totalLoansCount = 0,
    this.settledCount = 0,
  });

  factory LoansSummary.fromJson(Map<String, dynamic> json) {
    return LoansSummary(
      totalReceivable: (json['totalReceivable'] as num?)?.toDouble() ?? 0.0,
      totalPayable: (json['totalPayable'] as num?)?.toDouble() ?? 0.0,
      netDebt: (json['netDebt'] as num?)?.toDouble() ?? 0.0,
      totalLoansCount: (json['totalLoansCount'] as num?)?.toInt() ?? 0,
      settledCount: (json['settledCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class LoansResponse {
  final List<LoanModel> loans;
  final LoansSummary summary;

  const LoansResponse({
    required this.loans,
    required this.summary,
  });

  factory LoansResponse.fromJson(Map<String, dynamic> json) {
    final list = json['loans'] as List? ?? [];
    final sum = json['summary'] as Map<String, dynamic>? ?? const {};
    return LoansResponse(
      loans: list
          .whereType<Map<String, dynamic>>()
          .map(LoanModel.fromJson)
          .toList(),
      summary: LoansSummary.fromJson(sum),
    );
  }
}
