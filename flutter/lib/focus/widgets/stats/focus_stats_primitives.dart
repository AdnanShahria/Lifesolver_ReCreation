part of '../focus_stats_view.dart';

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

