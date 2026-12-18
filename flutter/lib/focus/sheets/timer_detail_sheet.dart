import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/focus_enums.dart';
import '../models/focus_stats.dart';
import '../models/focus_timer.dart';
import '../providers/focus_providers.dart';
import '../services/focus_sfx.dart';
import '../widgets/focus_micro_motion.dart';

/// Per-Timer detail sheet matching Web `CustomTimersView` detail screen:
/// Focused Days, Today's Focus, Total Focus, + Add Record, Start Focus,
/// Week/Month/Year bar chart with red horizontal average line.
class TimerDetailSheet extends ConsumerStatefulWidget {
  const TimerDetailSheet({
    super.key,
    required this.timer,
    required this.onEditTimer,
    required this.onAddRecord,
    required this.onStartFocus,
  });

  final FocusTimer timer;
  final ValueChanged<FocusTimer> onEditTimer;
  final ValueChanged<FocusTimer> onAddRecord;
  final ValueChanged<FocusTimer> onStartFocus;

  static Future<void> show(
    BuildContext context, {
    required FocusTimer timer,
    required ValueChanged<FocusTimer> onEditTimer,
    required ValueChanged<FocusTimer> onAddRecord,
    required ValueChanged<FocusTimer> onStartFocus,
  }) {
    return FinanceModalSheet.show<void>(
      context,
      builder: (_) => TimerDetailSheet(
        timer: timer,
        onEditTimer: onEditTimer,
        onAddRecord: onAddRecord,
        onStartFocus: onStartFocus,
      ),
    );
  }

  @override
  ConsumerState<TimerDetailSheet> createState() => _TimerDetailSheetState();
}

class _TimerDetailSheetState extends ConsumerState<TimerDetailSheet> {
  TrendsRange _period = TrendsRange.week;
  String _anchor = formatTodayIsoDate();

  String _shiftAnchor(String anchorIso, TrendsRange period, int dir) {
    final parsed = DateTime.tryParse('${anchorIso}T00:00:00Z') ?? DateTime.now().toUtc();
    final DateTime shifted;
    if (period == TrendsRange.week) {
      shifted = parsed.add(Duration(days: dir * 7));
    } else if (period == TrendsRange.month) {
      shifted = DateTime.utc(parsed.year, parsed.month + dir, parsed.day);
    } else {
      shifted = DateTime.utc(parsed.year + dir, parsed.month, parsed.day);
    }
    return '${shifted.year.toString().padLeft(4, '0')}-${shifted.month.toString().padLeft(2, '0')}-${shifted.day.toString().padLeft(2, '0')}';
  }

  Future<void> _deleteTimer(FocusTimer t) async {
    final c = FinanceColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: c.bgPrimary,
        title: Text('Delete "${t.name}"?', style: TextStyle(color: c.textPrimary)),
        content: Text(
          'Existing logged focus sessions stay safe in your statistics.',
          style: TextStyle(color: c.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: c.rose),
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(focusTimersProvider.notifier).deleteTimer(t.id);
    FocusSfx.instance.playStopThud();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final detailAsync = ref.watch(
      focusTimerDetailProvider((
        timerId: widget.timer.id,
        period: _period,
        anchor: _anchor,
      )),
    );
    final detail = detailAsync.valueOrNull;
    final t = detail?.timer ?? widget.timer;
    final accentColor = parseFocusHexColor(t.color, c.accent);

    return FinanceModalSheet(
      title: t.name,
      titleLeading: FocusTimerAvatar(
        icon: t.icon,
        monogram: t.monogram,
        colorHex: t.color,
        size: 30,
      ),
      footer: Row(
        children: [
          Expanded(
            child: BoardButton(
              label: '+ Add Record',
              variant: 'secondary',
              onPressed: () {
                Navigator.of(context).pop();
                widget.onAddRecord(t);
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BoardButton(
              label: 'Start Focus',
              leadingIcon: LucideIcons.play,
              onPressed: () {
                Navigator.of(context).pop();
                widget.onStartFocus(t);
              },
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Summary Header + Edit/Delete
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.mode == FocusMode.pomodoro
                          ? 'Pomo ${t.defaultMinutes}m'
                          : t.mode == FocusMode.flowtime
                              ? 'Flowtime ${t.defaultMinutes}m target'
                              : 'Stopwatch',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Edit Timer',
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onEditTimer(t);
                },
                icon: Icon(LucideIcons.pencil, size: 17, color: c.textSecondary),
              ),
              IconButton(
                tooltip: 'Delete Timer',
                onPressed: () => _deleteTimer(t),
                icon: Icon(LucideIcons.trash2, size: 17, color: c.rose),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 3 Metrics Row: Focused Days | Today's Focus | Total Focus
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
            decoration: BoxDecoration(
              color: c.bgSecondary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.separator),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _MetricCell(
                    label: 'Focused Days',
                    value: '${detail?.summary.focusedDays ?? t.focusedDays}',
                  ),
                ),
                Container(width: 1, height: 32, color: c.separator),
                Expanded(
                  child: _MetricCell(
                    label: "Today's Focus",
                    value: formatFocusDurationHuman(
                      detail?.summary.todayMinutes ?? t.todayMinutes,
                    ),
                  ),
                ),
                Container(width: 1, height: 32, color: c.separator),
                Expanded(
                  child: _MetricCell(
                    label: 'Total Focus',
                    value: formatFocusDurationHuman(
                      detail?.summary.totalMinutes ?? t.totalMinutes,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Period Selector (Week / Month / Year)
          BoardSegmentedControl<TrendsRange>(
            value: _period,
            items: const [
              (value: TrendsRange.week, label: 'Week', icon: null, activeColor: null),
              (value: TrendsRange.month, label: 'Month', icon: null, activeColor: null),
              (value: TrendsRange.year, label: 'Year', icon: null, activeColor: null),
            ],
            onChanged: (p) {
              FocusSfx.instance.playTick();
              setState(() => _period = p);
            },
          ),
          const SizedBox(height: 12),

          // Date Window Navigator & Totals
          Row(
            children: [
              FocusTactileButton(
                onTap: () {
                  FocusSfx.instance.playTick();
                  setState(() => _anchor = _shiftAnchor(_anchor, _period, -1));
                },
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Icon(LucideIcons.chevronLeft, size: 15, color: c.textSecondary),
                ),
              ),
              Expanded(
                child: Text(
                  detail?.chart.rangeLabel ?? _anchor,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: c.textSecondary,
                  ),
                ),
              ),
              FocusTactileButton(
                onTap: () {
                  FocusSfx.instance.playTick();
                  setState(() => _anchor = _shiftAnchor(_anchor, _period, 1));
                },
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Icon(LucideIcons.chevronRight, size: 15, color: c.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatFocusDurationHuman(detail?.chart.periodTotalMinutes ?? 0),
                style: FinanceTypography.mono(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              if ((detail?.chart.averageMinutes ?? 0) > 0)
                Text(
                  'Avg ${formatFocusDurationHuman(detail!.chart.averageMinutes)}',
                  style: FinanceTypography.mono(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: c.rose,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // CustomPainter Bar Chart with Red Horizontal Average Line
          SizedBox(
            height: 190,
            child: detailAsync.isLoading && detail == null
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : FocusBarChartWithAverage(
                    bars: detail?.chart.bars ?? const [],
                    averageMinutes: detail?.chart.averageMinutes ?? 0,
                    barColor: accentColor,
                  ),
          ),
        ],
      ),
    );
  }
}

class _MetricCell extends StatelessWidget {
  const _MetricCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Column(
      children: [
        Text(
          value,
          style: FinanceTypography.mono(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: c.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: c.textTertiary),
        ),
      ],
    );
  }
}

/// Reusable CustomPainter bar chart with dashed grid and horizontal red average line.
class FocusBarChartWithAverage extends StatelessWidget {
  const FocusBarChartWithAverage({
    super.key,
    required this.bars,
    required this.averageMinutes,
    required this.barColor,
  });

  final List<FocusTrendBar> bars;
  final int averageMinutes;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    if (bars.isEmpty) {
      return Center(
        child: Text(
          'No sessions recorded in this period',
          style: TextStyle(fontSize: 12, color: c.textTertiary),
        ),
      );
    }

    return CustomPaint(
      size: Size.infinite,
      painter: _BarChartWithAvgPainter(
        bars: bars,
        averageMinutes: averageMinutes,
        barColor: barColor,
        gridColor: c.separator,
        labelColor: c.textTertiary,
        avgLineColor: const Color(0xFFEF4444),
      ),
    );
  }
}

class _BarChartWithAvgPainter extends CustomPainter {
  _BarChartWithAvgPainter({
    required this.bars,
    required this.averageMinutes,
    required this.barColor,
    required this.gridColor,
    required this.labelColor,
    required this.avgLineColor,
  });

  final List<FocusTrendBar> bars;
  final int averageMinutes;
  final Color barColor;
  final Color gridColor;
  final Color labelColor;
  final Color avgLineColor;

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 34.0;
    const rightPad = 8.0;
    const topPad = 12.0;
    const bottomPad = 24.0;

    final chartW = math.max(10.0, size.width - leftPad - rightPad);
    final chartH = math.max(10.0, size.height - topPad - bottomPad);

    int rawMax = averageMinutes;
    for (final b in bars) {
      if (b.minutes > rawMax) rawMax = b.minutes;
    }
    final maxVal = math.max(30, rawMax).toDouble();

    // Horizontal grid lines + Y labels (0, 50%, 100%)
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;

    for (int step = 0; step <= 2; step++) {
      final frac = step / 2.0;
      final y = topPad + chartH * (1 - frac);
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + chartW, y), gridPaint);

      final v = (maxVal * frac).round();
      final label = v >= 60 ? '${(v / 60).round()}h' : '${v}m';
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(fontSize: 9.5, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, y - tp.height / 2));
    }

    // Bars
    final count = bars.length;
    final slotW = chartW / math.max(1, count);
    final barW = math.min(22.0, math.max(3.0, slotW * 0.56));
    final barPaint = Paint()..color = barColor;

    final labelStep = count <= 12 ? 1 : (count / 7).ceil();
    for (int i = 0; i < count; i++) {
      final b = bars[i];
      final cx = leftPad + slotW * (i + 0.5);
      final h = (b.minutes / maxVal) * chartH;
      if (h > 0) {
        final rrect = RRect.fromRectAndCorners(
          Rect.fromLTWH(cx - barW / 2, topPad + chartH - h, barW, h),
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        );
        canvas.drawRRect(rrect, barPaint);
      }

      if (i % labelStep == 0 || i == count - 1) {
        final tp = TextPainter(
          text: TextSpan(
            text: b.label,
            style: TextStyle(fontSize: 9.5, color: labelColor),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(cx - tp.width / 2, topPad + chartH + 6));
      }
    }

    // Red horizontal average line
    if (averageMinutes > 0) {
      final avgY = topPad + chartH * (1 - (averageMinutes / maxVal).clamp(0.0, 1.0));
      final avgPaint = Paint()
        ..color = avgLineColor
        ..strokeWidth = 1.8;

      const dashW = 5.0;
      const gapW = 4.0;
      double x = leftPad;
      while (x < leftPad + chartW) {
        final endX = math.min(x + dashW, leftPad + chartW);
        canvas.drawLine(Offset(x, avgY), Offset(endX, avgY), avgPaint);
        x += dashW + gapW;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartWithAvgPainter old) {
    return old.bars != bars ||
        old.averageMinutes != averageMinutes ||
        old.barColor != barColor ||
        old.gridColor != gridColor;
  }
}
