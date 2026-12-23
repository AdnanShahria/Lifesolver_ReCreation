part of '../finance_budgets_tab.dart';

class _BudgetBalanceRingPainter extends CustomPainter {
  final double progress;
  final Color ringColor;
  final Color trackColor;

  const _BudgetBalanceRingPainter({
    required this.progress,
    required this.ringColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 10;
    const strokeWidth = 10.0;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final sweep = 2 * math.pi * progress.clamp(0.0, 1.0);
    final gradColors = FinanceCategoryUtils.dynamicGradient(ringColor).colors;
    final arcPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0.0,
        endAngle: math.max(0.05, sweep),
        colors: gradColors,
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(_BudgetBalanceRingPainter old) =>
      old.progress != progress ||
      old.ringColor != ringColor ||
      old.trackColor != trackColor;
}

class _OverviewMetricRow extends StatelessWidget {
  final Widget leading;
  final String value;
  final Color valueColor;

  const _OverviewMetricRow({
    required this.leading,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        leading,
        const SizedBox(width: 8),
        Flexible(
          child: FlipCounter(
            value: value,
            style: FinanceTypography.mono(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _BudgetCard extends StatelessWidget {
  final BudgetModel budget;
  final String currency;
  final BudgetGuardrailSettings settings;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;

  const _BudgetCard({
    required this.budget,
    required this.currency,
    required this.settings,
    this.onEdit,
    required this.onDelete,
  });

  String _periodLabel() {
    switch ((budget.period ?? 'monthly').toLowerCase()) {
      case 'weekly':
        return 'Weekly';
      case 'yearly':
        return 'Yearly';
      default:
        return 'Monthly';
    }
  }

  String? _dateWindowLabel() {
    final start = budget.startDate;
    if (start == null || start.isEmpty) return null;
    final parsedStart = DateTime.tryParse(start);
    if (parsedStart == null) return null;
    final period = (budget.period ?? 'monthly').toLowerCase();
    if (period == 'monthly' && (budget.durationDays == null || budget.durationDays == 30)) {
      return DateFormat('MMM yyyy').format(parsedStart);
    }
    if (period == 'yearly' && (budget.durationDays == null || budget.durationDays == 365)) {
      return DateFormat('yyyy').format(parsedStart);
    }
    final end = budget.endDate ?? budget.deadlineDate;
    final parsedEnd = end != null ? DateTime.tryParse(end) : null;
    final fmt = DateFormat('MMM d');
    if (parsedEnd != null) {
      return '${fmt.format(parsedStart)} – ${fmt.format(parsedEnd)}';
    }
    return fmt.format(parsedStart);
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final double percentSpent = budget.percentSpent;
    final bool isExceeded = settings.alertsEnabled &&
        (budget.status == 'exceeded' || percentSpent >= 100.0);
    final bool isWarning = settings.alertsEnabled &&
        !isExceeded &&
        (budget.status == 'warning' || percentSpent >= settings.warnThreshold);

    final Color statusColor =
        isExceeded ? c.rose : (isWarning ? c.amber : c.emerald);
    final Color statusBg =
        isExceeded ? c.roseSoft : (isWarning ? c.amberSoft : c.emeraldSoft);
    final String statusLabel =
        isExceeded ? 'Over' : (isWarning ? 'Near limit' : 'On track');
    final IconData statusIcon = isExceeded
        ? LucideIcons.xCircle
        : (isWarning ? LucideIcons.alertTriangle : LucideIcons.checkCircle2);

    final Color barColor = isExceeded
        ? c.rose
        : (isWarning ? c.amber : c.accent);

    final String pctStr = percentSpent % 1 == 0
        ? percentSpent.toStringAsFixed(0)
        : percentSpent.toStringAsFixed(1);

    return FinanceGlassCard(
      borderRadius: 16,
      padding: const EdgeInsets.all(16),
      borderColor: isExceeded
          ? c.rose.withValues(alpha: 0.40)
          : (isWarning ? c.amber.withValues(alpha: 0.40) : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          budget.name,
                          style: FinanceTypography.display(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        if (budget.isSpecial == 1)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.indigoSoft,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: c.indigo.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Text(
                              'Capital',
                              style: FinanceTypography.mono(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: c.indigo,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    RichText(
                      text: TextSpan(
                        style: FinanceTypography.body(
                          fontSize: 12,
                          color: c.textSecondary,
                        ),
                        children: budget.isOverallPeriod
                            ? [
                                TextSpan(
                                  text: '${_periodLabel()} Budget',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                                TextSpan(
                                  text: _dateWindowLabel() != null
                                      ? ' · ${_dateWindowLabel()}'
                                      : ' · All categories',
                                ),
                              ]
                            : [
                                const TextSpan(text: 'Category: '),
                                TextSpan(
                                  text: (budget.category != null && budget.category!.isNotEmpty)
                                      ? budget.category!
                                      : 'General',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: statusColor.withValues(alpha: 0.28)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusIcon, size: 12, color: statusColor),
                        const SizedBox(width: 4),
                        Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onEdit != null) ...[
                    const SizedBox(width: 4),
                    TdPressable(
                      onTap: onEdit,
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: Center(
                          child: Icon(
                            LucideIcons.pencil,
                            size: 14,
                            color: c.textTertiary,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 2),
                  TdPressable(
                    onTap: onDelete,
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: Center(
                        child: Icon(
                          LucideIcons.trash2,
                          size: 14,
                          color: c.textTertiary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              RichText(
                text: TextSpan(
                  style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                  children: [
                    const TextSpan(text: 'Spent '),
                    TextSpan(
                      text: formatFinanceCurrency(budget.currentAmount, currency),
                      style: FinanceTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '$pctStr%',
                style: FinanceTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isExceeded
                      ? c.rose
                      : (isWarning ? c.amber : c.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 8,
              width: double.infinity,
              color: c.bgTertiary,
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: (percentSpent / 100.0).clamp(0.0, 1.0),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    gradient: FinanceCategoryUtils.dynamicGradient(barColor),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: c.separator),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              RichText(
                text: TextSpan(
                  style: FinanceTypography.body(fontSize: 12, color: c.textSecondary),
                  children: [
                    const TextSpan(text: 'Limit '),
                    TextSpan(
                      text: formatFinanceCurrency(budget.targetAmount, currency),
                      style: FinanceTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                budget.remaining >= 0
                    ? '${formatFinanceCurrency(budget.remaining, currency)} left'
                    : '+${formatFinanceCurrency(budget.remaining.abs(), currency)} over',
                style: FinanceTypography.mono(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: budget.remaining < 0 ? c.rose : c.emerald,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

