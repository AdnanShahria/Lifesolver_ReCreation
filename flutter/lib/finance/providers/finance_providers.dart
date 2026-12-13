import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/financial_account.dart';
import '../models/transaction.dart';
import '../models/account_transfer.dart';
import '../models/budget.dart';
import '../models/finance_analytics.dart';
import '../services/finance_api_service.dart';

final financeApiServiceProvider = Provider<FinanceApiService>((ref) {
  return FinanceApiService();
});

// Currently selected account for filtering ledger and cards (null = All Accounts)
final selectedAccountFilterProvider = StateProvider<String?>((ref) => null);

// Privacy toggle for masking balances across Home, Accounts, and Savings
final hideBalanceProvider = StateProvider<bool>((ref) => false);

// Selected month for Home overview summary
final selectedMonthProvider = StateProvider<DateTime>((ref) => DateTime.now());

// ── Financial Accounts Provider ──
final accountsProvider = AsyncNotifierProvider<AccountsNotifier, List<FinancialAccount>>(() {
  return AccountsNotifier();
});

class AccountsNotifier extends AsyncNotifier<List<FinancialAccount>> {
  @override
  Future<List<FinancialAccount>> build() async {
    final userId = ref.watch(
      authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
    );
    if (userId == null) return const [];
    final api = ref.watch(financeApiServiceProvider);
    return api.getAccounts();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => ref.read(financeApiServiceProvider).getAccounts());
  }

  Future<bool> addAccount(Map<String, dynamic> data) async {
    final api = ref.read(financeApiServiceProvider);
    final created = await api.createAccount(data);
    if (created != null) {
      final current = state.value ?? [];
      state = AsyncValue.data([...current, created]);
      return true;
    }
    // Optimistic local add
    final fallback = FinancialAccount.fromJson(data);
    final current = state.value ?? [];
    state = AsyncValue.data([...current, fallback]);
    return true;
  }

  Future<bool> adjustBalance(String accountId, double newBalance) async {
    final api = ref.read(financeApiServiceProvider);
    await api.adjustBalance(accountId, newBalance);

    final current = state.value ?? [];
    state = AsyncValue.data(
      current.map((a) {
        if (a.id == accountId) {
          return a.copyWith(currentBalance: newBalance);
        }
        return a;
      }).toList(),
    );
    return true;
  }

  Future<bool> updateAccount(FinancialAccount updated) async {
    final api = ref.read(financeApiServiceProvider);
    await api.adjustBalance(updated.id, updated.currentBalance);

    final current = state.value ?? [];
    state = AsyncValue.data(
      current.map((a) => a.id == updated.id ? updated : a).toList(),
    );
    return true;
  }

  Future<bool> deleteAccount(String accountId) async {
    final api = ref.read(financeApiServiceProvider);
    await api.deleteAccount(accountId);

    final current = state.value ?? [];
    state = AsyncValue.data(current.where((a) => a.id != accountId).toList());
    if (ref.read(selectedAccountFilterProvider) == accountId) {
      ref.read(selectedAccountFilterProvider.notifier).state = null;
    }
    return true;
  }

  Future<bool> payCreditCardBill({
    required String cardAccountId,
    required String fromAccountId,
    required double amount,
  }) async {
    if (amount <= 0) return false;
    final current = state.value ?? [];
    final fromAcc = current.where((a) => a.id == fromAccountId).firstOrNull;
    final cardAcc = current.where((a) => a.id == cardAccountId).firstOrNull;
    if (fromAcc == null || cardAcc == null) return false;

    final updatedFromBal = fromAcc.currentBalance - amount;
    final updatedCardBal = (cardAcc.currentBalance - amount).clamp(0.0, double.infinity);
    final updatedStatement = cardAcc.statementBalance != null
        ? (cardAcc.statementBalance! - amount).clamp(0.0, double.infinity)
        : null;

    state = AsyncValue.data(
      current.map((a) {
        if (a.id == fromAccountId) {
          return a.copyWith(currentBalance: updatedFromBal);
        }
        if (a.id == cardAccountId) {
          return a.copyWith(
            currentBalance: updatedCardBal,
            statementBalance: updatedStatement,
          );
        }
        return a;
      }).toList(),
    );

    final api = ref.read(financeApiServiceProvider);
    await api.createTransfer({
      'fromAccountId': fromAccountId,
      'toAccountId': cardAccountId,
      'amount': amount,
      'destinationAmount': amount,
      'feeAmount': 0.0,
      'date': DateTime.now().toIso8601String().split('T').first,
    });

    await ref.read(transactionsProvider.notifier).addTransaction({
      'type': 'expense',
      'amount': amount,
      'category': 'Card Payment',
      'payee': cardAcc.name,
      'date': DateTime.now().toIso8601String().split('T').first,
      'accountId': cardAcc.id,
      'accountName': cardAcc.name,
      'accountColor': cardAcc.colorHex,
    }, updateAccountBalance: false);
    return true;
  }

  Future<bool> payDpsInstallment({
    required String dpsAccountId,
    required String fromAccountId,
    double? amount,
  }) async {
    final current = state.value ?? [];
    final fromAcc = current.where((a) => a.id == fromAccountId).firstOrNull;
    final dpsAcc = current.where((a) => a.id == dpsAccountId).firstOrNull;
    if (fromAcc == null || dpsAcc == null) return false;

    final payAmount = amount ?? dpsAcc.monthlyInstallment ?? 0.0;
    if (payAmount <= 0) return false;

    final updatedFromBal = fromAcc.currentBalance - payAmount;
    final updatedDpsBal = dpsAcc.currentBalance + payAmount;
    final nextPaid = ((dpsAcc.paidInstallments ?? 0) + 1)
        .clamp(0, dpsAcc.totalInstallments ?? 999);
    final nextDue = (dpsAcc.dueDate ?? DateTime.now()).add(const Duration(days: 30));

    state = AsyncValue.data(
      current.map((a) {
        if (a.id == fromAccountId) {
          return a.copyWith(currentBalance: updatedFromBal);
        }
        if (a.id == dpsAccountId) {
          return a.copyWith(
            currentBalance: updatedDpsBal,
            paidInstallments: nextPaid,
            dueDate: nextDue,
          );
        }
        return a;
      }).toList(),
    );

    final api = ref.read(financeApiServiceProvider);
    await api.createTransfer({
      'fromAccountId': fromAccountId,
      'toAccountId': dpsAccountId,
      'amount': payAmount,
      'destinationAmount': payAmount,
      'feeAmount': 0.0,
      'date': DateTime.now().toIso8601String().split('T').first,
    });

    await ref.read(transactionsProvider.notifier).addTransaction({
      'type': 'expense',
      'amount': payAmount,
      'category': 'Investments',
      'payee': '${dpsAcc.name} Installment',
      'date': DateTime.now().toIso8601String().split('T').first,
      'accountId': fromAcc.id,
      'accountName': fromAcc.name,
      'accountColor': fromAcc.colorHex,
    }, updateAccountBalance: false);
    return true;
  }
}

// ── Transactions Provider ──
final transactionsProvider = AsyncNotifierProvider<TransactionsNotifier, List<TransactionItem>>(() {
  return TransactionsNotifier();
});

class TransactionsNotifier extends AsyncNotifier<List<TransactionItem>> {
  @override
  Future<List<TransactionItem>> build() async {
    final userId = ref.watch(
      authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
    );
    if (userId == null) return const [];
    final api = ref.watch(financeApiServiceProvider);
    final selectedAcc = ref.watch(selectedAccountFilterProvider);
    return api.getTransactions(accountId: selectedAcc);
  }

  Future<void> addTransaction(
    Map<String, dynamic> data, {
    bool updateAccountBalance = true,
  }) async {
    final api = ref.read(financeApiServiceProvider);
    await api.createTransaction(data);
    
    // Optimistic prepend
    final current = state.value ?? [];
    final newTx = TransactionItem.fromJson({
      'id': 'tx_${DateTime.now().millisecondsSinceEpoch}',
      ...data,
    });
    state = AsyncValue.data([newTx, ...current]);

    // Also update account balance in accountsProvider if accountId is present
    if (!updateAccountBalance) return;
    final accId = data['accountId'] as String?;
    final amount = (data['amount'] as num?)?.toDouble() ?? 0.0;
    final isIncome = data['type'] == 'income';
    if (accId != null && amount > 0) {
      final accs = ref.read(accountsProvider).value ?? [];
      final target = accs.where((a) => a.id == accId).firstOrNull;
      if (target != null) {
        final updatedBal = isIncome ? target.currentBalance + amount : target.currentBalance - amount;
        ref.read(accountsProvider.notifier).adjustBalance(accId, updatedBal);
      }
    }
  }
}

// ── Transfers Provider ──
final transfersProvider = FutureProvider<List<AccountTransfer>>((ref) async {
  final userId = ref.watch(
    authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
  );
  if (userId == null) return const [];
  final api = ref.watch(financeApiServiceProvider);
  return api.getTransfers();
});

// ── Budgets Overview Provider ──
final budgetsOverviewProvider = FutureProvider<BudgetsOverview>((ref) async {
  final userId = ref.watch(
    authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
  );
  if (userId == null) {
    return const BudgetsOverview(
      totalTarget: 0,
      totalSpent: 0,
      totalRemaining: 0,
      overallPercent: 0,
    );
  }
  final api = ref.watch(financeApiServiceProvider);
  return api.getBudgetsOverview();
});

// ── Analytics Provider ──
final financeAnalyticsProvider = FutureProvider<FinanceAnalyticsModel>((ref) async {
  final userId = ref.watch(
    authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
  );
  if (userId == null) {
    return const FinanceAnalyticsModel(
      totalExpense: 0,
      totalIncome: 0,
      topCategories: [],
    );
  }
  final api = ref.watch(financeApiServiceProvider);
  return api.getAnalytics();
});
