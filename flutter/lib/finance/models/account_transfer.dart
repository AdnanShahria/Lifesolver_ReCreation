class AccountTransfer {
  final String id;
  final String fromAccountId;
  final String toAccountId;
  final double amount;
  final double destinationAmount;
  final double exchangeRate;
  final double feeAmount;
  final String date;
  final String? notes;
  final String? fromAccountName;
  final String? fromAccountCurrency;
  final String? fromAccountColor;
  final String? toAccountName;
  final String? toAccountCurrency;
  final String? toAccountColor;
  final String? createdAt;

  const AccountTransfer({
    required this.id,
    required this.fromAccountId,
    required this.toAccountId,
    required this.amount,
    required this.destinationAmount,
    this.exchangeRate = 1.0,
    this.feeAmount = 0.0,
    required this.date,
    this.notes,
    this.fromAccountName,
    this.fromAccountCurrency,
    this.fromAccountColor,
    this.toAccountName,
    this.toAccountCurrency,
    this.toAccountColor,
    this.createdAt,
  });

  factory AccountTransfer.fromJson(Map<String, dynamic> json) {
    return AccountTransfer(
      id: json['id']?.toString() ?? '',
      fromAccountId: json['fromAccountId']?.toString() ?? '',
      toAccountId: json['toAccountId']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      destinationAmount: (json['destinationAmount'] as num?)?.toDouble() ??
          (json['amount'] as num?)?.toDouble() ??
          0.0,
      exchangeRate: (json['exchangeRate'] as num?)?.toDouble() ?? 1.0,
      feeAmount: (json['feeAmount'] as num?)?.toDouble() ?? 0.0,
      date: json['date']?.toString() ?? '',
      notes: json['notes']?.toString(),
      fromAccountName: json['fromAccountName']?.toString(),
      fromAccountCurrency: json['fromAccountCurrency']?.toString(),
      fromAccountColor: json['fromAccountColor']?.toString(),
      toAccountName: json['toAccountName']?.toString(),
      toAccountCurrency: json['toAccountCurrency']?.toString(),
      toAccountColor: json['toAccountColor']?.toString(),
      createdAt: json['createdAt']?.toString(),
    );
  }
}
