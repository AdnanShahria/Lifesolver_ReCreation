import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../_core/offline/offline_store.dart';

class AccountVisualMeta {
  final String? customIconDataUrl;
  final String? customCardImageDataUrl;
  final String? customCardPattern;

  const AccountVisualMeta({
    this.customIconDataUrl,
    this.customCardImageDataUrl,
    this.customCardPattern,
  });

  factory AccountVisualMeta.fromJson(Map<String, dynamic> json) {
    return AccountVisualMeta(
      customIconDataUrl: json['customIconDataUrl']?.toString(),
      customCardImageDataUrl: json['customCardImageDataUrl']?.toString(),
      customCardPattern: json['customCardPattern']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        if (customIconDataUrl != null) 'customIconDataUrl': customIconDataUrl,
        if (customCardImageDataUrl != null) 'customCardImageDataUrl': customCardImageDataUrl,
        if (customCardPattern != null) 'customCardPattern': customCardPattern,
      };
}

class BudgetExtendedMeta {
  final int? durationDays;
  final String? startDate;
  final String? endDate;
  final int? warningThreshold;
  final bool? rollover;
  final String? notes;

  const BudgetExtendedMeta({
    this.durationDays,
    this.startDate,
    this.endDate,
    this.warningThreshold,
    this.rollover,
    this.notes,
  });

  factory BudgetExtendedMeta.fromJson(Map<String, dynamic> json) {
    return BudgetExtendedMeta(
      durationDays: (json['durationDays'] as num?)?.toInt(),
      startDate: json['startDate']?.toString(),
      endDate: json['endDate']?.toString(),
      warningThreshold: (json['warningThreshold'] as num?)?.toInt(),
      rollover: json['rollover'] as bool?,
      notes: json['notes']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        if (durationDays != null) 'durationDays': durationDays,
        if (startDate != null) 'startDate': startDate,
        if (endDate != null) 'endDate': endDate,
        if (warningThreshold != null) 'warningThreshold': warningThreshold,
        if (rollover != null) 'rollover': rollover,
        if (notes != null) 'notes': notes,
      };
}

class BillPricePoint {
  final String date;
  final double price;
  final String? note;

  const BillPricePoint({
    required this.date,
    required this.price,
    this.note,
  });

  factory BillPricePoint.fromJson(Map<String, dynamic> json) {
    return BillPricePoint(
      date: json['date']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      note: json['note']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date,
        'price': price,
        if (note != null) 'note': note,
      };
}

class BillMonthlyPayment {
  final String id;
  final String monthKey;
  final String monthLabel;
  final double amountPaid;
  final double? discountApplied;
  final String paidDate;
  final String? note;

  const BillMonthlyPayment({
    required this.id,
    required this.monthKey,
    required this.monthLabel,
    required this.amountPaid,
    this.discountApplied,
    required this.paidDate,
    this.note,
  });

  factory BillMonthlyPayment.fromJson(Map<String, dynamic> json) {
    return BillMonthlyPayment(
      id: json['id']?.toString() ?? '',
      monthKey: json['monthKey']?.toString() ?? '',
      monthLabel: json['monthLabel']?.toString() ?? '',
      amountPaid: (json['amountPaid'] as num?)?.toDouble() ?? 0.0,
      discountApplied: (json['discountApplied'] as num?)?.toDouble(),
      paidDate: json['paidDate']?.toString() ?? '',
      note: json['note']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'monthKey': monthKey,
        'monthLabel': monthLabel,
        'amountPaid': amountPaid,
        if (discountApplied != null) 'discountApplied': discountApplied,
        'paidDate': paidDate,
        if (note != null) 'note': note,
      };
}

class BillExtendedMeta {
  final String? accountId;
  final String? accountName;
  final String? accountColor;
  final int? reminderDays;
  final String? notes;
  final String? startedAt;
  final int? durationMonths;
  final double? baseAmount;
  final double? discountAmount;
  final List<BillPricePoint> priceHistory;
  final List<BillMonthlyPayment> monthlyPayments;

  const BillExtendedMeta({
    this.accountId,
    this.accountName,
    this.accountColor,
    this.reminderDays,
    this.notes,
    this.startedAt,
    this.durationMonths,
    this.baseAmount,
    this.discountAmount,
    this.priceHistory = const [],
    this.monthlyPayments = const [],
  });

  factory BillExtendedMeta.fromJson(Map<String, dynamic> json) {
    return BillExtendedMeta(
      accountId: json['accountId']?.toString(),
      accountName: json['accountName']?.toString(),
      accountColor: json['accountColor']?.toString(),
      reminderDays: (json['reminderDays'] as num?)?.toInt(),
      notes: json['notes']?.toString(),
      startedAt: json['startedAt']?.toString(),
      durationMonths: (json['durationMonths'] as num?)?.toInt(),
      baseAmount: (json['baseAmount'] as num?)?.toDouble(),
      discountAmount: (json['discountAmount'] as num?)?.toDouble(),
      priceHistory: (json['priceHistory'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(BillPricePoint.fromJson)
          .toList(),
      monthlyPayments: (json['monthlyPayments'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(BillMonthlyPayment.fromJson)
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        if (accountId != null) 'accountId': accountId,
        if (accountName != null) 'accountName': accountName,
        if (accountColor != null) 'accountColor': accountColor,
        if (reminderDays != null) 'reminderDays': reminderDays,
        if (notes != null) 'notes': notes,
        if (startedAt != null) 'startedAt': startedAt,
        if (durationMonths != null) 'durationMonths': durationMonths,
        if (baseAmount != null) 'baseAmount': baseAmount,
        if (discountAmount != null) 'discountAmount': discountAmount,
        if (priceHistory.isNotEmpty)
          'priceHistory': priceHistory.map((e) => e.toJson()).toList(),
        if (monthlyPayments.isNotEmpty)
          'monthlyPayments': monthlyPayments.map((e) => e.toJson()).toList(),
      };
}

class LoanExtendedMeta {
  final String? installmentSchedule; // 'one_time' | 'weekly' | 'monthly'
  final String? accountId;
  final String? accountName;
  final String? priority; // 'normal' | 'urgent'

  const LoanExtendedMeta({
    this.installmentSchedule,
    this.accountId,
    this.accountName,
    this.priority,
  });

  factory LoanExtendedMeta.fromJson(Map<String, dynamic> json) {
    return LoanExtendedMeta(
      installmentSchedule: json['installmentSchedule']?.toString(),
      accountId: json['accountId']?.toString(),
      accountName: json['accountName']?.toString(),
      priority: json['priority']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        if (installmentSchedule != null) 'installmentSchedule': installmentSchedule,
        if (accountId != null) 'accountId': accountId,
        if (accountName != null) 'accountName': accountName,
        if (priority != null) 'priority': priority,
      };
}

/// Port of Web `financeCustomMeta.ts` backed by FlutterSecureStorage + in-memory cache,
/// strictly scoped per authenticated userId.
class FinanceCustomMetaStore {
  static const _accKeyPrefix = 'lifesolver_finance_account_visual_meta_v1';
  static const _budgetKeyPrefix = 'lifesolver_finance_budget_meta_v1';
  static const _billKeyPrefix = 'lifesolver_finance_bill_meta_v1';
  static const _loanKeyPrefix = 'lifesolver_finance_loan_meta_v1';
  static const _storage = FlutterSecureStorage();

  static Map<String, AccountVisualMeta> _accounts = {};
  static Map<String, BudgetExtendedMeta> _budgets = {};
  static Map<String, BillExtendedMeta> _bills = {};
  static Map<String, LoanExtendedMeta> _loans = {};
  static bool _loaded = false;
  static String? _loadedUserId;

  static String _scope(String? userId) {
    final resolved = (userId ?? OfflineStore.ownerUserId)?.trim();
    return (resolved != null && resolved.isNotEmpty) ? resolved : 'anon';
  }

  static String _k(String prefix, String userId) => '${prefix}_$userId';

  static void reset() {
    _accounts = {};
    _budgets = {};
    _bills = {};
    _loans = {};
    _loaded = false;
    _loadedUserId = null;
  }

  static Future<void> ensureLoaded({String? userId}) async {
    final activeUser = _scope(userId);
    if (_loaded && _loadedUserId == activeUser) return;
    if (_loadedUserId != null && _loadedUserId != activeUser) {
      reset();
    }
    _loadedUserId = activeUser;
    try {
      final results = await Future.wait([
        _storage.read(key: _k(_accKeyPrefix, activeUser)),
        _storage.read(key: _k(_budgetKeyPrefix, activeUser)),
        _storage.read(key: _k(_billKeyPrefix, activeUser)),
        _storage.read(key: _k(_loanKeyPrefix, activeUser)),
      ]);
      if (results[0] != null && results[0]!.isNotEmpty) {
        final raw = jsonDecode(results[0]!) as Map<String, dynamic>;
        _accounts = raw.map((k, v) => MapEntry(k, AccountVisualMeta.fromJson(v as Map<String, dynamic>)));
      }
      if (results[1] != null && results[1]!.isNotEmpty) {
        final raw = jsonDecode(results[1]!) as Map<String, dynamic>;
        _budgets = raw.map((k, v) => MapEntry(k, BudgetExtendedMeta.fromJson(v as Map<String, dynamic>)));
      }
      if (results[2] != null && results[2]!.isNotEmpty) {
        final raw = jsonDecode(results[2]!) as Map<String, dynamic>;
        _bills = raw.map((k, v) => MapEntry(k, BillExtendedMeta.fromJson(v as Map<String, dynamic>)));
      }
      if (results[3] != null && results[3]!.isNotEmpty) {
        final raw = jsonDecode(results[3]!) as Map<String, dynamic>;
        _loans = raw.map((k, v) => MapEntry(k, LoanExtendedMeta.fromJson(v as Map<String, dynamic>)));
      }
    } catch (_) {}
    _loaded = true;
  }

  static AccountVisualMeta getAccountVisualMeta(String accountId) {
    return _accounts[accountId] ?? const AccountVisualMeta();
  }

  static Future<void> saveAccountVisualMeta(String accountId, AccountVisualMeta meta) async {
    await ensureLoaded();
    final activeUser = _scope(_loadedUserId);
    _accounts[accountId] = meta;
    try {
      await _storage.write(
        key: _k(_accKeyPrefix, activeUser),
        value: jsonEncode(_accounts.map((k, v) => MapEntry(k, v.toJson()))),
      );
    } catch (_) {}
  }

  static BudgetExtendedMeta getBudgetExtendedMeta(String idOrName) {
    return _budgets[idOrName] ?? _budgets[idOrName.trim().toLowerCase()] ?? const BudgetExtendedMeta();
  }

  static Future<void> saveBudgetExtendedMeta(String idOrName, BudgetExtendedMeta meta) async {
    await ensureLoaded();
    final activeUser = _scope(_loadedUserId);
    _budgets[idOrName] = meta;
    try {
      await _storage.write(
        key: _k(_budgetKeyPrefix, activeUser),
        value: jsonEncode(_budgets.map((k, v) => MapEntry(k, v.toJson()))),
      );
    } catch (_) {}
  }

  static BillExtendedMeta getBillExtendedMeta(String idOrName) {
    return _bills[idOrName] ?? _bills[idOrName.trim().toLowerCase()] ?? const BillExtendedMeta();
  }

  static Future<void> saveBillExtendedMeta(String idOrName, BillExtendedMeta meta) async {
    await ensureLoaded();
    final activeUser = _scope(_loadedUserId);
    _bills[idOrName] = meta;
    try {
      await _storage.write(
        key: _k(_billKeyPrefix, activeUser),
        value: jsonEncode(_bills.map((k, v) => MapEntry(k, v.toJson()))),
      );
    } catch (_) {}
  }

  static LoanExtendedMeta getLoanExtendedMeta(String idOrName) {
    return _loans[idOrName] ?? _loans[idOrName.trim().toLowerCase()] ?? const LoanExtendedMeta();
  }

  static Future<void> saveLoanExtendedMeta(String idOrName, LoanExtendedMeta meta) async {
    await ensureLoaded();
    final activeUser = _scope(_loadedUserId);
    _loans[idOrName] = meta;
    try {
      await _storage.write(
        key: _k(_loanKeyPrefix, activeUser),
        value: jsonEncode(_loans.map((k, v) => MapEntry(k, v.toJson()))),
      );
    } catch (_) {}
  }
}
