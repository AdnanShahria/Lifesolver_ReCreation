part of '../finance_analytics_tab.dart';

class _VelocityMetricCell extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color valueColor;
  final String? badge;
  final Color? badgeColor;

  const _VelocityMetricCell({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.valueColor,
    this.badge,
    this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 12, color: iconColor),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FinanceTypography.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: c.textSecondary,
                    ),
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(width: 3),
                  Text(
                    badge!,
                    style: FinanceTypography.mono(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: badgeColor ?? c.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 5),
            FlipCounter(
              value: value,
              style: FinanceTypography.mono(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: valueColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InteractiveDonutPainter extends CustomPainter {
  final List<_DonutSliceData> slices;
  final int? activeIndex;
  final Color trackColor;

  const _InteractiveDonutPainter({
    required this.slices,
    required this.activeIndex,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 14;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 15;
    canvas.drawCircle(center, radius, trackPaint);

    final gapRad = slices.length > 1 ? 0.025 : 0.0;

    for (int i = 0; i < slices.length; i++) {
      final slice = slices[i];
      if (slice.sweepAngle <= 0) continue;
      final isActive = activeIndex == i;
      final isDimmed = activeIndex != null && !isActive;
      final alpha = isDimmed ? 0.36 : 1.0;

      final drawSweep = slice.sweepAngle > gapRad * 2
          ? slice.sweepAngle - gapRad
          : slice.sweepAngle;
      final drawStart = slice.sweepAngle > gapRad * 2
          ? slice.startAngle + gapRad / 2
          : slice.startAngle;

      final gradColors = slice.gradient.colors
          .map((col) => col.withValues(alpha: alpha))
          .toList();

      final shader = SweepGradient(
        startAngle: 0.0,
        endAngle: math.max(0.02, drawSweep),
        colors: gradColors,
        transform: GradientRotation(drawStart),
      ).createShader(rect);

      if (isActive) {
        final glowPaint = Paint()
          ..color = slice.color.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 22.0
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
        canvas.drawArc(rect, drawStart, drawSweep, false, glowPaint);
      }

      final paint = Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = isActive ? 19.0 : 15.0
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        rect,
        drawStart,
        drawSweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_InteractiveDonutPainter old) =>
      old.slices != slices ||
      old.activeIndex != activeIndex ||
      old.trackColor != trackColor;
}

class _MonthlyCashflowPainter extends CustomPainter {
  final List<CashflowPoint> points;
  final int? selectedIndex;
  final Color gridColor;
  final Color labelColor;
  final Color highlightBg;

  const _MonthlyCashflowPainter({
    required this.points,
    required this.selectedIndex,
    required this.gridColor,
    required this.labelColor,
    required this.highlightBg,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 36.0;
    const rightPad = 8.0;
    const topPad = 12.0;
    const bottomPad = 24.0;

    final plotW = math.max(1.0, size.width - leftPad - rightPad);
    final plotH = math.max(1.0, size.height - topPad - bottomPad);

    double maxVal = 100.0;
    for (final p in points) {
      if (p.income > maxVal) maxVal = p.income;
      if (p.expense > maxVal) maxVal = p.expense;
    }
    maxVal *= 1.15;

    // 4 horizontal dashed gridlines + Y labels
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;

    const steps = 4;
    for (int i = 0; i <= steps; i++) {
      final ratio = i / steps;
      final y = topPad + plotH * (1 - ratio);

      // Dashed line
      const dashW = 4.0;
      const gapW = 4.0;
      double x = leftPad;
      while (x < leftPad + plotW) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + dashW, leftPad + plotW), y),
          gridPaint,
        );
        x += dashW + gapW;
      }

      final val = maxVal * ratio;
      final yLabel = val >= 1000
          ? '${(val / 1000).toStringAsFixed(val % 1000 == 0 ? 0 : 1)}k'
          : val.round().toString();
      final tp = TextPainter(
        text: TextSpan(
          text: yLabel,
          style: TextStyle(fontSize: 10, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: leftPad - 4);
      tp.paint(canvas, Offset(leftPad - tp.width - 6, y - tp.height / 2));
    }

    if (points.isEmpty) return;

    final groupW = plotW / points.length;
    final barW = math.min(18.0, (groupW * 0.62) / 2);
    const barGap = 3.0;

    for (int i = 0; i < points.length; i++) {
      final p = points[i];
      final groupCenterX = leftPad + groupW * (i + 0.5);

      if (selectedIndex == i) {
        final bgRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            leftPad + groupW * i + 2,
            topPad,
            groupW - 4,
            plotH,
          ),
          const Radius.circular(8),
        );
        canvas.drawRRect(bgRect, Paint()..color = highlightBg);
      }

      final inH = (p.income / maxVal).clamp(0.0, 1.0) * plotH;
      final outH = (p.expense / maxVal).clamp(0.0, 1.0) * plotH;

      final inRawRect = Rect.fromLTWH(
        groupCenterX - barW - barGap / 2,
        topPad + plotH - inH,
        barW,
        inH,
      );
      if (inH > 0) {
        final inPaint = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF34D399), Color(0xFF059669)],
          ).createShader(inRawRect);
        final inRect = RRect.fromRectAndCorners(
          inRawRect,
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        );
        canvas.drawRRect(inRect, inPaint);
      }

      final outRawRect = Rect.fromLTWH(
        groupCenterX + barGap / 2,
        topPad + plotH - outH,
        barW,
        outH,
      );
      if (outH > 0) {
        final outPaint = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFB7185), Color(0xFFE11D48)],
          ).createShader(outRawRect);
        final outRect = RRect.fromRectAndCorners(
          outRawRect,
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        );
        canvas.drawRRect(outRect, outPaint);
      }

      // X-axis label
      final xTp = TextPainter(
        text: TextSpan(
          text: p.label,
          style: TextStyle(fontSize: 10.5, color: labelColor),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: groupW);
      xTp.paint(
        canvas,
        Offset(groupCenterX - xTp.width / 2, topPad + plotH + 6),
      );
    }
  }

  @override
  bool shouldRepaint(_MonthlyCashflowPainter old) =>
      old.points != points ||
      old.selectedIndex != selectedIndex ||
      old.gridColor != gridColor ||
      old.labelColor != labelColor;
}

class _CashflowTooltipCard extends StatelessWidget {
  final CashflowPoint point;
  final String currency;
  final VoidCallback onClose;

  const _CashflowTooltipCard({
    required this.point,
    required this.currency,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return GestureDetector(
      onTap: onClose,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: c.bgPrimary,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.borderButton),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: c.isDark ? 0.45 : 0.12),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              point.label,
              style: FinanceTypography.body(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFF10B981),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  'Inflow  ',
                  style: FinanceTypography.body(fontSize: 11, color: c.textSecondary),
                ),
                Text(
                  formatFinanceCurrency(point.income, currency),
                  style: FinanceTypography.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFFF43F5E),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  'Outflow ',
                  style: FinanceTypography.body(fontSize: 11, color: c.textSecondary),
                ),
                Text(
                  formatFinanceCurrency(point.expense, currency),
                  style: FinanceTypography.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

