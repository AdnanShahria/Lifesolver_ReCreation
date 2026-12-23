import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/planner_enums.dart';
import '../models/task.dart';
import '../providers/planner_providers.dart';
import '../screens/task_detail_screen.dart';
import '../services/planner_api_service.dart';
import '../sheets/quick_add_task_sheet.dart';
import 'planner_library_primitives.dart';
import 'planner_ui_helpers.dart';

/// Intuitive Focus Matrix grouping tasks across 4 plain-English quadrants
/// with drag-and-drop priority shifting and Finance Glass Card visuals.
class EisenhowerMatrixView extends ConsumerWidget {
  const EisenhowerMatrixView({
    super.key,
    required this.tasks,
  });

  final List<Task> tasks;

  static List<_QuadrantConfig> _quadrants(FinanceColors c) => [
        _QuadrantConfig(
          id: 'q1',
          badge: 'Q1 • Urgent',
          title: 'Urgent & Important',
          subtitle: 'Must finish today or critical deadlines',
          actionLabel: 'Do First',
          priority: PriorityLevel.urgent,
          includeNone: false,
          accent: c.rose,
          icon: LucideIcons.flame,
        ),
        _QuadrantConfig(
          id: 'q2',
          badge: 'Q2 • Important',
          title: 'Plan & Focus',
          subtitle: 'High-impact goals & scheduled work',
          actionLabel: 'Schedule',
          priority: PriorityLevel.high,
          includeNone: false,
          accent: c.amber,
          icon: LucideIcons.calendarCheck2,
        ),
        _QuadrantConfig(
          id: 'q3',
          badge: 'Q3 • Quick Wins',
          title: 'Quick / Delegate',
          subtitle: 'Routine chores, messages & medium tasks',
          actionLabel: 'Delegate',
          priority: PriorityLevel.medium,
          includeNone: false,
          accent: c.accent,
          icon: LucideIcons.zap,
        ),
        _QuadrantConfig(
          id: 'q4',
          badge: 'Q4 • Later',
          title: 'Low Priority',
          subtitle: 'Someday ideas & optional backlog',
          actionLabel: 'Backlog',
          priority: PriorityLevel.low,
          includeNone: true,
          accent: c.sky,
          icon: LucideIcons.inbox,
        ),
      ];

  Future<void> _toggleComplete(
    BuildContext context,
    WidgetRef ref,
    Task task,
  ) async {
    final wasDone = task.completed || task.status == TaskStatus.done;
    try {
      await ref.read(tasksProvider.notifier).toggleComplete(task);
      if (!context.mounted) return;
      showPlannerUndoSnackBar(
        context,
        message: wasDone ? 'Task reopened' : 'Task completed',
        onUndo: () {
          ref
              .read(tasksProvider.notifier)
              .toggleComplete(
                task.copyWith(
                  completed: !wasDone,
                  status: !wasDone ? TaskStatus.done : TaskStatus.todo,
                ),
              )
              .catchError((_) {});
        },
      );
    } catch (err) {
      if (context.mounted) {
        showPlannerErrorSnackBar(
          context,
          err,
          fallback: 'Could not update task status.',
        );
      }
    }
  }

  Future<void> _moveToQuadrant(
    BuildContext context,
    WidgetRef ref,
    Task task,
    _QuadrantConfig quad,
  ) async {
    if (task.priority == quad.priority) return;
    HapticFeedback.selectionClick();
    try {
      await ref
          .read(tasksProvider.notifier)
          .updateTask(task.id, UpdateTaskInput(priority: quad.priority));
      if (!context.mounted) return;
      showPlannerInfoSnackBar(context, 'Moved to ${quad.actionLabel}');
    } catch (err) {
      if (context.mounted) {
        showPlannerErrorSnackBar(
          context,
          err,
          fallback: 'Could not change task priority.',
        );
      }
    }
  }

  /// Automated Eisenhower classification combining Importance (priority)
  /// and Urgency (overdue / due today / due within 48h).
  static String _classifyTaskQuadrant(Task t, String todayIso) {
    final bool isImportant = t.priority == PriorityLevel.urgent ||
        t.priority == PriorityLevel.high;
    final rawDue = t.dueDate;
    bool isUrgent = t.priority == PriorityLevel.urgent;
    if (!isUrgent && rawDue != null && rawDue.length >= 10) {
      final dueStr = rawDue.substring(0, 10);
      final dueDate = DateTime.tryParse(dueStr);
      final today = DateTime.tryParse(todayIso);
      if (dueDate != null && today != null) {
        final daysAway = dueDate.difference(today).inDays;
        if (daysAway <= 1) isUrgent = true; // Overdue, today, or tomorrow
      }
    }
    if (isImportant && isUrgent) return 'q1'; // Do First
    if (isImportant && !isUrgent) return 'q2'; // Schedule / Plan & Focus
    if (!isImportant && isUrgent) return 'q3'; // Quick / Delegate
    return 'q4'; // Backlog / Low Priority
  }

  List<Task> _tasksForQuadrant(
    _QuadrantConfig quad,
    List<Task> activeTasks,
    String todayIso,
  ) {
    return activeTasks
        .where((t) => _classifyTaskQuadrant(t, todayIso) == quad.id)
        .toList();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = FinanceColors.of(context);
    final quads = _quadrants(c);
    final todayIso = PlannerApiService.formatTodayIso();
    final activeTasks = tasks.where((t) {
      return !t.completed &&
          !t.wontDo &&
          t.status != TaskStatus.done &&
          t.status != TaskStatus.wontDo &&
          t.status != TaskStatus.trashed;
    }).toList();

    Widget buildCard(_QuadrantConfig quad) {
      final quadTasks = _tasksForQuadrant(quad, activeTasks, todayIso);
      final overdueCount =
          quadTasks.where((t) => isTaskOverdue(t, todayIso: todayIso)).length;

      return DragTarget<Task>(
        onWillAcceptWithDetails: (details) =>
            details.data.priority != quad.priority,
        onAcceptWithDetails: (details) =>
            _moveToQuadrant(context, ref, details.data, quad),
        builder: (context, candidateData, _) {
          return _QuadrantCard(
            config: quad,
            tasks: quadTasks,
            overdueCount: overdueCount,
            todayIso: todayIso,
            isDropHighlighted: candidateData.isNotEmpty,
            onQuickAdd: () => QuickAddTaskSheet.show(
              context,
              initialPriority: quad.priority,
            ),
            onTaskTap: (task) {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TaskDetailScreen(initialTask: task),
                ),
              );
            },
            onToggleComplete: (task) => _toggleComplete(context, ref, task),
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 600;
        final guideBanner = Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: c.glassCardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.glassCardBorder),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.sparkles, size: 14, color: c.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Focus Matrix · Long-press & drag tasks between boxes to re-prioritize',
                    style: FinanceTypography.body(
                      fontSize: 11.5,
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

        if (isWide) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
            children: [
              guideBanner,
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: buildCard(quads[0])),
                    const SizedBox(width: 12),
                    Expanded(child: buildCard(quads[1])),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: buildCard(quads[2])),
                    const SizedBox(width: 12),
                    Expanded(child: buildCard(quads[3])),
                  ],
                ),
              ),
            ],
          );
        }

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
          children: [
            guideBanner,
            for (var i = 0; i < quads.length; i++) ...[
              buildCard(quads[i]),
              if (i < quads.length - 1) const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class _QuadrantConfig {
  const _QuadrantConfig({
    required this.id,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.priority,
    required this.includeNone,
    required this.accent,
    required this.icon,
  });

  final String id;
  final String badge;
  final String title;
  final String subtitle;
  final String actionLabel;
  final PriorityLevel priority;
  final bool includeNone;
  final Color accent;
  final IconData icon;
}

class _QuadrantCard extends StatelessWidget {
  const _QuadrantCard({
    required this.config,
    required this.tasks,
    required this.overdueCount,
    required this.todayIso,
    required this.isDropHighlighted,
    required this.onQuickAdd,
    required this.onTaskTap,
    required this.onToggleComplete,
  });

  final _QuadrantConfig config;
  final List<Task> tasks;
  final int overdueCount;
  final String todayIso;
  final bool isDropHighlighted;
  final VoidCallback onQuickAdd;
  final ValueChanged<Task> onTaskTap;
  final ValueChanged<Task> onToggleComplete;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);

    return FinanceGlassCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(12),
      borderColor: isDropHighlighted
          ? config.accent
          : config.accent.withValues(alpha: 0.30),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: config.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(config.icon, size: 17, color: config.accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          config.actionLabel,
                          style: FinanceTypography.display(
                            fontSize: 14.5,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: config.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            config.badge,
                            style: FinanceTypography.body(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: config.accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      config.subtitle,
                      style: FinanceTypography.body(
                        fontSize: 11.5,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (overdueCount > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: c.roseSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$overdueCount late',
                    style: FinanceTypography.mono(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: c.rose,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: c.bgSecondary,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: c.borderButton),
                ),
                child: Text(
                  '${tasks.length}',
                  style: FinanceTypography.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: onQuickAdd,
                icon: Icon(LucideIcons.plus, size: 17, color: config.accent),
                tooltip: 'Add task to ${config.actionLabel}',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              ),
            ],
          ),
          Divider(color: c.glassCardBorder, height: 14),
          if (tasks.isEmpty)
            TdPressable(
              onTap: onQuickAdd,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: c.bgSecondary.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.borderButton),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isDropHighlighted ? LucideIcons.arrowDownCircle : LucideIcons.plus,
                      size: 14,
                      color: config.accent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isDropHighlighted
                          ? 'Drop here for ${config.actionLabel}'
                          : 'Add task to ${config.actionLabel}',
                      style: FinanceTypography.body(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Column(
              children: List.generate(tasks.length, (i) {
                final task = tasks[i];
                final overdue = isTaskOverdue(task, todayIso: todayIso);
                final dateText =
                    formatDueDateDisplay(task.dueDate, dueTime: task.dueTime);
                final row = Container(
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: InkWell(
                    onTap: () => onTaskTap(task),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 12, 6),
                      child: Row(
                        children: [
                          BenchoTaskCheckbox(
                            checked: task.completed,
                            squircle: true,
                            priorityColor: config.accent,
                            completedColor: c.emerald,
                            onTap: () => onToggleComplete(task),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  task.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: FinanceTypography.body(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                                if (dateText.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    dateText,
                                    style: FinanceTypography.mono(
                                      fontSize: 11,
                                      color: overdue ? c.rose : c.textTertiary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );

                return TdRowSettleIn(
                  delay: Duration(milliseconds: (i * 22).clamp(0, 140)),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: LongPressDraggable<Task>(
                      data: task,
                      feedback: Material(
                        color: Colors.transparent,
                        child: SizedBox(width: 260, child: row),
                      ),
                      childWhenDragging: Opacity(opacity: 0.35, child: row),
                      child: row,
                    ),
                  ),
                );
              }),
            ),
        ],
      ),
    );
  }
}
