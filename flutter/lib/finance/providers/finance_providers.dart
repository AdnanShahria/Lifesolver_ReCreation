import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/account_transfer.dart';
import '../models/bill.dart';
import '../models/budget.dart';
import '../models/finance_analytics.dart';
import '../models/finance_bootstrap.dart';
import '../models/financial_account.dart';
import '../models/loan.dart';
import '../models/savings_pot.dart';
import '../models/transaction.dart';
import '../services/finance_api_service.dart';
import '../services/finance_local_cache.dart';
import '../utils/finance_categories.dart';
import '../utils/finance_custom_meta.dart';

enum FinanceTab {
  overview,
  ledger,
  budgets,
  savings,
  bills,
  analytics,
  categories,
  wallets,
  loans,
}

final financeApiServiceProvider = Provider<FinanceApiService>((ref) {
  return FinanceApiService();
});

// Active tab in the 9-tab Finance navigation rail
final financeTabProvider = StateProvider<FinanceTab>((ref) => FinanceTab.overview);

// Regular (0) vs Capital (1) ledger sub-mode
final financeLedgerSubModeProvider = StateProvider<int>((ref) => 0);

// Whether ledger has active filters (shows dot badge in FinanceActionDock)
final financeLedgerHasFiltersProvider = StateProvider<bool>((ref) => false);

// Selected account filter (null = all accounts)
final selectedAccountFilterProvider = StateProvider<String?>((ref) => null);

// Privacy hide balance toggle
final hideBalanceProvider = StateProvider<bool>((ref) => false);

// Legacy selected month provider kept for compatibility
final selectedMonthProvider = StateProvider<DateTime>((ref) => DateTime.now());

// Incremented whenever custom local metadata / categories update
final financeMetaVersionProvider = StateProvider<int>((ref) => 0);

// ── Theme Mode (Light default matching FinanceTheme, persisted) ──
class FinanceThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'lifesolver_theme';
  static const _storage = FlutterSecureStorage();

  @override
  ThemeMode build() {
    _hydrate();
    return ThemeMode.light;
  }

  Future<void> _hydrate() async {
    try {
      final saved = await _storage.read(key: _key);
      if (saved == 'dark') {
        state = ThemeMode.dark;
      } else if (saved == 'light') {
        state = ThemeMode.light;
      }
    } catch (_) {}
  }

  Future<void> toggle() async {
    final next = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    state = next;
    try {
      await _storage.write(key: _key, value: next == ThemeMode.dark ? 'dark' : 'light');
    } catch (_) {}
  }

  Future<void> setMode(ThemeMode mode) async {
    state = mode;
    try {
      await _storage.write(key: _key, value: mode == ThemeMode.dark ? 'dark' : 'light');
    } catch (_) {}
  }
}

final financeThemeModeProvider = NotifierProvider<FinanceThemeModeNotifier, ThemeMode>(() {
  return FinanceThemeModeNotifier();
});

// ── Preferred Currency ('BDT' default matching Web useFinance.ts, persisted) ──
class FinanceCurrencyNotifier extends Notifier<String> {
  static const _key = 'lifesolver_finance_currency';
  static const _storage = FlutterSecureStorage();
  static const validCurrencies = ['BDT', 'USD', 'EUR', 'INR', 'GBP'];

  @override
  String build() {
    _hydrate();
    return 'BDT';
  }

  Future<void> _hydrate() async {
    try {
      final saved = await _storage.read(key: _key);
      if (saved != null && validCurrencies.contains(saved)) {
        state = saved;
      }
    } catch (_) {}
  }

  Future<void> setCurrency(String code) async {
    if (!validCurrencies.contains(code)) return;
    state = code;
    try {
      await _storage.write(key: _key, value: code);
    } catch (_) {}
  }
}

final financeCurrencyProvider = NotifierProvider<FinanceCurrencyNotifier, String>(() {
  return FinanceCurrencyNotifier();
});

// ── Budget Guardrail Settings (persisted matching Web BudgetsPanel.tsx) ──
class BudgetGuardrailSettings {
  final int warnThreshold;
  final bool alertsEnabled;

  const BudgetGuardrailSettings({
    this.warnThreshold = 80,
    this.alertsEnabled = true,
  });
}

class BudgetSettingsNotifier extends Notifier<BudgetGuardrailSettings> {
  static const _warnKey = 'lifesolver_budget_warn_threshold';
  static const _alertsKey = 'lifesolver_budget_alerts_enabled';
  static const _storage = FlutterSecureStorage();

  @override
  BudgetGuardrailSettings build() {
    _hydrate();
    return const BudgetGuardrailSettings();
  }

  Future<void> _hydrate() async {
    try {
      final w = await _storage.read(key: _warnKey);
      final a = await _storage.read(key: _alertsKey);
      state = BudgetGuardrailSettings(
        warnThreshold: int.tryParse(w ?? '') ?? 80,
        alertsEnabled: a != 'false',
      );
    } catch (_) {}
  }

  Future<void> setWarnThreshold(int value) async {
    state = BudgetGuardrailSettings(
      warnThreshold: value,
      alertsEnabled: state.alertsEnabled,
    );
    try {
      await _storage.write(key: _warnKey, value: '$value');
    } catch (_) {}
  }

  Future<void> setAlertsEnabled(bool enabled) async {
    state = BudgetGuardrailSettings(
      warnThreshold: state.warnThreshold,
      alertsEnabled: enabled,
    );
    try {
      await _storage.write(key: _alertsKey, value: '$enabled');
    } catch (_) {}
  }
}

final budgetSettingsProvider = NotifierProvider<BudgetSettingsNotifier, BudgetGuardrailSettings>(() {
  return BudgetSettingsNotifier();
});

// ── Bootstrap Counts (overdueBillsCount, activeLoansCount) ──
final financeBootstrapProvider = FutureProvider<FinanceBootstrapData?>((ref) async {
  final userId = ref.watch(
    authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
  );
  if (userId == null) return null;
  await Future.wait([
    FinanceCategoryUtils.loadOverrides(userId: userId),
    FinanceCustomMetaStore.ensureLoaded(userId: userId),
  ]);
  final api = ref.watch(financeApiServiceProvider);
  try {
    return await api.getBootstrap();
  } catch (_) {
    return null;
  }
});

// ── Accounts Notifier ──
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
    await FinanceCustomMetaStore.ensureLoaded(userId: userId);
    final api = ref.watch(financeApiServiceProvider);
    final cached = FinanceLocalCache.readSync<List<FinancialAccount>>(userId, 'accounts');
    if (cached != null) {
      unawaited(refresh());
      return cached;
    }
    try {
      final res = await api.getAccounts();
      FinanceLocalCache.write<List<FinancialAccount>>(
        userId,
        'accounts',
        res.accounts,
        (list) => list.map((a) => a.toJson()).toList(),
      );
      return res.accounts;
    } catch (_) {
      return const [];
    }
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final res = await ref.read(financeApiServiceProvider).getAccounts();
      return res.accounts;
    });
  }

  Future<FinancialAccount> addAccount(Map<String, dynamic> payload) async {
    final api = ref.read(financeApiServiceProvider);
    final userId = ref.read(authProvider).valueOrNull?.user?.id ?? 'anon';
    final tempId = FinanceLocalCache.makeTempId('acc');
    final optimistic = FinancialAccount.fromJson({
      ...payload,
      'id': tempId,
      'currentBalance': payload['initialBalance'] ?? payload['currentBalance'] ?? 0,
      'createdAt': DateTime.now().toIso8601String(),
    });
    final previous = state.valueOrNull ?? [];
    final next = [...previous, optimistic];
    state = AsyncValue.data(next);
    FinanceLocalCache.write<List<FinancialAccount>>(
      userId,
      'accounts',
      next,
      (list) => list.map((a) => a.toJson()).toList(),
    );

    unawaited(() async {
      try {
        final created = await api.createAccount(payload);
        final current = state.valueOrNull ?? [];
        final synced = current.map((a) => a.id == tempId ? created : a).toList();
        state = AsyncValue.data(synced);
        FinanceLocalCache.write<List<FinancialAccount>>(
          userId,
          'accounts',
          synced,
          (list) => list.map((a) => a.toJson()).toList(),
        );
        ref.invalidate(ledgerProvider);
        ref.invalidate(financeAnalyticsProvider);
        ref.invalidate(financeBootstrapProvider);
      } catch (_) {
        state = AsyncValue.data(previous);
        FinanceLocalCache.write<List<FinancialAccount>>(
          userId,
          'accounts',
          previous,
          (list) => list.map((a) => a.toJson()).toList(),
        );
      }
    }());

    return optimistic;
  }

  Future<FinancialAccount> updateAccountData(String id, Map<String, dynamic> payload) async {
    final api = ref.read(financeApiServiceProvider);
    final updated = await api.updateAccount(id, payload);
    final current = state.valueOrNull ?? [];
    state = AsyncValue.data(
      current.map((a) => a.id == id ? updated : a).toList(),
    );
    ref.invalidate(ledgerProvider);
    ref.invalidate(financeAnalyticsProvider);
    return updated;
  }

  Future<bool> updateAccount(FinancialAccount updated) async {
    await updateAccountData(updated.id, {
      'name': updated.name,
      'type': updated.type,
      if (updated.subtype != null) 'subtype': updated.subtype,
      'currency': updated.currency,
      'currentBalance': updated.currentBalance,
      if (updated.creditLimit != null) 'creditLimit': updated.creditLimit,
      if (updated.statementBalance != null) 'statementBalance': updated.statementBalance,
      if (updated.minimumDue != null) 'minimumDue': updated.minimumDue,
      if (updated.unbilledAmount != null) 'unbilledAmount': updated.unbilledAmount,
      if (updated.dueDate != null) 'dueDate': updated.dueDate!.toIso8601String().split('T').first,
      if (updated.interestRate != null) 'interestRate': updated.interestRate,
      if (updated.maturityAmount != null) 'maturityAmount': updated.maturityAmount,
      if (updated.maturityDate != null) 'maturityDate': updated.maturityDate!.toIso8601String().split('T').first,
      if (updated.monthlyInstallment != null) 'monthlyInstallment': updated.monthlyInstallment,
      if (updated.paidInstallments != null) 'paidInstallments': updated.paidInstallments,
      if (updated.totalInstallments != null) 'totalInstallments': updated.totalInstallments,
      'color': updated.colorHex,
      'icon': updated.iconKey,
      'excludeFromNetWorth': updated.excludeFromNetWorth ? 1 : 0,
    });
    return true;
  }

  Future<bool> adjustBalance(
    String accountId,
    double newBalance, {
    String? reason,
    bool logTransaction = true,
  }) async {
    final api = ref.read(financeApiServiceProvider);
    final updated = await api.adjustBalance(
      accountId,
      newBalance,
      reason: reason,
      logTransaction: logTransaction,
    );
    final current = state.valueOrNull ?? [];
    state = AsyncValue.data(
      current.map((a) => a.id == accountId ? updated : a).toList(),
    );
    ref.invalidate(ledgerProvider);
    ref.invalidate(financeAnalyticsProvider);
    return true;
  }

  Future<bool> deleteAccount(String accountId) async {
    final api = ref.read(financeApiServiceProvider);
    await api.deleteAccount(accountId);
    final current = state.valueOrNull ?? [];
    state = AsyncValue.data(current.where((a) => a.id != accountId).toList());
    if (ref.read(selectedAccountFilterProvider) == accountId) {
      ref.read(selectedAccountFilterProvider.notifier).state = null;
    }
    ref.invalidate(ledgerProvider);
    ref.invalidate(financeAnalyticsProvider);
    return true;
  }

  Future<bool> payCreditCardBill({
    required String cardAccountId,
    required String fromAccountId,
    required double amount,
  }) async {
    if (amount <= 0) return false;
    final api = ref.read(financeApiServiceProvider);
    await api.createTransfer({
      'fromAccountId': fromAccountId,
      'toAccountId': cardAccountId,
      'amount': amount,
      'destinationAmount': amount,
      'feeAmount': 0.0,
      'date': DateTime.now().toIso8601String().split('T').first,
      'notes': 'Credit card bill payment',
    });
    await refresh();
    ref.invalidate(ledgerProvider);
    ref.invalidate(transfersProvider);
    ref.invalidate(financeAnalyticsProvider);
    return true;
  }

  Future<bool> payDpsInstallment({
    required String dpsAccountId,
    required String fromAccountId,
    double? amount,
  }) async {
    final current = state.valueOrNull ?? [];
    final dpsAcc = current.where((a) => a.id == dpsAccountId).firstOrNull;
    final payAmount = amount ?? dpsAcc?.monthlyInstallment ?? 0.0;
    if (payAmount <= 0) return false;
    final api = ref.read(financeApiServiceProvider);
    await api.createTransfer({
      'fromAccountId': fromAccountId,
      'toAccountId': dpsAccountId,
      'amount': payAmount,
      'destinationAmount': payAmount,
      'feeAmount': 0.0,
      'date': DateTime.now().toIso8601String().split('T').first,
      'notes': 'DPS installment payment',
    });
    await refresh();
    ref.invalidate(ledgerProvider);
    ref.invalidate(transfersProvider);
    ref.invalidate(financeAnalyticsProvider);
    return true;
  }
}

// ── Ledger Provider (Transactions + Summary) ──
final ledgerProvider = AsyncNotifierProvider<LedgerNotifier, LedgerResponse>(() {
  return LedgerNotifier();
});

class LedgerNotifier extends AsyncNotifier<LedgerResponse> {
  @override
  Future<LedgerResponse> build() async {
    final userId = ref.watch(
      authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
    );
    if (userId == null) {
      return const LedgerResponse(transactions: [], summary: LedgerSummary());
    }
    await FinanceCategoryUtils.loadOverrides(userId: userId);
    final isSpecial = ref.watch(financeLedgerSubModeProvider);
    final selectedAcc = ref.watch(selectedAccountFilterProvider);
    final api = ref.watch(financeApiServiceProvider);
    final cacheKey = 'ledger_${isSpecial}_${selectedAcc ?? 'all'}';
    final cached = FinanceLocalCache.readSync<LedgerResponse>(userId, cacheKey);
    if (cached != null) {
      unawaited(refresh());
      return cached;
    }
    try {
      final res = await api.getLedger(isSpecial: isSpecial, accountId: selectedAcc);
      FinanceLocalCache.write<LedgerResponse>(
        userId,
        cacheKey,
        res,
        (r) => r.transactions.map((t) => t.toJson()).toList(),
      );
      return res;
    } catch (_) {
      return const LedgerResponse(transactions: [], summary: LedgerSummary());
    }
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final isSpecial = ref.read(financeLedgerSubModeProvider);
      final selectedAcc = ref.read(selectedAccountFilterProvider);
      return ref.read(financeApiServiceProvider).getLedger(
            isSpecial: isSpecial,
            accountId: selectedAcc,
          );
    });
  }

  Future<TransactionItem> createTransaction(Map<String, dynamic> payload) async {
    final api = ref.read(financeApiServiceProvider);
    final userId = ref.read(authProvider).valueOrNull?.user?.id ?? 'anon';
    final isSpecial = ref.read(financeLedgerSubModeProvider);
    final selectedAcc = ref.read(selectedAccountFilterProvider);
    final cacheKey = 'ledger_${isSpecial}_${selectedAcc ?? 'all'}';
    final tempId = FinanceLocalCache.makeTempId('tx');
    final optimistic = TransactionItem.fromJson({
      ...payload,
      'id': tempId,
      'date': payload['date'] ?? DateTime.now().toIso8601String().split('T').first,
      'createdAt': DateTime.now().toIso8601String(),
    });
    final previous = state.valueOrNull ?? const LedgerResponse(transactions: [], summary: LedgerSummary());
    final next = LedgerResponse(
      transactions: [optimistic, ...previous.transactions],
      summary: previous.summary,
    );
    state = AsyncValue.data(next);
    FinanceLocalCache.write<LedgerResponse>(userId, cacheKey, next, (r) => r.transactions.map((t) => t.toJson()).toList());

    unawaited(() async {
      try {
        final created = await api.createTransaction(payload);
        final cur = state.valueOrNull;
        if (cur != null) {
          final synced = LedgerResponse(
            transactions: cur.transactions.map((t) => t.id == tempId ? created : t).toList(),
            summary: cur.summary,
          );
          state = AsyncValue.data(synced);
          FinanceLocalCache.write<LedgerResponse>(userId, cacheKey, synced, (r) => r.transactions.map((t) => t.toJson()).toList());
        }
        ref.invalidate(accountsProvider);
        ref.invalidate(budgetsProvider);
        ref.invalidate(financeAnalyticsProvider);
        ref.invalidate(allLedgerTransactionsProvider);
      } catch (_) {
        state = AsyncValue.data(previous);
        FinanceLocalCache.write<LedgerResponse>(userId, cacheKey, previous, (r) => r.transactions.map((t) => t.toJson()).toList());
      }
    }());

    return optimistic;
  }

  Future<TransactionItem> updateTransaction(String id, Map<String, dynamic> payload) async {
    final api = ref.read(financeApiServiceProvider);
    final updated = await api.updateTransaction(id, payload);
    await refresh();
    ref.invalidate(accountsProvider);
    ref.invalidate(budgetsProvider);
    ref.invalidate(financeAnalyticsProvider);
    ref.invalidate(allLedgerTransactionsProvider);
    return updated;
  }

  Future<void> deleteTransaction(String id) async {
    final api = ref.read(financeApiServiceProvider);
    await api.deleteTransaction(id);
    final cur = state.valueOrNull;
    if (cur != null) {
      state = AsyncValue.data(
        LedgerResponse(
          transactions: cur.transactions.where((t) => t.id != id).toList(),
          nextCursor: cur.nextCursor,
          summary: cur.summary,
        ),
      );
    }
    await refresh();
    ref.invalidate(accountsProvider);
    ref.invalidate(budgetsProvider);
    ref.invalidate(financeAnalyticsProvider);
    ref.invalidate(allLedgerTransactionsProvider);
  }
}

/// Backward-compatible provider exposing transactions list (used by tests & legacy widgets).
final transactionsProvider = AsyncNotifierProvider<TransactionsNotifier, List<TransactionItem>>(() {
  return TransactionsNotifier();
});

class TransactionsNotifier extends AsyncNotifier<List<TransactionItem>> {
  @override
  Future<List<TransactionItem>> build() async {
    final ledger = await ref.watch(ledgerProvider.future);
    return ledger.transactions;
  }

  Future<void> addTransaction(Map<String, dynamic> data, {bool updateAccountBalance = true}) async {
    await ref.read(ledgerProvider.notifier).createTransaction(data);
  }
}

// All transactions (isSpecial='all') for Categories tab & Universal Search
final allLedgerTransactionsProvider = FutureProvider<List<TransactionItem>>((ref) async {
  final userId = ref.watch(
    authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
  );
  if (userId == null) return const [];
  final api = ref.watch(financeApiServiceProvider);
  try {
    final res = await api.getLedger(isSpecial: 'all', limit: 100);
    return res.transactions;
  } catch (_) {
    return const [];
  }
});

// ── Transfers Provider ──
final transfersProvider = FutureProvider<List<AccountTransfer>>((ref) async {
  final userId = ref.watch(
    authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
  );
  if (userId == null) return const [];
  final api = ref.watch(financeApiServiceProvider);
  try {
    return await api.getTransfers();
  } catch (_) {
    return const [];
  }
});

// ── Budgets Provider ──
final budgetsProvider = AsyncNotifierProvider<BudgetsNotifier, BudgetsResponse>(() {
  return BudgetsNotifier();
});

class BudgetsNotifier extends AsyncNotifier<BudgetsResponse> {
  @override
  Future<BudgetsResponse> build() async {
    final userId = ref.watch(
      authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
    );
    if (userId == null) {
      return const BudgetsResponse(
        budgets: [],
        overview: BudgetsOverview(totalTarget: 0, totalSpent: 0, totalRemaining: 0, overallPercent: 0),
      );
    }
    await FinanceCustomMetaStore.ensureLoaded(userId: userId);
    final cached = FinanceLocalCache.readSync<BudgetsResponse>(userId, 'budgets');
    if (cached != null) {
      unawaited(refresh());
      return cached;
    }
    try {
      final res = await ref.watch(financeApiServiceProvider).getBudgets();
      FinanceLocalCache.write<BudgetsResponse>(userId, 'budgets', res, (_) => null);
      return res;
    } catch (_) {
      return const BudgetsResponse(
        budgets: [],
        overview: BudgetsOverview(totalTarget: 0, totalSpent: 0, totalRemaining: 0, overallPercent: 0),
      );
    }
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(() => ref.read(financeApiServiceProvider).getBudgets());
  }

  Future<BudgetModel> createBudget(Map<String, dynamic> payload) async {
    final userId = ref.read(authProvider).valueOrNull?.user?.id ?? 'anon';
    final tempId = FinanceLocalCache.makeTempId('budget');
    final optimistic = BudgetModel.fromJson({
      ...payload,
      'id': tempId,
      'spentAmount': 0,
      'createdAt': DateTime.now().toIso8601String(),
    });
    final previous = state.valueOrNull ??
        const BudgetsResponse(
          budgets: [],
          overview: BudgetsOverview(totalTarget: 0, totalSpent: 0, totalRemaining: 0, overallPercent: 0),
        );
    final next = BudgetsResponse(
      budgets: [optimistic, ...previous.budgets],
      overview: previous.overview,
    );
    state = AsyncValue.data(next);
    FinanceLocalCache.write<BudgetsResponse>(userId, 'budgets', next, (_) => null);

    unawaited(() async {
      try {
        final created = await ref.read(financeApiServiceProvider).createBudget(payload);
        final cur = state.valueOrNull;
        if (cur != null) {
          final synced = BudgetsResponse(
            budgets: cur.budgets.map((b) => b.id == tempId ? created : b).toList(),
            overview: cur.overview,
          );
          state = AsyncValue.data(synced);
          FinanceLocalCache.write<BudgetsResponse>(userId, 'budgets', synced, (_) => null);
        }
      } catch (_) {
        state = AsyncValue.data(previous);
        FinanceLocalCache.write<BudgetsResponse>(userId, 'budgets', previous, (_) => null);
      }
    }());

    return optimistic;
  }

  Future<BudgetModel> updateBudget(String id, Map<String, dynamic> payload) async {
    final updated = await ref.read(financeApiServiceProvider).updateBudget(id, payload);
    await refresh();
    return updated;
  }

  Future<void> deleteBudget(String id) async {
    await ref.read(financeApiServiceProvider).deleteBudget(id);
    await refresh();
  }

  Future<BudgetModel> saveMonthlyBudget(
    double targetAmount, {
    int warningThreshold = 80,
  }) async {
    final existing = state.valueOrNull?.monthlyBudget;
    final payload = <String, dynamic>{
      'name': 'Monthly Budget',
      'targetAmount': targetAmount,
      'category': BudgetModel.monthlyOverallCategory,
      'period': 'monthly',
      'warningThreshold': warningThreshold,
      'isSpecial': 0,
    };
    final api = ref.read(financeApiServiceProvider);
    final saved = existing != null
        ? await api.updateBudget(existing.id, payload)
        : await api.createBudget(payload);
    await refresh();
    return saved;
  }
}

final budgetsOverviewProvider = FutureProvider<BudgetsOverview>((ref) async {
  final res = await ref.watch(budgetsProvider.future);
  return res.overview;
});

// ── Savings Pots Provider ──
final savingsProvider = AsyncNotifierProvider<SavingsNotifier, SavingsResponse>(() {
  return SavingsNotifier();
});

class SavingsNotifier extends AsyncNotifier<SavingsResponse> {
  @override
  Future<SavingsResponse> build() async {
    final userId = ref.watch(
      authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
    );
    if (userId == null) {
      return const SavingsResponse(savings: [], summary: SavingsSummary());
    }
    final cached = FinanceLocalCache.readSync<SavingsResponse>(userId, 'savings');
    if (cached != null) {
      unawaited(refresh());
      return cached;
    }
    try {
      final res = await ref.watch(financeApiServiceProvider).getSavings();
      FinanceLocalCache.write<SavingsResponse>(userId, 'savings', res, (_) => null);
      return res;
    } catch (_) {
      return const SavingsResponse(savings: [], summary: SavingsSummary());
    }
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(() => ref.read(financeApiServiceProvider).getSavings());
  }

  Future<SavingsPot> createPot(Map<String, dynamic> payload) async {
    final userId = ref.read(authProvider).valueOrNull?.user?.id ?? 'anon';
    final tempId = FinanceLocalCache.makeTempId('pot');
    final optimistic = SavingsPot.fromJson({
      ...payload,
      'id': tempId,
      'currentAmount': 0,
      'createdAt': DateTime.now().toIso8601String(),
    });
    final previous = state.valueOrNull ?? const SavingsResponse(savings: [], summary: SavingsSummary());
    final next = SavingsResponse(
      savings: [optimistic, ...previous.savings],
      summary: previous.summary,
    );
    state = AsyncValue.data(next);
    FinanceLocalCache.write<SavingsResponse>(userId, 'savings', next, (_) => null);

    unawaited(() async {
      try {
        final created = await ref.read(financeApiServiceProvider).createSavingsPot(payload);
        final cur = state.valueOrNull;
        if (cur != null) {
          final synced = SavingsResponse(
            savings: cur.savings.map((p) => p.id == tempId ? created : p).toList(),
            summary: cur.summary,
          );
          state = AsyncValue.data(synced);
          FinanceLocalCache.write<SavingsResponse>(userId, 'savings', synced, (_) => null);
        }
      } catch (_) {
        state = AsyncValue.data(previous);
        FinanceLocalCache.write<SavingsResponse>(userId, 'savings', previous, (_) => null);
      }
    }());

    return optimistic;
  }

  Future<SavingsPot> updatePot(String id, Map<String, dynamic> payload) async {
    final updated = await ref.read(financeApiServiceProvider).updateSavingsPot(id, payload);
    await refresh();
    return updated;
  }

  Future<void> deletePot(String id) async {
    await ref.read(financeApiServiceProvider).deleteSavingsPot(id);
    await refresh();
  }

  Future<SavingsPot> deposit(
    String id, {
    required double amount,
    String? description,
    bool logToLedger = true,
  }) async {
    final pot = await ref.read(financeApiServiceProvider).depositSavings(
          id,
          amount: amount,
          description: description,
          logToLedger: logToLedger,
        );
    await refresh();
    if (logToLedger) {
      ref.invalidate(ledgerProvider);
      ref.invalidate(financeAnalyticsProvider);
    }
    return pot;
  }

  Future<SavingsPot> withdraw(
    String id, {
    required double amount,
    String? description,
    bool logToLedger = true,
  }) async {
    final pot = await ref.read(financeApiServiceProvider).withdrawSavings(
          id,
          amount: amount,
          description: description,
          logToLedger: logToLedger,
        );
    await refresh();
    if (logToLedger) {
      ref.invalidate(ledgerProvider);
      ref.invalidate(financeAnalyticsProvider);
    }
    return pot;
  }
}

// ── Bills Provider ──
final billsProvider = AsyncNotifierProvider<BillsNotifier, BillsResponse>(() {
  return BillsNotifier();
});

class BillsNotifier extends AsyncNotifier<BillsResponse> {
  @override
  Future<BillsResponse> build() async {
    final userId = ref.watch(
      authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
    );
    if (userId == null) {
      return const BillsResponse(bills: [], summary: BillsSummary());
    }
    await FinanceCustomMetaStore.ensureLoaded(userId: userId);
    final cached = FinanceLocalCache.readSync<BillsResponse>(userId, 'bills');
    if (cached != null) {
      unawaited(refresh());
      return cached;
    }
    try {
      final res = await ref.watch(financeApiServiceProvider).getBills();
      FinanceLocalCache.write<BillsResponse>(userId, 'bills', res, (_) => null);
      return res;
    } catch (_) {
      return const BillsResponse(bills: [], summary: BillsSummary());
    }
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(() => ref.read(financeApiServiceProvider).getBills());
  }

  Future<BillModel> createBill(Map<String, dynamic> payload) async {
    final userId = ref.read(authProvider).valueOrNull?.user?.id ?? 'anon';
    final tempId = FinanceLocalCache.makeTempId('bill');
    final optimistic = BillModel.fromJson({
      ...payload,
      'id': tempId,
      'status': payload['status'] ?? 'unpaid',
      'createdAt': DateTime.now().toIso8601String(),
    });
    final previous = state.valueOrNull ?? const BillsResponse(bills: [], summary: BillsSummary());
    final next = BillsResponse(
      bills: [optimistic, ...previous.bills],
      summary: previous.summary,
    );
    state = AsyncValue.data(next);
    FinanceLocalCache.write<BillsResponse>(userId, 'bills', next, (_) => null);

    unawaited(() async {
      try {
        final created = await ref.read(financeApiServiceProvider).createBill(payload);
        final cur = state.valueOrNull;
        if (cur != null) {
          final synced = BillsResponse(
            bills: cur.bills.map((b) => b.id == tempId ? created : b).toList(),
            summary: cur.summary,
          );
          state = AsyncValue.data(synced);
          FinanceLocalCache.write<BillsResponse>(userId, 'bills', synced, (_) => null);
        }
      } catch (_) {
        state = AsyncValue.data(previous);
        FinanceLocalCache.write<BillsResponse>(userId, 'bills', previous, (_) => null);
      }
    }());

    return optimistic;
  }

  Future<BillModel> updateBill(String id, Map<String, dynamic> payload) async {
    final updated = await ref.read(financeApiServiceProvider).updateBill(id, payload);
    await refresh();
    return updated;
  }

  Future<void> deleteBill(String id) async {
    await ref.read(financeApiServiceProvider).deleteBill(id);
    await refresh();
  }

  Future<BillModel> payBill(
    String id, {
    double? amount,
    String? date,
    String? note,
  }) async {
    final updated = await ref.read(financeApiServiceProvider).payBill(
          id,
          amount: amount,
          date: date,
          note: note,
        );
    await refresh();
    ref.invalidate(ledgerProvider);
    ref.invalidate(financeAnalyticsProvider);
    return updated;
  }
}

// ── Loans Provider ──
final loansProvider = AsyncNotifierProvider<LoansNotifier, LoansResponse>(() {
  return LoansNotifier();
});

class LoansNotifier extends AsyncNotifier<LoansResponse> {
  @override
  Future<LoansResponse> build() async {
    final userId = ref.watch(
      authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
    );
    if (userId == null) {
      return const LoansResponse(loans: [], summary: LoansSummary());
    }
    await FinanceCustomMetaStore.ensureLoaded(userId: userId);
    final cached = FinanceLocalCache.readSync<LoansResponse>(userId, 'loans');
    if (cached != null) {
      unawaited(refresh());
      return cached;
    }
    try {
      final res = await ref.watch(financeApiServiceProvider).getLoans();
      FinanceLocalCache.write<LoansResponse>(userId, 'loans', res, (_) => null);
      return res;
    } catch (_) {
      return const LoansResponse(loans: [], summary: LoansSummary());
    }
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(() => ref.read(financeApiServiceProvider).getLoans());
  }

  Future<LoanModel> createLoan(Map<String, dynamic> payload) async {
    final userId = ref.read(authProvider).valueOrNull?.user?.id ?? 'anon';
    final tempId = FinanceLocalCache.makeTempId('loan');
    final optimistic = LoanModel.fromJson({
      ...payload,
      'id': tempId,
      'remainingAmount': payload['remainingAmount'] ?? payload['principalAmount'] ?? 0,
      'status': payload['status'] ?? 'active',
      'createdAt': DateTime.now().toIso8601String(),
    });
    final previous = state.valueOrNull ?? const LoansResponse(loans: [], summary: LoansSummary());
    final next = LoansResponse(
      loans: [optimistic, ...previous.loans],
      summary: previous.summary,
    );
    state = AsyncValue.data(next);
    FinanceLocalCache.write<LoansResponse>(userId, 'loans', next, (_) => null);

    unawaited(() async {
      try {
        final created = await ref.read(financeApiServiceProvider).createLoan(payload);
        final cur = state.valueOrNull;
        if (cur != null) {
          final synced = LoansResponse(
            loans: cur.loans.map((l) => l.id == tempId ? created : l).toList(),
            summary: cur.summary,
          );
          state = AsyncValue.data(synced);
          FinanceLocalCache.write<LoansResponse>(userId, 'loans', synced, (_) => null);
        }
      } catch (_) {
        state = AsyncValue.data(previous);
        FinanceLocalCache.write<LoansResponse>(userId, 'loans', previous, (_) => null);
      }
    }());

    return optimistic;
  }

  Future<LoanModel> updateLoan(String id, Map<String, dynamic> payload) async {
    final updated = await ref.read(financeApiServiceProvider).updateLoan(id, payload);
    await refresh();
    return updated;
  }

  Future<void> deleteLoan(String id) async {
    await ref.read(financeApiServiceProvider).deleteLoan(id);
    await refresh();
  }

  Future<LoanModel> repayLoan(
    String id, {
    required double repaymentAmount,
    bool logToLedger = true,
  }) async {
    final updated = await ref.read(financeApiServiceProvider).repayLoan(
          id,
          repaymentAmount: repaymentAmount,
          logToLedger: logToLedger,
        );
    await refresh();
    if (logToLedger) {
      ref.invalidate(ledgerProvider);
      ref.invalidate(financeAnalyticsProvider);
    }
    return updated;
  }
}

// ── Analytics Provider ──
final financeAnalyticsProvider = FutureProvider<FinanceAnalyticsModel>((ref) async {
  final userId = ref.watch(
    authProvider.select((asyncAuth) => asyncAuth.valueOrNull?.user?.id),
  );
  if (userId == null) {
    return const FinanceAnalyticsModel(totalExpense: 0, totalIncome: 0, topCategories: []);
  }
  final api = ref.watch(financeApiServiceProvider);
  try {
    return await api.getAnalytics();
  } catch (_) {
    return const FinanceAnalyticsModel(totalExpense: 0, totalIncome: 0, topCategories: []);
  }
});
