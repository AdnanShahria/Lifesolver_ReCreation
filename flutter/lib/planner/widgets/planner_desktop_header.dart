import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/planner_enums.dart';
import '../models/task.dart';
import '../services/planner_api_service.dart';

/// Web-parity sticky desktop header for Planner on tablet/desktop (`>= 900dp`).
class PlannerDesktopHeader extends StatelessWidget {
  const PlannerDesktopHeader({
    super.key,
    required this.title,
    required this.icon,
    required this.accent,
    required this.activeCount,
    required this.doneCount,
    required this.viewMode,
    required this.onChangeViewMode,
    required this.onOpenSearch,
    required this.onAddTask,
    this.onOpenGuide,
    this.isTrashView = false,
    this.hasTrashTasks = false,
    this.onEmptyTrash,
  });

  final String title;
  final IconData icon;
  final Color accent;
  final int activeCount;
  final int doneCount;
  final PlannerViewMode viewMode;
  final ValueChanged<PlannerViewMode> onChangeViewMode;
  final VoidCallback onOpenSearch;
  final VoidCallback onAddTask;
  final VoidCallback? onOpenGuide;
  final bool isTrashView;
  final bool hasTrashTasks;
  final VoidCallback? onEmptyTrash;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      decoration: BoxDecoration(
        color: c.canvasBg.withValues(alpha: 0.92),
        border: Border(bottom: BorderSide(color: c.separator)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent.withValues(alpha: 0.28)),
            ),
            child: Icon(icon, size: 17, color: accent),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FinanceTypography.display(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '$activeCount active · $doneCount completed',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: c.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          // Inline List | Board | Matrix segmented switcher
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: c.bgSecondary,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: c.borderButton),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _HeaderModeBtn(
                  label: 'List',
                  icon: LucideIcons.layoutList,
                  selected: viewMode == PlannerViewMode.list,
                  accent: c.accent,
                  onTap: () => onChangeViewMode(PlannerViewMode.list),
                ),
                _HeaderModeBtn(
                  label: 'Board',
                  icon: LucideIcons.columns,
                  selected: viewMode == PlannerViewMode.kanban,
                  accent: c.sky,
                  onTap: () => onChangeViewMode(PlannerViewMode.kanban),
                ),
                _HeaderModeBtn(
                  label: 'Matrix',
                  icon: LucideIcons.layoutGrid,
                  selected: viewMode == PlannerViewMode.matrix,
                  accent: c.emerald,
                  onTap: () => onChangeViewMode(PlannerViewMode.matrix),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (onOpenGuide != null) ...[
            TdPressable(
              onTap: onOpenGuide,
              child: Tooltip(
                message: 'Guide',
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Icon(
                    LucideIcons.circleHelp,
                    size: 15,
                    color: c.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          TdPressable(
            onTap: onOpenSearch,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: c.bgSecondary,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.borderButton),
              ),
              child: Icon(LucideIcons.search, size: 15, color: c.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          if (isTrashView && hasTrashTasks && onEmptyTrash != null)
            BoardButton(
              label: 'Empty Trash',
              height: 34,
              variant: 'destructive',
              leadingIcon: LucideIcons.trash2,
              onPressed: onEmptyTrash,
            )
          else
            BoardButton(
              label: 'New Task',
              height: 34,
              variant: 'primary',
              leadingIcon: LucideIcons.plus,
              onPressed: onAddTask,
            ),
        ],
      ),
    );
  }
}

class _HeaderModeBtn extends StatelessWidget {
  const _HeaderModeBtn({
    required this.label,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? accent.withValues(alpha: 0.35) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: selected ? accent : c.textSecondary,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? c.textPrimary : c.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Web-parity 4-column KPI bento + Daily Execution Momentum bar (`PlannerInsightsBar.tsx`).
class PlannerInsightsBar extends StatelessWidget {
  const PlannerInsightsBar({
    super.key,
    required this.tasks,
    required this.onSelectSmartView,
    required this.onOpenMatrix,
  });

  final List<Task> tasks;
  final ValueChanged<SmartView> onSelectSmartView;
  final VoidCallback onOpenMatrix;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final todayIso = PlannerApiService.formatTodayIso();

    int pending = 0;
    int overdue = 0;
    int urgentHigh = 0;
    int completedToday = 0;
    int totalDone = 0;

    for (final t in tasks) {
      if (t.status == TaskStatus.trashed || t.wontDo || t.status == TaskStatus.wontDo) {
        continue;
      }
      final isDone = t.completed || t.status == TaskStatus.done;
      if (isDone) {
        totalDone++;
        if ((t.dueDate ?? '') == todayIso) completedToday++;
        continue;
      }
      pending++;
      if (t.dueDate != null && t.dueDate!.isNotEmpty && t.dueDate!.compareTo(todayIso) < 0) {
        overdue++;
      }
      if (t.priority == PriorityLevel.urgent || t.priority == PriorityLevel.high) {
        urgentHigh++;
      }
    }

    final total = pending + totalDone;
    final momentumPct = total > 0 ? ((totalDone / total) * 100).round() : 0;

    final cards = [
      (
        label: 'Pending Queue',
        value: '$pending',
        icon: LucideIcons.inbox,
        color: c.accent,
        onTap: () => onSelectSmartView(SmartView.all),
      ),
      (
        label: 'Overdue Radar',
        value: '$overdue',
        icon: LucideIcons.alertTriangle,
        color: overdue > 0 ? c.rose : c.textTertiary,
        onTap: () => onSelectSmartView(SmartView.today),
      ),
      (
        label: 'Urgent & High',
        value: '$urgentHigh',
        icon: LucideIcons.flame,
        color: c.amber,
        onTap: () => onSelectSmartView(SmartView.matrix),
      ),
      (
        label: 'Completed',
        value: completedToday > 0 ? '$completedToday' : '$totalDone',
        icon: LucideIcons.checkCircle2,
        color: c.emerald,
        onTap: () => onSelectSmartView(SmartView.completed),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 0.0;
        final cols = availableW >= 560 ? 4 : (availableW >= 240 ? 2 : 1);
        const gap = 8.0;
        final itemWidth = ((availableW - gap * (cols - 1)) / cols)
            .clamp(0.0, double.infinity);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final item in cards)
                  SizedBox(
                    width: itemWidth,
                    child: TdPressable(
                      onTap: item.onTap,
                      child: FinanceGlassCard(
                        borderRadius: 14,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: item.color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Icon(item.icon, size: 15, color: item.color),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.value,
                                    style: FinanceTypography.mono(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    item.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      color: c.textTertiary,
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
              ],
            ),
            const SizedBox(height: 8),
            FinanceGlassCard(
              borderRadius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Icon(LucideIcons.trendingUp, size: 14, color: c.emerald),
                  const SizedBox(width: 8),
                  Text(
                    'Daily Execution Momentum',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: c.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: momentumPct / 100.0,
                        minHeight: 6,
                        backgroundColor: c.bgTertiary,
                        valueColor: AlwaysStoppedAnimation<Color>(c.emerald),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$momentumPct%',
                    style: FinanceTypography.mono(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: c.emerald,
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: onOpenMatrix,
                    child: Text(
                      'Prioritize in Matrix →',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: c.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Inline Quick Add bar for desktop/tablet Planner workspace.
class PlannerInlineQuickAdd extends StatefulWidget {
  const PlannerInlineQuickAdd({
    super.key,
    required this.onSubmit,
    this.hintText = 'Add a task... press Enter to save',
  });

  final Future<void> Function(String title) onSubmit;
  final String hintText;

  @override
  State<PlannerInlineQuickAdd> createState() => _PlannerInlineQuickAddState();
}

class _PlannerInlineQuickAddState extends State<PlannerInlineQuickAdd> {
  final TextEditingController _ctrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSubmit(text);
      _ctrl.clear();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FinanceGlassCard(
      borderRadius: 14,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Icon(LucideIcons.plusCircle, size: 17, color: c.accent),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _ctrl,
              enabled: !_saving,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              style: TextStyle(fontSize: 13.5, color: c.textPrimary),
              decoration: InputDecoration(
                hintText: widget.hintText,
                hintStyle: TextStyle(fontSize: 13, color: c.textTertiary),
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          const SizedBox(width: 6),
          BoardButton(
            label: 'Add',
            height: 30,
            loading: _saving,
            variant: 'secondary',
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
