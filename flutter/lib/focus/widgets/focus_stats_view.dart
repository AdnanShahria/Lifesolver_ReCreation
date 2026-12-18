import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../../finance/widgets/rollable_calendar_strip.dart';
import '../models/focus_enums.dart';
import '../models/focus_session.dart';
import '../models/focus_stats.dart';
import '../providers/focus_providers.dart';
import '../services/focus_sfx.dart';
import '../sheets/timer_detail_sheet.dart';
import 'focus_micro_motion.dart';

/// Complete Focus Statistics & Focus Records view matching Web `FocusStatisticsView.tsx`.
class FocusStatsView extends ConsumerWidget {
  const FocusStatsView({
    super.key,
    required this.mode,
    required this.onOpenAddRecord,
  });

  final FocusViewTab mode; // FocusViewTab.statistics | FocusViewTab.records
  final VoidCallback onOpenAddRecord;

  void _shiftAnchorDays(WidgetRef ref, String currentAnchor, int deltaDays) {
    final parsed =
        DateTime.tryParse('${currentAnchor}T00:00:00Z') ?? DateTime.now().toUtc();
    final shifted = parsed.add(Duration(days: deltaDays));
    final nextIso =
        '${shifted.year.toString().padLeft(4, '0')}-${shifted.month.toString().padLeft(2, '0')}-${shifted.day.toString().padLeft(2, '0')}';
    FocusSfx.instance.playTick();
    ref.read(focusStatsQueryProvider.notifier).update(
          (q) => q.copyWith(anchor: nextIso),
        );
  }

  void _shiftMonth(WidgetRef ref, String currentAnchor, int deltaMonths) {
    final parts = currentAnchor.split('-');
    final y = int.tryParse(parts.first) ?? DateTime.now().year;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 1) : 1;
    final dt = DateTime.utc(y, m + deltaMonths, 1);
    final nextIso =
        '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-01';
    FocusSfx.instance.playTick();
    ref.read(focusStatsQueryProvider.notifier).update(
          (q) => q.copyWith(anchor: nextIso),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final query = ref.watch(focusStatsQueryProvider);
    final statsAsync = ref.watch(focusStatsProvider);
    final sessionsAsync = ref.watch(focusSessionsProvider);

    final stats = statsAsync.valueOrNull ?? const FocusStatsResponse();
    final sessions = sessionsAsync.valueOrNull ?? const <FocusSession>[];

    if (mode == FocusViewTab.records) {
      return _buildRecordsView(
        context,
        ref,
        c,
        anchorDate: query.anchor,
        sessions: sessions,
        loading: sessionsAsync.isLoading && sessions.isEmpty,
      );
    }

    return _buildStatisticsView(
      context,
      ref,
      c,
      query: query,
      stats: stats,
      sessions: sessions,
      loading: statsAsync.isLoading && statsAsync.valueOrNull == null,
    );
  }

  Widget _buildRecordsView(
    BuildContext context,
    WidgetRef ref,
    FinanceColors c, {
    required String anchorDate,
    required List<FocusSession> sessions,
    required bool loading,
  }) {
    final daySessions = sessions.where((s) {
      final raw = s.startedAt.isNotEmpty ? s.startedAt : (s.createdAt ?? '');
      return raw.length >= 10 && raw.substring(0, 10) == anchorDate;
    }).toList();

    final markedDates = <String>{
      for (final s in sessions)
        if ((s.startedAt.isNotEmpty ? s.startedAt : (s.createdAt ?? '')).length >= 10)
          (s.startedAt.isNotEmpty ? s.startedAt : s.createdAt!).substring(0, 10),
    };

    final dayTotalMinutes = daySessions.fold<int>(
      0,
      (sum, s) => sum + s.resolvedMinutes,
    );
    final todayIso = formatTodayIsoDate();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Focus Records',
                    style: FinanceTypography.display(
                      fontSize: 19,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Inspect every session chronologically or backfill offline blocks.',
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            BoardButton(
              label: 'Add Record',
              leadingIcon: LucideIcons.plus,
              height: 38,
              onPressed: onOpenAddRecord,
            ),
          ],
        ),
        const SizedBox(height: 14),

        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(12),
          child: RollableCalendarStrip(
            monthKey: anchorDate.substring(0, 7),
            todayIso: todayIso,
            selectedDate: anchorDate,
            markedDates: markedDates,
            expenseLabel: '${daySessions.length} sessions',
            incomeLabel: formatFocusDurationHuman(dayTotalMinutes),
            monthFontSize: 16,
            onPrevMonth: () => _shiftMonth(ref, anchorDate, -1),
            onNextMonth: () => _shiftMonth(ref, anchorDate, 1),
            onSelectDate: (iso) {
              FocusSfx.instance.playTick();
              ref.read(focusStatsQueryProvider.notifier).update(
                    (q) => q.copyWith(anchor: iso),
                  );
            },
          ),
        ),
        const SizedBox(height: 14),

        // Selected Day Sessions
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Sessions on $anchorDate (${daySessions.length})',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.textSecondary,
                    ),
                  ),
                  Text(
                    formatFocusDurationHuman(dayTotalMinutes),
                    style: FinanceTypography.mono(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: c.accent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else if (daySessions.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'No focus sessions recorded on $anchorDate.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: c.textTertiary),
                  ),
                )
              else
                ...daySessions.map((s) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: c.bgSecondary,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.separator),
                      ),
                      child: Row(
                        children: [
                          FocusTimerAvatar(
                            icon: s.timerIcon,
                            colorHex: s.timerColor,
                            size: 34,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_formatTimeRange(s.startedAt, s.endedAt)} • ${s.status.label}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: c.textTertiary,
                                  ),
                                ),
                                if (s.note != null && s.note!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    s.note!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: c.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            formatFocusDurationHuman(s.resolvedMinutes),
                            style: FinanceTypography.mono(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.accent,
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              FocusSfx.instance.playStopThud();
                              ref
                                  .read(focusSessionsProvider.notifier)
                                  .deleteSession(s.id);
                            },
                            icon: Icon(
                              LucideIcons.trash2,
                              size: 15,
                              color: c.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Recent All-Time Feed
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Recent Sessions',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              if (sessions.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    'No sessions logged yet.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: c.textTertiary),
                  ),
                )
              else
                ...sessions.take(12).map((s) {
                  final day = (s.startedAt.isNotEmpty
                          ? s.startedAt
                          : (s.createdAt ?? ''))
                      .padRight(10)
                      .substring(0, 10)
                      .trim();
                  final dotColor = parseFocusHexColor(s.timerColor, c.accent);
                  return Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: c.separator),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            s.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        if (day.isNotEmpty) ...[
                          Text(
                            day,
                            style: FinanceTypography.mono(
                              fontSize: 11,
                              color: c.textTertiary,
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Text(
                          formatFocusDurationHuman(s.resolvedMinutes),
                          style: FinanceTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatisticsView(
    BuildContext context,
    WidgetRef ref,
    FinanceColors c, {
    required FocusStatsQuery query,
    required FocusStatsResponse stats,
    required List<FocusSession> sessions,
    required bool loading,
  }) {
    final k = stats.kpis;
    final pomoDelta = k.todayPomoCount - k.yesterdayPomoCount;
    final minsDelta = k.todayFocusMinutes - k.yesterdayFocusMinutes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Focus Statistics',
                    style: FinanceTypography.display(
                      fontSize: 19,
                      color: c.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Real-time telemetry across Pomodoro, Stopwatch, Flowtime & Shield.',
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            BoardButton(
              label: 'Add Record',
              leadingIcon: LucideIcons.plus,
              height: 36,
              onPressed: onOpenAddRecord,
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 4 KPI Cards with Deltas
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
          children: [
            _KpiCard(
              icon: LucideIcons.timer,
              accent: c.accent,
              label: "Today's Pomo",
              value: '${k.todayPomoCount}',
              delta: '${pomoDelta >= 0 ? '+' : ''}$pomoDelta vs yesterday',
              deltaColor: pomoDelta > 0
                  ? c.emerald
                  : (pomoDelta < 0 ? c.rose : c.textTertiary),
            ),
            _KpiCard(
              icon: LucideIcons.clock,
              accent: c.blue,
              label: "Today's Focus",
              value: formatFocusDurationHuman(k.todayFocusMinutes),
              delta:
                  '${minsDelta >= 0 ? '+' : '-'}${formatFocusDurationHuman(minsDelta.abs())} vs yday',
              deltaColor: minsDelta > 0
                  ? c.emerald
                  : (minsDelta < 0 ? c.rose : c.textTertiary),
            ),
            _KpiCard(
              icon: LucideIcons.flame,
              accent: c.amber,
              label: 'Total Pomo & Streak',
              value: '${k.totalPomoCount}',
              delta: '${k.currentStreakDays}d active streak',
              deltaColor: k.currentStreakDays > 0 ? c.emerald : c.textTertiary,
            ),
            _KpiCard(
              icon: LucideIcons.trophy,
              accent: c.emerald,
              label: 'Total Duration',
              value: formatFocusDurationHuman(k.totalFocusMinutes),
              delta: 'Best ${k.bestStreakDays}d streak',
              deltaColor: c.textTertiary,
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Focus Record Feed Preview + Date Shift
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Focus Record',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: c.textPrimary,
                    ),
                  ),
                  Row(
                    children: [
                      _ArrowBox(
                        icon: LucideIcons.chevronLeft,
                        onTap: () => _shiftAnchorDays(ref, query.anchor, -1),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          query.anchor,
                          style: FinanceTypography.mono(
                            fontSize: 11.5,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                      _ArrowBox(
                        icon: LucideIcons.chevronRight,
                        onTap: () => _shiftAnchorDays(ref, query.anchor, 1),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (sessions.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No focus records yet. Complete a session or tap "+ Add Record".',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: c.textTertiary),
                  ),
                )
              else
                ...sessions.take(4).map((s) {
                  final dotColor = parseFocusHexColor(s.timerColor, c.accent);
                  final day = (s.startedAt.isNotEmpty
                          ? s.startedAt
                          : (s.createdAt ?? ''))
                      .padRight(10)
                      .substring(0, 10)
                      .trim();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: c.bgSecondary,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.separator),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                                if (day.isNotEmpty)
                                  Text(
                                    day,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: c.textTertiary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Text(
                            formatFocusDurationHuman(s.resolvedMinutes),
                            style: FinanceTypography.mono(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Details Donut + Focus Ranking
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Details',
                    style: FinanceTypography.display(
                      fontSize: 15,
                      color: c.textPrimary,
                    ),
                  ),
                  Wrap(
                    spacing: 5,
                    children: [
                      for (final g in const [
                        ('timer', 'By Timer'),
                        ('task', 'By Task'),
                        ('mode', 'By Mode'),
                      ])
                        GestureDetector(
                          onTap: () {
                            FocusSfx.instance.playTick();
                            ref.read(focusStatsQueryProvider.notifier).update(
                                  (q) => q.copyWith(groupBy: g.$1),
                                );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: query.groupBy == g.$1
                                  ? c.accentSoft
                                  : c.bgSecondary,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: query.groupBy == g.$1
                                    ? c.accent
                                    : c.borderButton,
                              ),
                            ),
                            child: Text(
                              g.$2,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: query.groupBy == g.$1
                                    ? c.accent
                                    : c.textSecondary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),

              BoardSegmentedControl<StatsRange>(
                value: query.range,
                items: const [
                  (value: StatsRange.day, label: 'Day', icon: null, activeColor: null),
                  (value: StatsRange.week, label: 'Week', icon: null, activeColor: null),
                  (value: StatsRange.month, label: 'Month', icon: null, activeColor: null),
                  (value: StatsRange.custom, label: 'Custom', icon: null, activeColor: null),
                ],
                onChanged: (r) {
                  FocusSfx.instance.playTick();
                  final now = DateTime.now();
                  final fromIso = formatTodayIsoDate(
                    now.subtract(const Duration(days: 14)),
                  );
                  final toIso = formatTodayIsoDate(now);
                  ref.read(focusStatsQueryProvider.notifier).update(
                        (q) => q.copyWith(
                          range: r,
                          from: r == StatsRange.custom ? (q.from ?? fromIso) : q.from,
                          to: r == StatsRange.custom ? (q.to ?? toIso) : q.to,
                        ),
                      );
                },
              ),

              if (query.range == StatsRange.custom) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _DatePickChip(
                        label: 'From',
                        isoDate: query.from ?? formatTodayIsoDate(),
                        onPick: (iso) => ref
                            .read(focusStatsQueryProvider.notifier)
                            .update((q) => q.copyWith(from: iso)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _DatePickChip(
                        label: 'To',
                        isoDate: query.to ?? formatTodayIsoDate(),
                        onPick: (iso) => ref
                            .read(focusStatsQueryProvider.notifier)
                            .update((q) => q.copyWith(to: iso)),
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 16),

              // Donut Ring CustomPainter
              Center(
                child: SizedBox(
                  width: 176,
                  height: 176,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(176, 176),
                        painter: _FocusDonutPainter(
                          items: stats.breakdown.items,
                          trackColor: c.separator,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            loading
                                ? '...'
                                : formatFocusDurationHuman(
                                    stats.breakdown.totalMinutes,
                                  ),
                            style: FinanceTypography.mono(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                          Text(
                            stats.breakdown.items.isEmpty ? 'No Data' : 'Focused',
                            style: TextStyle(fontSize: 11, color: c.textTertiary),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Text(
                'Focus Ranking',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: c.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              if (stats.breakdown.items.isEmpty)
                Text(
                  'None',
                  style: TextStyle(fontSize: 12, color: c.textTertiary),
                )
              else
                ...stats.breakdown.items.take(5).map((item) {
                  final itemColor = parseFocusHexColor(item.color, c.accent);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              '${formatFocusDurationHuman(item.minutes)} (${item.percentage}%)',
                              style: FinanceTypography.mono(
                                fontSize: 11.5,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: LinearProgressIndicator(
                            value: (item.percentage / 100.0).clamp(0.0, 1.0),
                            minHeight: 6,
                            backgroundColor: c.bgSecondary,
                            valueColor: AlwaysStoppedAnimation<Color>(itemColor),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Trends Week/Month/Year BarChart + Red Daily Average Line
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Trends',
                    style: FinanceTypography.display(
                      fontSize: 15,
                      color: c.textPrimary,
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      text: 'Daily Avg: ',
                      style: TextStyle(fontSize: 12, color: c.textSecondary),
                      children: [
                        TextSpan(
                          text: formatFocusDurationHuman(
                            stats.trends.dailyAverageMinutes,
                          ),
                          style: FinanceTypography.mono(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: c.rose,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              BoardSegmentedControl<TrendsRange>(
                value: query.trendsRange,
                items: const [
                  (value: TrendsRange.week, label: 'Week', icon: null, activeColor: null),
                  (value: TrendsRange.month, label: 'Month', icon: null, activeColor: null),
                  (value: TrendsRange.year, label: 'Year', icon: null, activeColor: null),
                ],
                onChanged: (t) {
                  FocusSfx.instance.playTick();
                  ref.read(focusStatsQueryProvider.notifier).update(
                        (q) => q.copyWith(trendsRange: t),
                      );
                },
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 195,
                child: FocusBarChartWithAverage(
                  bars: stats.trends.bars,
                  averageMinutes: stats.trends.dailyAverageMinutes,
                  barColor: c.indigo,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Weekly 24h Timeline Block Matrix
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Weekly 24h Timeline',
                    style: FinanceTypography.display(
                      fontSize: 15,
                      color: c.textPrimary,
                    ),
                  ),
                  Text(
                    '${stats.timeline.weekStart} → ${stats.timeline.weekEnd}',
                    style: FinanceTypography.mono(
                      fontSize: 10.5,
                      color: c.textTertiary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 224,
                child: Row(
                  children: [
                    SizedBox(
                      width: 40,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final lbl in const [
                            '00:00',
                            '06:00',
                            '12:00',
                            '18:00',
                            '24:00',
                          ])
                            Text(
                              lbl,
                              style: FinanceTypography.mono(
                                fontSize: 9.5,
                                color: c.textTertiary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.separator),
                        ),
                        child: Row(
                          children: List.generate(7, (dayIdx) {
                            const labels = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];
                            final dayBlocks = stats.timeline.blocks
                                .where((b) => b.dayIndex == dayIdx)
                                .toList();
                            return Expanded(
                              child: Column(
                                children: [
                                  Expanded(
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(horizontal: 2),
                                      decoration: BoxDecoration(
                                        color: c.bgPrimary.withValues(alpha: 0.5),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: LayoutBuilder(
                                        builder: (ctx, box) {
                                          final h = box.maxHeight;
                                          return Stack(
                                            children: dayBlocks.map((b) {
                                              final top = (b.startMinute / 1440.0) * h;
                                              final blockH = math.max(
                                                5.0,
                                                ((b.endMinute - b.startMinute) / 1440.0) * h,
                                              );
                                              final bColor = parseFocusHexColor(
                                                b.color,
                                                c.accent,
                                              );
                                              return Positioned(
                                                top: top,
                                                left: 2,
                                                right: 2,
                                                height: blockH,
                                                child: Tooltip(
                                                  message:
                                                      '${b.label} (${formatFocusDurationHuman(b.durationMinutes)})',
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      color: bColor.withValues(alpha: 0.9),
                                                      borderRadius:
                                                          BorderRadius.circular(3),
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    labels[dayIdx],
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Most Focused Time (24h Bar Chart)
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Most Focused Time',
                    style: FinanceTypography.display(
                      fontSize: 15,
                      color: c.textPrimary,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.accent.withValues(alpha: 0.3)),
                    ),
                    child: Text(
                      'Peak: ${stats.mostFocusedTime.peakWindowLabel}',
                      style: FinanceTypography.mono(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: c.accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 175,
                child: FocusBarChartWithAverage(
                  bars: stats.mostFocusedTime.hours
                      .map((h) => FocusTrendBar(
                            key: '${h.hour}',
                            label: h.hour % 4 == 0 ? '${h.hour}h' : '',
                            minutes: h.totalMinutes,
                          ))
                      .toList(),
                  averageMinutes: 0,
                  barColor: c.accent,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 365-Day Consistency Heatmap
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '365-Day Focus Consistency',
                    style: FinanceTypography.display(
                      fontSize: 15,
                      color: c.textPrimary,
                    ),
                  ),
                  Text(
                    'Less → More',
                    style: TextStyle(fontSize: 11, color: c.textTertiary),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _Heatmap365Grid(days: stats.heatmap365),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Extension Shield Ratio Card
        FocusGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.shieldAlert, size: 17, color: c.emerald),
                  const SizedBox(width: 8),
                  Text(
                    'Extension Shield Ratio',
                    style: FinanceTypography.display(
                      fontSize: 15,
                      color: c.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _ShieldMetricTile(
                      label: 'Focused',
                      value: formatFocusDurationHuman(
                        stats.shieldTelemetry.focusMinutes,
                      ),
                      color: c.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ShieldMetricTile(
                      label: 'Screen Distract',
                      value: formatFocusDurationHuman(
                        stats.shieldTelemetry.distractionMinutes,
                      ),
                      color: c.amber,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ShieldMetricTile(
                      label: 'Blocked',
                      value: '${stats.shieldTelemetry.blockedAttempts}',
                      color: c.emerald,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (stats.shieldTelemetry.topDomains.isNotEmpty)
                ...stats.shieldTelemetry.topDomains.take(3).map(
                      (d) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              d.domain,
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textSecondary,
                              ),
                            ),
                            Text(
                              '${d.minutes}m',
                              style: FinanceTypography.mono(
                                fontSize: 12,
                                color: c.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
              else
                Text(
                  'Connect LifeSolver Chrome Extension to track distracting site telemetry.',
                  style: TextStyle(fontSize: 11.5, color: c.textTertiary),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatTimeRange(String startIso, String endIso) {
    String fmt(String raw) {
      final dt = DateTime.tryParse(raw)?.toLocal();
      if (dt == null) return '--:--';
      return DateFormat('HH:mm').format(dt);
    }

    return '${fmt(startIso)} – ${fmt(endIso)}';
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.icon,
    required this.accent,
    required this.label,
    required this.value,
    required this.delta,
    required this.deltaColor,
  });

  final IconData icon;
  final Color accent;
  final String label;
  final String value;
  final String delta;
  final Color deltaColor;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FocusGlassCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 14, color: accent),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: c.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            style: FinanceTypography.mono(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: c.textPrimary,
            ),
          ),
          Text(
            delta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: deltaColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _ArrowBox extends StatelessWidget {
  const _ArrowBox({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FocusTactileButton(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: c.bgSecondary,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: c.borderButton),
        ),
        child: Icon(icon, size: 14, color: c.textSecondary),
      ),
    );
  }
}

class _DatePickChip extends StatelessWidget {
  const _DatePickChip({
    required this.label,
    required this.isoDate,
    required this.onPick,
  });

  final String label;
  final String isoDate;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FocusTactileButton(
      onTap: () async {
        final initial = DateTime.tryParse(isoDate) ?? DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: initial,
          firstDate: DateTime(2020),
          lastDate: DateTime.now().add(const Duration(days: 1)),
        );
        if (picked != null) {
          onPick(formatTodayIsoDate(picked));
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: c.bgSecondary,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: c.borderButton),
        ),
        child: Row(
          children: [
            Text(
              '$label: ',
              style: TextStyle(fontSize: 11, color: c.textTertiary),
            ),
            Expanded(
              child: Text(
                isoDate,
                style: FinanceTypography.mono(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FocusDonutPainter extends CustomPainter {
  _FocusDonutPainter({
    required this.items,
    required this.trackColor,
  });

  final List<FocusBreakdownItem> items;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeW = 24.0;
    final radius = (math.min(size.width, size.height) / 2) - strokeW / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final totalMins = items.fold<int>(0, (s, e) => s + e.minutes);
    if (items.isEmpty || totalMins <= 0) {
      final trackPaint = Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW;
      canvas.drawCircle(center, radius, trackPaint);
      return;
    }

    double startAngle = -math.pi / 2;
    final gap = items.length > 1 ? 0.04 : 0.0;

    for (final item in items) {
      final fraction = item.minutes / totalMins;
      final sweep = math.max(0.02, fraction * 2 * math.pi - gap);
      final paint = Paint()
        ..color = parseFocusHexColor(item.color)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += fraction * 2 * math.pi;
    }
  }

  @override
  bool shouldRepaint(covariant _FocusDonutPainter old) {
    return old.items != items || old.trackColor != trackColor;
  }
}

class _Heatmap365Grid extends StatelessWidget {
  const _Heatmap365Grid({required this.days});

  final List<FocusHeatmapDay> days;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    if (days.isEmpty) {
      return Text(
        'No heatmap telemetry yet.',
        style: TextStyle(fontSize: 12, color: c.textTertiary),
      );
    }

    final weeks = <List<FocusHeatmapDay>>[];
    for (int i = 0; i < days.length; i += 7) {
      weeks.add(days.sublist(i, math.min(i + 7, days.length)));
    }

    Color colorForLevel(int level) {
      return switch (level) {
        1 => c.accent.withValues(alpha: 0.25),
        2 => c.accent.withValues(alpha: 0.50),
        3 => c.accent.withValues(alpha: 0.75),
        4 => c.accent,
        _ => c.bgSecondary,
      };
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: weeks.map((week) {
          return Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Column(
              children: week.map((d) {
                return Tooltip(
                  message: '${d.date}: ${formatFocusDurationHuman(d.minutes)}',
                  child: Container(
                    width: 11,
                    height: 11,
                    margin: const EdgeInsets.only(bottom: 4),
                    decoration: BoxDecoration(
                      color: colorForLevel(d.level),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                );
              }).toList(),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ShieldMetricTile extends StatelessWidget {
  const _ShieldMetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: BoxDecoration(
        color: c.bgSecondary,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.separator),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: FinanceTypography.mono(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, color: c.textTertiary),
          ),
        ],
      ),
    );
  }
}
