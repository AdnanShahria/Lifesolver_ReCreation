import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../finance/models/financial_account.dart';
import '../finance/models/transaction.dart';
import '../finance/providers/finance_providers.dart';
import '../focus/models/focus_enums.dart';
import '../focus/providers/focus_providers.dart';
import '../planner/models/planner_enums.dart';
import '../planner/models/task.dart';
import '../planner/providers/planner_providers.dart';
import '../planner/services/planner_api_service.dart';
import 'ota_updater.dart';

/// Bridge between Flutter Riverpod state and Android native Home Screen Widgets
/// + System-Wide Floating Focus Mini-Bar Service (`app.lifesolver/widgets`).
class HomeWidgetSync {
  HomeWidgetSync._();

  static const MethodChannel _channel = MethodChannel('app.lifesolver/widgets');

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  static String _currencySymbol(String code) => switch (code.toUpperCase()) {
        'BDT' => '৳',
        'USD' => '\$',
        'EUR' => '€',
        'GBP' => '£',
        'INR' => '₹',
        _ => '$code ',
      };

  static Future<void> pushFinance({
    required String currencyCode,
    required double netBalance,
    required double todayIncome,
    required double todayExpense,
    required int budgetPct,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('updateFinance', {
        'currencySymbol': _currencySymbol(currencyCode),
        'netBalance': netBalance,
        'todayIncome': todayIncome,
        'todayExpense': todayExpense,
        'budgetPct': budgetPct.clamp(0, 100),
      });
    } catch (_) {}
  }

  static Future<void> pushPlanner({
    required int todayCount,
    required int overdueCount,
    required List<Map<String, String>> topTasks,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('updatePlanner', {
        'todayCount': todayCount,
        'overdueCount': overdueCount,
        'tasksJson': jsonEncode(topTasks),
      });
    } catch (_) {}
  }

  static Future<void> syncFocusState({
    required bool running,
    required int minutes,
    required String label,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('syncFocusState', {
        'running': running,
        'minutes': minutes,
        'label': label,
      });
    } catch (_) {}
  }

  static Future<bool> hasOverlayPermission() async {
    if (!_isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('hasOverlayPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestOverlayPermission() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (_) {}
  }

  /// Launches the true system-wide draggable floating Focus mini-bar over all apps.
  static Future<String> startFloatingOverlay({
    int? minutes,
    String? label,
  }) async {
    if (!_isAndroid) return 'unsupported';
    try {
      return await _channel.invokeMethod<String>('startFloatingOverlay', {
            if (minutes != null) 'minutes': minutes,
            if (label != null) 'label': label,
          }) ??
          'error';
    } catch (_) {
      return 'error';
    }
  }

  static Future<void> stopFloatingOverlay() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('stopFloatingOverlay');
    } catch (_) {}
  }

  static Future<String?> consumeInitialRoute() async {
    if (!_isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('consumeInitialRoute');
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> consumePendingActions() async {
    if (!_isAndroid) return const [];
    try {
      final raw = await _channel.invokeMethod<String>('consumePendingActions');
      if (raw == null || raw.isEmpty || raw == '[]') return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static void listenRoutes(void Function(String route) onRoute) {
    if (!_isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onWidgetRoute' && call.arguments is String) {
        onRoute(call.arguments as String);
      }
    });
  }
}

/// Invisible lifecycle-aware bridge mounted inside [AppShell] that keeps all 6
/// Android Home Screen Widgets synchronized with live Finance, Planner & Focus data
/// and flushes offline actions queued from outside the app.
class HomeWidgetSyncBridge extends ConsumerStatefulWidget {
  const HomeWidgetSyncBridge({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<HomeWidgetSyncBridge> createState() =>
      _HomeWidgetSyncBridgeState();
}

class _HomeWidgetSyncBridgeState extends ConsumerState<HomeWidgetSyncBridge>
    with WidgetsBindingObserver {
  bool _flushing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HomeWidgetSync.listenRoutes(_handleWidgetRoute);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final initialRoute = await HomeWidgetSync.consumeInitialRoute();
      if (initialRoute != null && initialRoute.isNotEmpty && mounted) {
        _handleWidgetRoute(initialRoute);
      }
      await _flushPendingQueue();
      _pushAllSnapshots();
      if (mounted) {
        unawaited(OtaUpdater.checkForUpdate(context));
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_flushPendingQueue().then((_) => _pushAllSnapshots()));
      if (mounted) {
        unawaited(OtaUpdater.checkForUpdate(context));
      }
    } else if (state == AppLifecycleState.paused) {
      _pushAllSnapshots();
    }
  }

  void _handleWidgetRoute(String route) {
    if (!mounted) return;
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.go(route);
    }
  }

  Future<void> _flushPendingQueue() async {
    if (_flushing) return;
    _flushing = true;
    try {
      final actions = await HomeWidgetSync.consumePendingActions();
      if (actions.isEmpty || !mounted) return;
      final todayIso = PlannerApiService.formatTodayIso();

      for (final a in actions) {
        final type = a['type']?.toString();
        try {
          if (type == 'add_expense' || type == 'add_income') {
            final amt = (a['amount'] as num?)?.toDouble() ?? 0.0;
            if (amt <= 0) continue;
            await ref.read(transactionsProvider.notifier).addTransaction({
              'type': type == 'add_income' ? 'income' : 'expense',
              'amount': amt,
              'category': type == 'add_income' ? 'Other Income' : 'Quick Expense',
              'description': a['note']?.toString() ?? 'From Home Widget',
              'date': todayIso,
            });
          } else if (type == 'add_task') {
            final title = a['title']?.toString().trim() ?? '';
            if (title.isEmpty) continue;
            await ref.read(tasksProvider.notifier).createTask(
                  CreateTaskInput(
                    title: title,
                    dueDate: todayIso,
                    priority: PriorityLevel.fromApi(a['priority']),
                  ),
                );
          } else if (type == 'complete_task') {
            final taskId = a['taskId']?.toString() ?? '';
            final list = ref.read(tasksProvider).valueOrNull ?? const <Task>[];
            final target = list.where((t) => t.id == taskId).firstOrNull;
            if (target != null && !target.completed) {
              await ref.read(tasksProvider.notifier).toggleComplete(target);
            }
          } else if (type == 'save_focus_session') {
            final durSec = (a['durationSeconds'] as num?)?.toInt() ?? 0;
            if (durSec < 30) continue;
            await ref.read(focusSessionsProvider.notifier).createSession({
              'durationSeconds': durSec,
              'mode': 'pomodoro',
              'status': 'completed',
              'notes': a['label']?.toString() ?? 'Widget Focus Session',
            });
          }
        } catch (_) {
          // Keep processing remaining queued items
        }
      }
    } finally {
      _flushing = false;
    }
  }

  void _pushAllSnapshots() {
    if (!mounted) return;
    final todayIso = PlannerApiService.formatTodayIso();

    // 1. Finance snapshot
    final accounts =
        ref.read(accountsProvider).valueOrNull ?? const <FinancialAccount>[];
    final ledger = ref.read(ledgerProvider).valueOrNull;
    final currency = ref.read(financeCurrencyProvider);
    final budgetOv = ref.read(budgetsProvider).valueOrNull?.overview;

    double netBalance = 0;
    for (final acc in accounts) {
      if (!acc.excludeFromNetWorth && acc.isActive) {
        netBalance += acc.currentBalance;
      }
    }
    double todayIncome = 0;
    double todayExpense = 0;
    final txns = ledger?.transactions ?? const <TransactionItem>[];
    for (final tx in txns) {
      if (tx.date.startsWith(todayIso) && tx.transferId == null) {
        if (tx.isIncome) {
          todayIncome += tx.amount;
        } else {
          todayExpense += tx.amount;
        }
      }
    }
    final budgetPct = (budgetOv?.overallPercent ?? 0).round().clamp(0, 100);
    unawaited(HomeWidgetSync.pushFinance(
      currencyCode: currency,
      netBalance: netBalance,
      todayIncome: todayIncome,
      todayExpense: todayExpense,
      budgetPct: budgetPct,
    ));

    // 2. Planner snapshot
    final tasks = ref.read(tasksProvider).valueOrNull ?? const <Task>[];
    final activeToday = <Task>[];
    int overdue = 0;
    for (final t in tasks) {
      if (t.completed ||
          t.wontDo ||
          t.status == TaskStatus.done ||
          t.status == TaskStatus.trashed) {
        continue;
      }
      final due = t.dueDate;
      if (due != null && due.length >= 10) {
        final d = due.substring(0, 10);
        if (d.compareTo(todayIso) < 0) {
          overdue++;
          activeToday.add(t);
        } else if (d == todayIso) {
          activeToday.add(t);
        }
      }
    }
    final top = activeToday
        .take(4)
        .map((t) => {
              'id': t.id,
              'title': t.title,
              'priority': t.priority.apiValue,
            })
        .toList();
    unawaited(HomeWidgetSync.pushPlanner(
      todayCount: activeToday.length,
      overdueCount: overdue,
      topTasks: top,
    ));

    // 3. Focus snapshot
    final focus = ref.read(focusEngineProvider);
    final running = focus.phase == EnginePhase.running;
    final mins = running
        ? (focus.remainingSeconds / 60).ceil().clamp(1, 180)
        : (focus.plannedMinutes.clamp(1, 180));
    unawaited(HomeWidgetSync.syncFocusState(
      running: running,
      minutes: mins,
      label: ref.read(focusEngineProvider.notifier).resolveActiveLabel(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(accountsProvider, (_, __) => _pushAllSnapshots());
    ref.listen(ledgerProvider, (_, __) => _pushAllSnapshots());
    ref.listen(budgetsProvider, (_, __) => _pushAllSnapshots());
    ref.listen(tasksProvider, (_, __) => _pushAllSnapshots());
    ref.listen(
      focusEngineProvider.select((s) => (s.phase, s.plannedMinutes)),
      (_, __) => _pushAllSnapshots(),
    );
    return widget.child;
  }
}
