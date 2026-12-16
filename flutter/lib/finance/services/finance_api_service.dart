import 'package:dio/dio.dart';
import '../../_core/api_client.dart';
import '../models/account_transfer.dart';
import '../models/bill.dart';
import '../models/budget.dart';
import '../models/finance_analytics.dart';
import '../models/finance_bootstrap.dart';
import '../models/financial_account.dart';
import '../models/loan.dart';
import '../models/savings_pot.dart';
import '../models/transaction.dart';

/// Complete Finance REST API client aligned 1-to-1 with `backend/src/Finance/*`
/// and `frontend/src/Finance/hooks/useFinance.ts`.
class FinanceApiService {
  static Map<String, dynamic> _asMap(dynamic data) =>
      data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};

  static final List<FinancialAccount> defaultSeedAccounts = [
    const FinancialAccount(
      id: 'acc_bkash',
      name: 'bKash Personal',
      type: 'mobile_wallet',
      subtype: 'bkash',
      currency: 'BDT',
      currentBalance: 14500.0,
      initialBalance: 14500.0,
      colorHex: '#EC4899',
      iconKey: 'Smartphone',
    ),
    const FinancialAccount(
      id: 'acc_nagad',
      name: 'Nagad Wallet',
      type: 'mobile_wallet',
      subtype: 'nagad',
      currency: 'BDT',
      currentBalance: 8200.0,
      initialBalance: 8200.0,
      colorHex: '#F97316',
      iconKey: 'Smartphone',
    ),
    const FinancialAccount(
      id: 'acc_paypal',
      name: 'PayPal USD',
      type: 'online_wallet',
      subtype: 'paypal',
      currency: 'USD',
      currentBalance: 840.0,
      initialBalance: 840.0,
      colorHex: '#0A84FF',
      iconKey: 'Globe',
    ),
    const FinancialAccount(
      id: 'acc_chase',
      name: 'CityBank Checking',
      type: 'bank',
      subtype: 'bank',
      currency: 'BDT',
      currentBalance: 78200.0,
      initialBalance: 78200.0,
      colorHex: '#6366F1',
      iconKey: 'Landmark',
    ),
    const FinancialAccount(
      id: 'acc_cash',
      name: 'Cash Wallet',
      type: 'cash',
      subtype: 'cash',
      currency: 'BDT',
      currentBalance: 3730.0,
      initialBalance: 3730.0,
      colorHex: '#10B981',
      iconKey: 'Banknote',
    ),
    const FinancialAccount(
      id: 'acc_card_1',
      name: 'CityBank Visa',
      type: 'credit_card',
      currency: 'BDT',
      currentBalance: -21500.0,
      initialBalance: 0.0,
      creditLimit: 100000.0,
      colorHex: '#1E293B',
      iconKey: 'CreditCard',
    ),
  ];

  // ── Bootstrap ──
  Future<FinanceBootstrapData> getBootstrap({int isSpecial = 0, String? accountId}) async {
    final res = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.get(
        '/api/finance/bootstrap',
        queryParameters: {
          'isSpecial': isSpecial,
          if (accountId != null && accountId.isNotEmpty) 'accountId': accountId,
        },
      ),
      _asMap,
    );

    final accountsRaw = res['accounts'] as Map<String, dynamic>? ?? const {};
    final accList = (accountsRaw['accounts'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(FinancialAccount.fromJson)
        .toList();
    final accSummary = accountsRaw['summary'] is Map<String, dynamic>
        ? AccountsSummary.fromJson(accountsRaw['summary'] as Map<String, dynamic>)
        : null;

    final ledger = LedgerResponse.fromJson(
      res['ledger'] as Map<String, dynamic>? ?? const {},
    );
    final budgets = BudgetsResponse.fromJson(
      res['budgets'] as Map<String, dynamic>? ?? const {},
    );
    final savings = SavingsResponse.fromJson(
      res['savings'] as Map<String, dynamic>? ?? const {},
    );
    final analytics = FinanceAnalyticsModel.fromJson(
      res['analytics'] as Map<String, dynamic>? ?? const {},
    );
    final counts = FinanceBootstrapCounts.fromJson(
      res['counts'] as Map<String, dynamic>? ?? const {},
    );

    return FinanceBootstrapData(
      accounts: accList,
      accountsSummary: accSummary,
      ledger: ledger,
      budgets: budgets,
      savings: savings,
      analytics: analytics,
      counts: counts,
    );
  }

  // ── Accounts ──
  Future<AccountsResponse> getAccounts() async {
    try {
      final data = await ApiClient.request<Map<String, dynamic>>(
        () => ApiClient.client.get('/api/finance/accounts'),
        _asMap,
      );
      final list = (data['accounts'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(FinancialAccount.fromJson)
          .toList();
      final summary = data['summary'] is Map<String, dynamic>
          ? AccountsSummary.fromJson(data['summary'] as Map<String, dynamic>)
          : null;
      if (list.isEmpty) {
        return AccountsResponse(accounts: defaultSeedAccounts, summary: summary);
      }
      return AccountsResponse(accounts: list, summary: summary);
    } on DioException {
      return AccountsResponse(accounts: defaultSeedAccounts);
    }
  }

  Future<FinancialAccount> createAccount(Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.post('/api/finance/accounts', data: payload),
      _asMap,
    );
    final accMap = data['account'] as Map<String, dynamic>? ?? data;
    return FinancialAccount.fromJson(accMap);
  }

  Future<FinancialAccount> updateAccount(String id, Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.put('/api/finance/accounts/$id', data: payload),
      _asMap,
    );
    final accMap = data['account'] as Map<String, dynamic>? ?? data;
    return FinancialAccount.fromJson(accMap);
  }

  Future<void> deleteAccount(String id) async {
    await ApiClient.request<void>(
      () => ApiClient.client.delete('/api/finance/accounts/$id'),
      (_) {},
    );
  }

  Future<FinancialAccount> adjustBalance(
    String accountId,
    double newBalance, {
    String? reason,
    bool logTransaction = true,
  }) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.post(
        '/api/finance/accounts/$accountId/adjust',
        data: {
          'newBalance': newBalance,
          if (reason != null && reason.isNotEmpty) 'reason': reason,
          'logTransaction': logTransaction,
        },
      ),
      _asMap,
    );
    final accMap = data['account'] as Map<String, dynamic>? ?? data;
    return FinancialAccount.fromJson(accMap);
  }

  // ── Transfers ──
  Future<List<AccountTransfer>> getTransfers({String? accountId, int limit = 50}) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.get(
        '/api/finance/transfers',
        queryParameters: {
          'limit': limit,
          if (accountId != null && accountId.isNotEmpty) 'accountId': accountId,
        },
      ),
      _asMap,
    );
    return (data['transfers'] as List? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(AccountTransfer.fromJson)
        .toList();
  }

  Future<AccountTransfer> createTransfer(Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.post('/api/finance/transfers', data: payload),
      _asMap,
    );
    final transferMap = data['transfer'] as Map<String, dynamic>? ?? data;
    return AccountTransfer.fromJson(transferMap);
  }

  Future<void> deleteTransfer(String id) async {
    await ApiClient.request<void>(
      () => ApiClient.client.delete('/api/finance/transfers/$id'),
      (_) {},
    );
  }

  // ── Transactions & Ledger ──
  Future<LedgerResponse> getLedger({
    dynamic isSpecial = 0,
    String? accountId,
    String? type,
    String? category,
    int limit = 100,
    String? cursor,
  }) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.get(
        '/api/finance/ledger',
        queryParameters: {
          if (isSpecial != null) 'isSpecial': isSpecial,
          if (accountId != null && accountId.isNotEmpty) 'accountId': accountId,
          if (type != null && type.isNotEmpty) 'type': type,
          if (category != null && category.isNotEmpty) 'category': category,
          'limit': limit,
          if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
        },
      ),
      _asMap,
    );
    return LedgerResponse.fromJson(data);
  }

  Future<TransactionItem> createTransaction(Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.post('/api/finance/transactions', data: payload),
      _asMap,
    );
    final txMap = data['transaction'] as Map<String, dynamic>? ?? data;
    return TransactionItem.fromJson(txMap);
  }

  Future<TransactionItem> updateTransaction(String id, Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.put('/api/finance/transactions/$id', data: payload),
      _asMap,
    );
    final txMap = data['transaction'] as Map<String, dynamic>? ?? data;
    return TransactionItem.fromJson(txMap);
  }

  Future<void> deleteTransaction(String id) async {
    await ApiClient.request<void>(
      () => ApiClient.client.delete('/api/finance/transactions/$id'),
      (_) {},
    );
  }

  Future<void> renameCategory(String oldName, String newName) async {
    await ApiClient.request<void>(
      () => ApiClient.client.post(
        '/api/finance/categories/rename',
        data: {'oldName': oldName, 'newName': newName},
      ),
      (_) {},
    );
  }

  // ── Budgets ──
  Future<BudgetsResponse> getBudgets() async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.get('/api/finance/budgets'),
      _asMap,
    );
    return BudgetsResponse.fromJson(data);
  }

  Future<BudgetModel> createBudget(Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.post('/api/finance/budgets', data: payload),
      _asMap,
    );
    final map = data['budget'] as Map<String, dynamic>? ?? data;
    return BudgetModel.fromJson(map);
  }

  Future<BudgetModel> updateBudget(String id, Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.put('/api/finance/budgets/$id', data: payload),
      _asMap,
    );
    final map = data['budget'] as Map<String, dynamic>? ?? data;
    return BudgetModel.fromJson(map);
  }

  Future<void> deleteBudget(String id) async {
    await ApiClient.request<void>(
      () => ApiClient.client.delete('/api/finance/budgets/$id'),
      (_) {},
    );
  }

  // ── Savings Pots ──
  Future<SavingsResponse> getSavings() async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.get('/api/finance/savings'),
      _asMap,
    );
    return SavingsResponse.fromJson(data);
  }

  Future<SavingsPot> createSavingsPot(Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.post('/api/finance/savings', data: payload),
      _asMap,
    );
    final map = data['pot'] as Map<String, dynamic>? ?? data;
    return SavingsPot.fromJson(map);
  }

  Future<SavingsPot> updateSavingsPot(String id, Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.put('/api/finance/savings/$id', data: payload),
      _asMap,
    );
    final map = data['pot'] as Map<String, dynamic>? ?? data;
    return SavingsPot.fromJson(map);
  }

  Future<void> deleteSavingsPot(String id) async {
    await ApiClient.request<void>(
      () => ApiClient.client.delete('/api/finance/savings/$id'),
      (_) {},
    );
  }

  Future<SavingsPot> depositSavings(
    String id, {
    required double amount,
    String? description,
    bool logToLedger = true,
  }) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.post(
        '/api/finance/savings/$id/deposit',
        data: {
          'amount': amount,
          if (description != null && description.isNotEmpty) 'description': description,
          'logToLedger': logToLedger,
        },
      ),
      _asMap,
    );
    final map = data['pot'] as Map<String, dynamic>? ?? data;
    return SavingsPot.fromJson(map);
  }

  Future<SavingsPot> withdrawSavings(
    String id, {
    required double amount,
    String? description,
    bool logToLedger = true,
  }) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.post(
        '/api/finance/savings/$id/withdraw',
        data: {
          'amount': amount,
          if (description != null && description.isNotEmpty) 'description': description,
          'logToLedger': logToLedger,
        },
      ),
      _asMap,
    );
    final map = data['pot'] as Map<String, dynamic>? ?? data;
    return SavingsPot.fromJson(map);
  }

  // ── Bills & Subscriptions ──
  Future<BillsResponse> getBills() async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.get('/api/finance/bills'),
      _asMap,
    );
    return BillsResponse.fromJson(data);
  }

  Future<BillModel> createBill(Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.post('/api/finance/bills', data: payload),
      _asMap,
    );
    final map = data['bill'] as Map<String, dynamic>? ?? data;
    return BillModel.fromJson(map);
  }

  Future<BillModel> updateBill(String id, Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.put('/api/finance/bills/$id', data: payload),
      _asMap,
    );
    final map = data['bill'] as Map<String, dynamic>? ?? data;
    return BillModel.fromJson(map);
  }

  Future<void> deleteBill(String id) async {
    await ApiClient.request<void>(
      () => ApiClient.client.delete('/api/finance/bills/$id'),
      (_) {},
    );
  }

  Future<BillModel> payBill(
    String id, {
    double? amount,
    String? date,
    String? note,
  }) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.post(
        '/api/finance/bills/$id/pay',
        data: {
          if (amount != null) 'amount': amount,
          if (date != null) 'date': date,
          if (note != null && note.isNotEmpty) 'note': note,
        },
      ),
      _asMap,
    );
    final map = data['bill'] as Map<String, dynamic>? ?? data;
    return BillModel.fromJson(map);
  }

  // ── Loans & Debt Tracker ──
  Future<LoansResponse> getLoans() async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.get('/api/finance/loans'),
      _asMap,
    );
    return LoansResponse.fromJson(data);
  }

  Future<LoanModel> createLoan(Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.post('/api/finance/loans', data: payload),
      _asMap,
    );
    final map = data['loan'] as Map<String, dynamic>? ?? data;
    return LoanModel.fromJson(map);
  }

  Future<LoanModel> updateLoan(String id, Map<String, dynamic> payload) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.put('/api/finance/loans/$id', data: payload),
      _asMap,
    );
    final map = data['loan'] as Map<String, dynamic>? ?? data;
    return LoanModel.fromJson(map);
  }

  Future<void> deleteLoan(String id) async {
    await ApiClient.request<void>(
      () => ApiClient.client.delete('/api/finance/loans/$id'),
      (_) {},
    );
  }

  Future<LoanModel> repayLoan(
    String id, {
    required double repaymentAmount,
    bool logToLedger = true,
  }) async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.post(
        '/api/finance/loans/$id/repay',
        data: {
          'repaymentAmount': repaymentAmount,
          'logToLedger': logToLedger,
        },
      ),
      _asMap,
    );
    final map = data['loan'] as Map<String, dynamic>? ?? data;
    return LoanModel.fromJson(map);
  }

  // ── Analytics ──
  Future<FinanceAnalyticsModel> getAnalytics() async {
    final data = await ApiClient.request<Map<String, dynamic>>(
      () => ApiClient.client.get('/api/finance/analytics'),
      _asMap,
    );
    return FinanceAnalyticsModel.fromJson(data);
  }
}
