import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../_core/offline/sync_engine.dart';
import '../_core/ota_updater.dart';
import '../_core/responsive.dart';
import '../auth/providers/auth_provider.dart';
import '../finance/providers/finance_providers.dart';
import '../finance/theme/finance_theme.dart';
import '../mind/providers/mind_providers.dart';
import '../planner/providers/planner_providers.dart';
import 'life_solver_modules.dart';

/// Unified LifeSolver Dashboard matching `frontend/src/Dashboard/QuickDashboardView.tsx`
/// across tablets (portrait + landscape) and phones.
class HomeHubScreen extends ConsumerWidget {
  const HomeHubScreen({super.key});

  String _firstName(String? fullName) {
    final trimmed = fullName?.trim() ?? '';
    if (trimmed.isEmpty) return 'there';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final isDark = c.isDark;
    final wide = isWideDesktop(context);
    final tablet = isTabletOrDesktop(context);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      OtaUpdater.checkForUpdate(context);
    });

    final authState = ref.watch(authProvider).valueOrNull;
    final user = authState?.user;
    final firstName = _firstName(user?.name);
    final sync = ref.watch(syncEngineProvider);

    final tasks = ref.watch(tasksProvider).valueOrNull ?? const [];
    final accounts = ref.watch(accountsProvider).valueOrNull ?? const [];
    final ledger = ref.watch(ledgerProvider).valueOrNull;
    final currency = ref.watch(financeCurrencyProvider);
    final mindNotes = ref.watch(mindNotesProvider).valueOrNull?.notes ?? const [];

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
    final totalIncome = ledger?.transactions
            .where((tx) => tx.type == 'income')
            .fold<double>(0, (s, tx) => s + tx.amount) ??
        0.0;
    final totalSpent = ledger?.transactions
            .where((tx) => tx.type == 'expense')
            .fold<double>(0, (s, tx) => s + tx.amount) ??
        0.0;
    final sym = _currencySymbol(currency);
    final numFmt = NumberFormat('#,##0.##');

    final comingSoonModules = kLifeSolverModules
        .where((m) => !m.isAvailable)
        .toList();

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF08080A) : const Color(0xFFF4F7FB),
      body: SafeArea(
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
                      horizontal: 16,
                      vertical: 12,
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
                        CircleAvatar(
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
                        // Live sync status pill
                        Container(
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
                                      : (sync.pendingCount > 0
                                          ? c.sky
                                          : c.emerald),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                sync.isOffline
                                    ? 'Offline'
                                    : (sync.pendingCount > 0
                                        ? 'Syncing ${sync.pendingCount}'
                                        : 'Synced'),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: isDark ? 'Light Mode' : 'Dark Mode',
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            ref.read(financeThemeModeProvider.notifier).toggle();
                          },
                          icon: Icon(
                            isDark ? LucideIcons.sun : LucideIcons.moon,
                            size: 18,
                            color: isDark ? c.amber : c.indigo,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Profile & Settings',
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
                  const SizedBox(height: 18),

                  // ── Gradient Welcome Banner ─────────────────────
                  Container(
                    padding: EdgeInsets.all(tablet ? 28 : 20),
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
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: c.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: c.accent.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.sparkles,
                                size: 13,
                                color: c.accent,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Dashboard',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Welcome back, $firstName.',
                          style: FinanceTypography.display(
                            fontSize: tablet ? 30 : 24,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Your personal LifeSolver command center — offline-first and synced across devices.',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: c.textSecondary,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // ── Executive Planner & Finance Widgets ─────────
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _ExecutivePlannerCard(
                            c: c,
                            todayCount: todayCount,
                            overdueCount: overdueCount,
                            completedCount: completedCount,
                            previewTasks: openTasks.take(3).toList(),
                            onOpen: () => context.go('/planner'),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _ExecutiveFinanceCard(
                            c: c,
                            symbol: sym,
                            netWorth: numFmt.format(netWorth),
                            income: numFmt.format(totalIncome),
                            spent: numFmt.format(totalSpent),
                            walletCount: accounts.length,
                            onOpen: () => context.go('/finance'),
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _ExecutivePlannerCard(
                      c: c,
                      todayCount: todayCount,
                      overdueCount: overdueCount,
                      completedCount: completedCount,
                      previewTasks: openTasks.take(3).toList(),
                      onOpen: () => context.go('/planner'),
                    ),
                    const SizedBox(height: 14),
                    _ExecutiveFinanceCard(
                      c: c,
                      symbol: sym,
                      netWorth: numFmt.format(netWorth),
                      income: numFmt.format(totalIncome),
                      spent: numFmt.format(totalSpent),
                      walletCount: accounts.length,
                      onOpen: () => context.go('/finance'),
                    ),
                  ],
                  const SizedBox(height: 18),

                  // ── Verticals Status Grid (4-col wide / 2-col narrow) ──
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = wide ? 4 : 2;
                      final spacing = 12.0;
                      final itemW =
                          (constraints.maxWidth - spacing * (cols - 1)) / cols;
                      final activeTiles = <Widget>[
                        _VerticalTile(
                          c: c,
                          icon: LucideIcons.calendarClock,
                          accent: c.accent,
                          name: 'Planner',
                          badge: 'Open OS',
                          headline: '${openTasks.length} Open',
                          subtitle: 'Lists · Kanban · Matrix',
                          onTap: () => context.go('/planner'),
                        ),
                        _VerticalTile(
                          c: c,
                          icon: LucideIcons.brain,
                          accent: c.indigo,
                          name: 'Mind',
                          badge: '${mindNotes.length} Notes',
                          headline: 'Study Studio',
                          subtitle: 'PDFs · Canvas · Cards',
                          onTap: () => context.go('/mind'),
                        ),
                        _VerticalTile(
                          c: c,
                          icon: LucideIcons.walletCards,
                          accent: c.emerald,
                          name: 'Finance',
                          badge: 'Manage',
                          headline: '$sym${numFmt.format(netWorth)}',
                          subtitle: 'Ledgers · Budgets · Bills',
                          onTap: () => context.go('/finance'),
                        ),
                        _VerticalTile(
                          c: c,
                          icon: LucideIcons.timer,
                          accent: c.amber,
                          name: 'Focus',
                          badge: 'Ready',
                          headline: 'Deep Work',
                          subtitle: 'Pomodoro · Audio · Shield',
                          onTap: () => context.go('/focus'),
                        ),
                        _VerticalTile(
                          c: c,
                          icon: LucideIcons.sparkles,
                          accent: c.indigo,
                          name: 'Copilot',
                          badge: 'AI',
                          headline: 'Orbit AI',
                          subtitle: 'Briefings · Commands',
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
                  const SizedBox(height: 18),

                  // ── Bottom Vault / Offline-First Status Bar ─────
                  Container(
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
                          LucideIcons.shieldCheck,
                          size: 16,
                          color: c.emerald,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            sync.isOffline
                                ? 'Offline-First Mode Active · Changes saved locally and queued (${sync.pendingCount})'
                                : 'Vault Active · Offline-First Sync Listening',
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExecutivePlannerCard extends StatelessWidget {
  const _ExecutivePlannerCard({
    required this.c,
    required this.todayCount,
    required this.overdueCount,
    required this.completedCount,
    required this.previewTasks,
    required this.onOpen,
  });

  final FinanceColors c;
  final int todayCount;
  final int overdueCount;
  final int completedCount;
  final List<dynamic> previewTasks;
  final VoidCallback onOpen;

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
                'Executive Planner',
                style: FinanceTypography.display(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: onOpen,
                icon: const Text('Open'),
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
              _StatChip(c: c, label: 'Today', value: '$todayCount', color: c.accent),
              const SizedBox(width: 8),
              _StatChip(
                c: c,
                label: 'Overdue',
                value: '$overdueCount',
                color: overdueCount > 0 ? c.rose : c.textSecondary,
              ),
              const SizedBox(width: 8),
              _StatChip(
                c: c,
                label: 'Done',
                value: '$completedCount',
                color: c.emerald,
              ),
            ],
          ),
          if (previewTasks.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final t in previewTasks)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: c.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        (t.title as String).isEmpty ? 'Untitled task' : t.title as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _ExecutiveFinanceCard extends StatelessWidget {
  const _ExecutiveFinanceCard({
    required this.c,
    required this.symbol,
    required this.netWorth,
    required this.income,
    required this.spent,
    required this.walletCount,
    required this.onOpen,
  });

  final FinanceColors c;
  final String symbol;
  final String netWorth;
  final String income;
  final String spent;
  final int walletCount;
  final VoidCallback onOpen;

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
                'Financial Capital',
                style: FinanceTypography.display(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: onOpen,
                icon: const Text('Manage'),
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
            'Across $walletCount active wallet${walletCount == 1 ? '' : 's'}',
            style: TextStyle(fontSize: 11.5, color: c.textSecondary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatChip(c: c, label: 'Income', value: '+$symbol$income', color: c.emerald),
              const SizedBox(width: 8),
              _StatChip(c: c, label: 'Spent', value: '-$symbol$spent', color: c.rose),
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
  });

  final FinanceColors c;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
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
