import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/copilot_models.dart';

/// Full-height Daily Briefing panel with SpotlightCard aesthetics, shimmer skeleton,
/// `generatedBy` source badge, 4 KPI tiles, Top Priorities, **Upcoming Bills**,
/// and error + Retry state.
class OrbitBriefingPanel extends StatelessWidget {
  const OrbitBriefingPanel({
    super.key,
    required this.briefing,
    required this.loading,
    required this.error,
    required this.onRefresh,
    this.onClose,
  });

  final CopilotBriefing? briefing;
  final bool loading;
  final String? error;
  final VoidCallback onRefresh;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final b = briefing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: c.indigo.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(LucideIcons.sparkles, size: 14, color: c.indigo),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Daily Briefing',
                style: FinanceTypography.display(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Refresh briefing',
              visualDensity: VisualDensity.compact,
              onPressed: loading ? null : onRefresh,
              icon: Icon(
                LucideIcons.refreshCw,
                size: 14,
                color: loading ? c.textTertiary : c.textSecondary,
              ),
            ),
            if (onClose != null)
              IconButton(
                tooltip: 'Hide briefing',
                visualDensity: VisualDensity.compact,
                onPressed: onClose,
                icon: Icon(LucideIcons.x, size: 15, color: c.textSecondary),
              ),
          ],
        ),
        const SizedBox(height: 10),

        if (b != null) ...[
          // Source badge
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: b.generatedBy == 'ai' ? c.indigoSoft : c.emeraldSoft,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: (b.generatedBy == 'ai' ? c.indigo : c.emerald)
                      .withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                b.generatedBy == 'ai' ? 'Orbit AI Synthesis' : 'Live Snapshot',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: b.generatedBy == 'ai' ? c.indigo : c.emerald,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],

        if (loading && b == null) ...[
          _skeletonBox(c, 74),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _skeletonBox(c, 58)),
              const SizedBox(width: 8),
              Expanded(child: _skeletonBox(c, 58)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _skeletonBox(c, 58)),
              const SizedBox(width: 8),
              Expanded(child: _skeletonBox(c, 58)),
            ],
          ),
        ] else if (error != null && b == null) ...[
          SpotlightCard(
            borderRadius: 16,
            padding: const EdgeInsets.all(14),
            spotlightColor: c.rose.withValues(alpha: 0.14),
            borderColor: c.rose.withValues(alpha: 0.35),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.alertCircle, size: 15, color: c.rose),
                    const SizedBox(width: 6),
                    Text(
                      'Briefing unavailable',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: c.rose,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  error!,
                  style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                ),
                const SizedBox(height: 10),
                BoardButton(
                  label: 'Retry',
                  height: 32,
                  variant: 'secondary',
                  leadingIcon: LucideIcons.refreshCw,
                  onPressed: onRefresh,
                ),
              ],
            ),
          ),
        ] else if (b != null) ...[
          // Executive Summary Card
          SpotlightCard(
            borderRadius: 16,
            padding: const EdgeInsets.all(12),
            spotlightColor: c.indigo.withValues(alpha: 0.16),
            borderColor: c.indigo.withValues(alpha: 0.28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (loading)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: const LinearProgressIndicator(minHeight: 2.5),
                    ),
                  ),
                Text(
                  b.summary,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: c.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 4 KPI Grid
          Row(
            children: [
              Expanded(
                child: _kpiTile(
                  c,
                  'Open Tasks',
                  '${b.metrics.openTasks}',
                  '${b.metrics.overdueTasks} overdue',
                  b.metrics.overdueTasks > 0 ? c.rose : c.sky,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpiTile(
                  c,
                  'Focus Today',
                  '${b.metrics.todayFocusMinutes}m',
                  'Deep work',
                  c.amber,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _kpiTile(
                  c,
                  'Net Balance',
                  b.metrics.netBalance.toStringAsFixed(0),
                  'Spent ${b.metrics.todayExpense.toStringAsFixed(0)}',
                  c.emerald,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _kpiTile(
                  c,
                  'Due Cards',
                  '${b.metrics.dueFlashcards}',
                  '${b.metrics.totalNotes} notes',
                  c.indigo,
                ),
              ),
            ],
          ),

          // Top Priorities
          if (b.topTaskTitles.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'TOP PRIORITIES',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: c.textTertiary,
              ),
            ),
            const SizedBox(height: 8),
            for (final title in b.topTaskTitles.take(4))
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: c.bgSecondary.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: c.borderButton),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.circle, size: 12, color: c.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],

          // Upcoming Bills (parsed from API!)
          if (b.upcomingBills.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'UPCOMING BILLS',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: c.textTertiary,
              ),
            ),
            const SizedBox(height: 8),
            for (final bill in b.upcomingBills)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: c.roseSoft.withValues(alpha: c.isDark ? 0.45 : 0.65),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: c.rose.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.receipt, size: 13, color: c.rose),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bill.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                          if (bill.dueDate.isNotEmpty)
                            Text(
                              'Due ${bill.dueDate}',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: c.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      bill.amount.toStringAsFixed(0),
                      style: FinanceTypography.mono(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: c.rose,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ],
    );
  }

  Widget _skeletonBox(FinanceColors c, double height) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: c.bgSecondary.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.borderButton),
      ),
    );
  }

  Widget _kpiTile(
    FinanceColors c,
    String label,
    String value,
    String sub,
    Color accent,
  ) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.bgSecondary.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: c.borderButton),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: c.textTertiary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: FinanceTypography.mono(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: accent,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}
