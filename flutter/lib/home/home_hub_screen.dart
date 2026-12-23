import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../_core/app_language_provider.dart';
import '../_core/offline/sync_engine.dart';
import '../_core/ota_updater.dart';
import '../_core/responsive.dart';
import '../_core/tutorial/tutorial_models.dart';
import '../_core/tutorial/tutorial_overlay.dart';
import '../_core/tutorial/tutorial_provider.dart';
import '../auth/providers/auth_provider.dart';
import '../finance/providers/finance_providers.dart';
import '../finance/sheets/add_transaction_sheet.dart';
import '../finance/theme/finance_theme.dart';
import '../focus/models/focus_enums.dart';
import '../focus/providers/focus_providers.dart';
import '../mind/providers/mind_providers.dart';
import '../planner/models/planner_enums.dart';
import '../planner/models/task.dart';
import '../planner/providers/planner_providers.dart';
import '../planner/sheets/quick_add_task_sheet.dart';
import 'life_solver_modules.dart';

/// Unified interactive LifeSolver Overview Dashboard connecting Planner, Finance,
/// Mind, Focus, and AI Assistant across phones and tablets.
class HomeHubScreen extends ConsumerStatefulWidget {
  const HomeHubScreen({super.key});

  @override
  ConsumerState<HomeHubScreen> createState() => _HomeHubScreenState();
}

class _HomeHubScreenState extends ConsumerState<HomeHubScreen> {
  bool _updateCheckStarted = false;
  bool _tutorialTriggered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _updateCheckStarted) return;
      _updateCheckStarted = true;
      OtaUpdater.checkForUpdate(context);
    });
  }

  String _firstName(String? fullName, String lang) {
    final trimmed = fullName?.trim() ?? '';
    if (trimmed.isEmpty) return lang == 'bn' ? 'বন্ধু' : 'there';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String _initials(String? fullName, String? email) {
    final name = fullName?.trim() ?? '';
    if (name.length >= 2) return name.substring(0, 2).toUpperCase();
    if (name.isNotEmpty) return name.toUpperCase();
    final e = email?.trim() ?? '';
    if (e.length >= 2) return e.substring(0, 2).toUpperCase();
    return 'U';
  }

  String _currencySymbol(String code) => switch (code.toUpperCase()) {
        'BDT' => '৳',
        'USD' => '\$',
        'EUR' => '€',
        'GBP' => '£',
        'INR' => '₹',
        _ => '$code ',
      };

  Future<void> _refreshAll() async {
    await Future.wait([
      ref.read(tasksProvider.notifier).refresh(),
      ref.read(plannerListsProvider.notifier).refresh(),
      ref.read(accountsProvider.notifier).refresh(),
      ref.read(ledgerProvider.notifier).refresh(),
      Future(() => ref.invalidate(financeBootstrapProvider)),
      Future(() => ref.invalidate(mindNotesProvider)),
      Future(() => ref.invalidate(focusStatsProvider)),
    ]);
  }

  Future<void> _triggerSync(BuildContext context, String lang) async {
    HapticFeedback.selectionClick();
    final sync = SyncEngine.instance;
    if (sync.isSyncing) return;
    if (sync.pendingCount > 0) {
      await sync.flushBatch();
    } else {
      await sync.checkRemoteVersions(force: true);
    }
    if (!context.mounted) return;
    final msg = sync.isOffline
        ? trLang(
            lang,
            en: 'You are offline. Changes are saved safely on this device.',
            bn: 'আপনি অফলাইনে আছেন। আপনার পরিবর্তনগুলো নিরাপদে সেভ আছে।',
          )
        : trLang(
            lang,
            en: 'Everything is up to date.',
            bn: 'সব তথ্য আপ-টু-ডেট আছে।',
          );
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _showComingSoonSheet(BuildContext context, LifeSolverModule module) {
    final c = FinanceColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.bgPrimary,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.borderButton,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: module.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: module.accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Icon(module.icon, size: 22, color: module.accent),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            module.name,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: c.bgTertiary,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: c.borderButton),
                            ),
                            child: Text(
                              'Coming soon',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  module.description,
                  style: TextStyle(
                    fontSize: 15,
                    color: c.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: const Text('Got it'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openPlannerView(SmartView view) {
    ref.read(selectedListIdProvider.notifier).state = null;
    ref.read(selectedSmartViewProvider.notifier).state = view;
    ref.read(selectedPlannerDateProvider.notifier).state = null;
    context.go('/planner');
  }

  void _openFinanceTab(FinanceTab tab) {
    ref.read(financeTabProvider.notifier).state = tab;
    context.go('/finance');
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final isDark = c.isDark;
    final wide = isWideDesktop(context);
    final tablet = isTabletOrDesktop(context);
    final lang = ref.watch(appLanguageProvider);

    final tutorialHydrated =
        ref.watch(appTutorialProvider.select((t) => t.hydrated));
    if (tutorialHydrated && !_tutorialTriggered) {
      _tutorialTriggered = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref
              .read(appTutorialProvider.notifier)
              .maybeStartForFirstVisit(TutorialModule.overview);
        }
      });
    }

    final authState = ref.watch(authProvider).valueOrNull;
    final user = authState?.user;
    final firstName = _firstName(user?.name, lang);
    final sync = ref.watch(syncEngineProvider);

    final tasks = ref.watch(tasksProvider).valueOrNull ?? const <Task>[];
    final accounts = ref.watch(accountsProvider).valueOrNull ?? const [];
    final ledger = ref.watch(ledgerProvider).valueOrNull;
    final currency = ref.watch(financeCurrencyProvider);
    final mindNotes = ref.watch(mindNotesProvider).valueOrNull?.notes ?? const [];
    final focusStats = ref.watch(focusStatsProvider).valueOrNull;
    final focusEngine = ref.watch(focusEngineProvider);

    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final openTasks = tasks.where((t) => !t.completed && !t.wontDo).toList();
    final completedCount = tasks.where((t) => t.completed).length;
    final todayCount = openTasks.where((t) => t.dueDate == todayStr).length;
    final overdueCount = openTasks
        .where((t) =>
            t.dueDate != null &&
            t.dueDate!.isNotEmpty &&
            t.dueDate!.compareTo(todayStr) < 0)
        .length;

    final netWorth = accounts
        .where((a) => !a.excludeFromNetWorth && a.isActive)
        .fold<double>(0, (sum, a) => sum + a.currentBalance);
    final totalIncome = ledger?.summary.monthlyIncome ?? 0.0;
    final totalSpent = ledger?.summary.monthlyExpense ?? 0.0;
    final sym = _currencySymbol(currency);
    final numFmt = NumberFormat('#,##0.##');

    final todayFocusMin = focusStats?.kpis.todayFocusMinutes ?? 0;
    final streakDays = focusStats?.kpis.currentStreakDays ?? 0;
    final isFocusActive = focusEngine.phase == EnginePhase.running ||
        focusEngine.phase == EnginePhase.breakPhase;

    final comingSoonModules = kLifeSolverModules
        .where((m) => !m.isAvailable)
        .toList();

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF08080A) : const Color(0xFFF4F7FB),
      body: SafeArea(
        child: RefreshIndicator(
          color: c.accent,
          backgroundColor: c.bgSecondary,
          onRefresh: _refreshAll,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: EdgeInsets.fromLTRB(
              tablet ? 28 : 14,
              tablet ? 22 : 12,
              tablet ? 28 : 14,
              tablet ? 32 : 96,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Top Glass Navigation Bar ────────────────────
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF10131C).withValues(alpha: 0.9)
                            : Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: isDark
                              ? c.accent.withValues(alpha: 0.22)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => context.go('/me'),
                            child: CircleAvatar(
                              radius: 17,
                              backgroundColor: c.accent,
                              child: Text(
                                _initials(user?.name, user?.email),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user?.name ?? 'Account',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: c.textPrimary,
                                  ),
                                ),
                                Text(
                                  user?.email ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Interactive live sync status pill
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => _triggerSync(context, lang),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF181C26)
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: c.borderButton),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: sync.isOffline
                                          ? c.amber
                                          : (sync.isSyncing ||
                                                  sync.pendingCount > 0
                                              ? c.sky
                                              : c.emerald),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    sync.isOffline
                                        ? trLang(lang, en: 'Offline', bn: 'অফলাইন')
                                        : (sync.isSyncing
                                            ? trLang(lang, en: 'Syncing', bn: 'সিঙ্ক হচ্ছে')
                                            : (sync.pendingCount > 0
                                                ? '${sync.pendingCount} pending'
                                                : trLang(lang, en: 'Synced', bn: 'সিঙ্কড'))),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: trLang(lang, en: 'Guide & Tutorial', bn: 'গাইড'),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => showModuleTutorialSheet(
                              context,
                              ref,
                              preferredModule: TutorialModule.overview,
                            ),
                            icon: Icon(
                              LucideIcons.circleHelp,
                              size: 18,
                              color: c.textSecondary,
                            ),
                          ),
                          IconButton(
                            tooltip: isDark ? 'Light Mode' : 'Dark Mode',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              ref
                                  .read(financeThemeModeProvider.notifier)
                                  .toggle();
                            },
                            icon: Icon(
                              isDark ? LucideIcons.sun : LucideIcons.moon,
                              size: 18,
                              color: isDark ? c.amber : c.indigo,
                            ),
                          ),
                          IconButton(
                            tooltip: trLang(
                              lang,
                              en: 'Profile & Settings',
                              bn: 'প্রোফাইল ও সেটিংস',
                            ),
                            visualDensity: VisualDensity.compact,
                            onPressed: () => context.go('/me'),
                            icon: Icon(
                              LucideIcons.settings,
                              size: 18,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── Welcome Banner ──────────────────────────────
                    Container(
                      padding: EdgeInsets.all(tablet ? 26 : 18),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark
                              ? c.accent.withValues(alpha: 0.30)
                              : c.accent.withValues(alpha: 0.22),
                        ),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? const [
                                  Color(0xFF1F1638),
                                  Color(0xFF141824),
                                  Color(0xFF0D0F15),
                                ]
                              : const [
                                  Color(0xFFF5F3FF),
                                  Color(0xFFFFFFFF),
                                  Color(0xFFEEF2FF),
                                ],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            trLang(
                              lang,
                              en: 'Welcome back, $firstName.',
                              bn: 'স্বাগতম, $firstName।',
                            ),
                            style: FinanceTypography.display(
                              fontSize: tablet ? 28 : 23,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            trLang(
                              lang,
                              en: 'All your tasks, money, notes, and focus sessions in one calm place.',
                              bn: 'আপনার কাজ, হিসাব, নোট ও ফোকাস সেশন — সব এক জায়গায়।',
                            ),
                            style: TextStyle(
                              fontSize: 13.5,
                              color: c.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ── Quick Actions Strip ─────────────────────────
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: [
                          _QuickActionChip(
                            c: c,
                            icon: LucideIcons.plusCircle,
                            label: trLang(lang, en: '+ Task', bn: '+ কাজ'),
                            accent: c.accent,
                            onTap: () => QuickAddTaskSheet.show(context),
                          ),
                          const SizedBox(width: 8),
                          _QuickActionChip(
                            c: c,
                            icon: LucideIcons.wallet,
                            label: trLang(lang, en: '+ Expense', bn: '+ খরচ'),
                            accent: c.emerald,
                            onTap: () => AddTransactionSheet.show(
                              context,
                              initialType: 'expense',
                            ),
                          ),
                          const SizedBox(width: 8),
                          _QuickActionChip(
                            c: c,
                            icon: LucideIcons.filePlus,
                            label: trLang(lang, en: '+ Note', bn: '+ নোট'),
                            accent: c.indigo,
                            onTap: () => context.go('/mind'),
                          ),
                          const SizedBox(width: 8),
                          _QuickActionChip(
                            c: c,
                            icon: LucideIcons.timer,
                            label: isFocusActive
                                ? trLang(lang, en: 'Focus Live', bn: 'ফোকাস চালু')
                                : trLang(lang, en: 'Focus', bn: 'ফোকাস'),
                            accent: c.amber,
                            onTap: () => context.go('/focus'),
                          ),
                          const SizedBox(width: 8),
                          _QuickActionChip(
                            c: c,
                            icon: LucideIcons.sparkles,
                            label: trLang(lang, en: 'Ask AI', bn: 'এআই সাহায্য'),
                            accent: c.sky,
                            onTap: () => context.go('/copilot'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ── Executive Planner & Finance Widgets ─────────
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _ExecutivePlannerCard(
                              c: c,
                              lang: lang,
                              todayCount: todayCount,
                              overdueCount: overdueCount,
                              completedCount: completedCount,
                              previewTasks: openTasks.take(3).toList(),
                              onOpen: () => context.go('/planner'),
                              onOpenView: _openPlannerView,
                              onToggleTask: (task) => ref
                                  .read(tasksProvider.notifier)
                                  .toggleComplete(task),
                              onAddTask: () => QuickAddTaskSheet.show(context),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _ExecutiveFinanceCard(
                              c: c,
                              lang: lang,
                              symbol: sym,
                              netWorth: numFmt.format(netWorth),
                              income: numFmt.format(totalIncome),
                              spent: numFmt.format(totalSpent),
                              walletCount: accounts.length,
                              onOpen: () => _openFinanceTab(FinanceTab.overview),
                              onOpenLedger: () =>
                                  _openFinanceTab(FinanceTab.ledger),
                              onAddExpense: () => AddTransactionSheet.show(
                                context,
                                initialType: 'expense',
                              ),
                            ),
                          ),
                        ],
                      )
                    else ...[
                      _ExecutivePlannerCard(
                        c: c,
                        lang: lang,
                        todayCount: todayCount,
                        overdueCount: overdueCount,
                        completedCount: completedCount,
                        previewTasks: openTasks.take(3).toList(),
                        onOpen: () => context.go('/planner'),
                        onOpenView: _openPlannerView,
                        onToggleTask: (task) => ref
                            .read(tasksProvider.notifier)
                            .toggleComplete(task),
                        onAddTask: () => QuickAddTaskSheet.show(context),
                      ),
                      const SizedBox(height: 14),
                      _ExecutiveFinanceCard(
                        c: c,
                        lang: lang,
                        symbol: sym,
                        netWorth: numFmt.format(netWorth),
                        income: numFmt.format(totalIncome),
                        spent: numFmt.format(totalSpent),
                        walletCount: accounts.length,
                        onOpen: () => _openFinanceTab(FinanceTab.overview),
                        onOpenLedger: () => _openFinanceTab(FinanceTab.ledger),
                        onAddExpense: () => AddTransactionSheet.show(
                          context,
                          initialType: 'expense',
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // ── All 5 Modules Live Grid ─────────────────────
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = wide ? 4 : 2;
                        const spacing = 12.0;
                        final itemW =
                            (constraints.maxWidth - spacing * (cols - 1)) / cols;
                        final activeTiles = <Widget>[
                          _VerticalTile(
                            c: c,
                            icon: LucideIcons.calendarClock,
                            accent: c.accent,
                            name: trLang(lang, en: 'Planner', bn: 'প্ল্যানার'),
                            badge: '${openTasks.length} ${trLang(lang, en: 'open', bn: 'বাকি')}',
                            headline: openTasks.isEmpty
                                ? trLang(lang, en: 'All clear', bn: 'সব শেষ')
                                : '$todayCount ${trLang(lang, en: 'today', bn: 'আজ')}',
                            subtitle: trLang(
                              lang,
                              en: 'Lists · Board · Matrix',
                              bn: 'লিস্ট · বোর্ড · ম্যাট্রিক্স',
                            ),
                            onTap: () => context.go('/planner'),
                          ),
                          _VerticalTile(
                            c: c,
                            icon: LucideIcons.brain,
                            accent: c.indigo,
                            name: trLang(lang, en: 'Mind', bn: 'মাইন্ড'),
                            badge: '${mindNotes.length} ${trLang(lang, en: 'notes', bn: 'নোট')}',
                            headline: mindNotes.isEmpty
                                ? trLang(lang, en: 'Start notes', bn: 'নোট শুরু')
                                : trLang(lang, en: 'Study Studio', bn: 'স্টাডি স্টুডিও'),
                            subtitle: trLang(
                              lang,
                              en: 'PDFs · Canvas · Cards',
                              bn: 'পিডিএফ · ক্যানভাস · কার্ড',
                            ),
                            onTap: () => context.go('/mind'),
                          ),
                          _VerticalTile(
                            c: c,
                            icon: LucideIcons.walletCards,
                            accent: c.emerald,
                            name: trLang(lang, en: 'Finance', bn: 'ফাইন্যান্স'),
                            badge: '${accounts.length} ${trLang(lang, en: 'wallets', bn: 'ওয়ালেট')}',
                            headline: '$sym${numFmt.format(netWorth)}',
                            subtitle: trLang(
                              lang,
                              en: 'Activity · Budgets · Pots',
                              bn: 'লেনদেন · বাজেট · সেভিংস',
                            ),
                            onTap: () => context.go('/finance'),
                          ),
                          _VerticalTile(
                            c: c,
                            icon: LucideIcons.timer,
                            accent: c.amber,
                            name: trLang(lang, en: 'Focus', bn: 'ফোকাস'),
                            badge: isFocusActive
                                ? trLang(lang, en: 'Live', bn: 'চালু')
                                : (streakDays > 0 ? '${streakDays}d streak' : trLang(lang, en: 'Ready', bn: 'প্রস্তুত')),
                            headline: todayFocusMin > 0
                                ? '${todayFocusMin}m ${trLang(lang, en: 'today', bn: 'আজ')}'
                                : trLang(lang, en: 'Start timer', bn: 'টাইমার শুরু'),
                            subtitle: trLang(
                              lang,
                              en: 'Pomodoro · Stats · Shield',
                              bn: 'পমোডোরো · স্ট্যাটস · শিল্ড',
                            ),
                            onTap: () => context.go('/focus'),
                          ),
                          _VerticalTile(
                            c: c,
                            icon: LucideIcons.sparkles,
                            accent: c.sky,
                            name: trLang(lang, en: 'AI Assistant', bn: 'এআই সহায়ক'),
                            badge: 'EN / বাংলা',
                            headline: trLang(lang, en: 'Ask anything', bn: 'যা খুশি জিজ্ঞাসা'),
                            subtitle: trLang(
                              lang,
                              en: 'Voice · Chat · Summary',
                              bn: 'ভয়েস · চ্যাট · সামারি',
                            ),
                            onTap: () => context.go('/copilot'),
                          ),
                        ];

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              spacing: spacing,
                              runSpacing: spacing,
                              children: [
                                for (final tile in activeTiles)
                                  SizedBox(width: itemW, child: tile),
                              ],
                            ),
                            if (comingSoonModules.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: spacing,
                                runSpacing: spacing,
                                children: [
                                  for (final m in comingSoonModules)
                                    SizedBox(
                                      width: itemW,
                                      child: _VerticalTile(
                                        c: c,
                                        icon: m.icon,
                                        accent: m.accent,
                                        name: m.name,
                                        badge: 'Soon',
                                        headline: m.name,
                                        subtitle: m.subtitle,
                                        muted: true,
                                        onTap: () =>
                                            _showComingSoonSheet(context, m),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),

                    // ── Bottom Sync Status Strip ────────────────────
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _triggerSync(context, lang),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF10131C).withValues(alpha: 0.7)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF27272A)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              sync.isOffline
                                  ? LucideIcons.wifiOff
                                  : LucideIcons.shieldCheck,
                              size: 16,
                              color: sync.isOffline ? c.amber : c.emerald,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                sync.isOffline
                                    ? trLang(
                                        lang,
                                        en: 'Offline · Changes saved safely on this device (${sync.pendingCount} waiting)',
                                        bn: 'অফলাইন · পরিবর্তনগুলো এই ডিভাইসে নিরাপদে সেভ আছে (${sync.pendingCount}টি বাকি)',
                                      )
                                    : trLang(
                                        lang,
                                        en: 'Auto-sync enabled · Tap to refresh now',
                                        bn: 'অটো-সিঙ্ক চালু আছে · এখনই রিফ্রেশ করতে ট্যাপ করুন',
                                      ),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickActionChip extends StatelessWidget {
  const _QuickActionChip({
    required this.c,
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final FinanceColors c;
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: c.isDark ? const Color(0xFF121622) : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: accent.withValues(alpha: 0.30)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: accent),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExecutivePlannerCard extends StatelessWidget {
  const _ExecutivePlannerCard({
    required this.c,
    required this.lang,
    required this.todayCount,
    required this.overdueCount,
    required this.completedCount,
    required this.previewTasks,
    required this.onOpen,
    required this.onOpenView,
    required this.onToggleTask,
    required this.onAddTask,
  });

  final FinanceColors c;
  final String lang;
  final int todayCount;
  final int overdueCount;
  final int completedCount;
  final List<Task> previewTasks;
  final VoidCallback onOpen;
  final ValueChanged<SmartView> onOpenView;
  final ValueChanged<Task> onToggleTask;
  final VoidCallback onAddTask;

  @override
  Widget build(BuildContext context) {
    final isDark = c.isDark;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111520) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? c.accent.withValues(alpha: 0.22)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.calendarClock, size: 17, color: c.accent),
              const SizedBox(width: 8),
              Text(
                trLang(lang, en: 'Planner', bn: 'প্ল্যানার'),
                style: FinanceTypography.display(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: onOpen,
                icon: Text(trLang(lang, en: 'Open', bn: 'খুলুন')),
                label: const Icon(LucideIcons.chevronRight, size: 15),
                style: TextButton.styleFrom(
                  foregroundColor: c.accent,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatChip(
                c: c,
                label: trLang(lang, en: 'Today', bn: 'আজ'),
                value: '$todayCount',
                color: c.accent,
                onTap: () => onOpenView(SmartView.today),
              ),
              const SizedBox(width: 8),
              _StatChip(
                c: c,
                label: trLang(lang, en: 'Overdue', bn: 'বাকি'),
                value: '$overdueCount',
                color: overdueCount > 0 ? c.rose : c.textSecondary,
                onTap: () => onOpenView(SmartView.today),
              ),
              const SizedBox(width: 8),
              _StatChip(
                c: c,
                label: trLang(lang, en: 'Done', bn: 'সম্পন্ন'),
                value: '$completedCount',
                color: c.emerald,
                onTap: () => onOpenView(SmartView.completed),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (previewTasks.isEmpty)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onAddTask,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: c.accent.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.accent.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.plus, size: 15, color: c.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        trLang(
                          lang,
                          en: 'No open tasks yet. Tap to add your first task.',
                          bn: 'এখনো কোনো কাজ নেই। প্রথম কাজ যোগ করতে ট্যাপ করুন।',
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final t in previewTasks)
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  HapticFeedback.lightImpact();
                  onToggleTask(t);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Row(
                    children: [
                      Icon(
                        t.completed
                            ? LucideIcons.checkCircle2
                            : LucideIcons.circle,
                        size: 16,
                        color: t.completed ? c.emerald : c.accent,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          t.title.isEmpty ? 'Untitled task' : t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: c.textPrimary,
                            decoration: t.completed
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                      ),
                      if (t.dueDate != null && t.dueDate!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text(
                            t.dueDate!,
                            style: FinanceTypography.mono(
                              fontSize: 10.5,
                              color: c.textTertiary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _ExecutiveFinanceCard extends StatelessWidget {
  const _ExecutiveFinanceCard({
    required this.c,
    required this.lang,
    required this.symbol,
    required this.netWorth,
    required this.income,
    required this.spent,
    required this.walletCount,
    required this.onOpen,
    required this.onOpenLedger,
    required this.onAddExpense,
  });

  final FinanceColors c;
  final String lang;
  final String symbol;
  final String netWorth;
  final String income;
  final String spent;
  final int walletCount;
  final VoidCallback onOpen;
  final VoidCallback onOpenLedger;
  final VoidCallback onAddExpense;

  @override
  Widget build(BuildContext context) {
    final isDark = c.isDark;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111520) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark
              ? c.emerald.withValues(alpha: 0.22)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.walletCards, size: 17, color: c.emerald),
              const SizedBox(width: 8),
              Text(
                trLang(lang, en: 'Finance', bn: 'ফাইন্যান্স'),
                style: FinanceTypography.display(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: onOpen,
                icon: Text(trLang(lang, en: 'Manage', bn: 'দেখুন')),
                label: const Icon(LucideIcons.chevronRight, size: 15),
                style: TextButton.styleFrom(
                  foregroundColor: c.emerald,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '$symbol$netWorth',
            style: FinanceTypography.mono(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            walletCount == 0
                ? trLang(
                    lang,
                    en: 'No wallets added yet — tap Manage to add one',
                    bn: 'এখনো কোনো ওয়ালেট নেই — যোগ করতে দেখুন-এ ট্যাপ করুন',
                  )
                : trLang(
                    lang,
                    en: 'Across $walletCount active wallet${walletCount == 1 ? '' : 's'}',
                    bn: '$walletCountটি ওয়ালেটের মোট ব্যালেন্স',
                  ),
            style: TextStyle(fontSize: 11.5, color: c.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatChip(
                c: c,
                label: trLang(lang, en: 'Monthly In', bn: 'মাসিক আয়'),
                value: '+$symbol$income',
                color: c.emerald,
                onTap: onOpenLedger,
              ),
              const SizedBox(width: 8),
              _StatChip(
                c: c,
                label: trLang(lang, en: 'Monthly Out', bn: 'মাসিক খরচ'),
                value: '-$symbol$spent',
                color: c.rose,
                onTap: onAddExpense,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.c,
    required this.label,
    required this.value,
    required this.color,
    this.onTap,
  });

  final FinanceColors c;
  final String label;
  final String value;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: color.withValues(alpha: 0.20)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 10.5, color: c.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FinanceTypography.mono(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VerticalTile extends StatelessWidget {
  const _VerticalTile({
    required this.c,
    required this.icon,
    required this.accent,
    required this.name,
    required this.badge,
    required this.headline,
    required this.subtitle,
    required this.onTap,
    this.muted = false,
  });

  final FinanceColors c;
  final IconData icon;
  final Color accent;
  final String name;
  final String badge;
  final String headline;
  final String subtitle;
  final VoidCallback onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final isDark = c.isDark;
    return Material(
      color: isDark ? const Color(0xFF111520) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: muted
                  ? (isDark ? const Color(0xFF232633) : const Color(0xFFE2E8F0))
                  : accent.withValues(alpha: isDark ? 0.24 : 0.20),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: muted ? c.textTertiary : accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: muted ? c.textSecondary : c.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    badge,
                    style: FinanceTypography.mono(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: muted ? c.textTertiary : accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                headline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: FinanceTypography.display(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: muted ? c.textSecondary : c.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: c.textTertiary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
