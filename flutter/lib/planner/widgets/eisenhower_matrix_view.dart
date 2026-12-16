import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/planner_enums.dart';
import '../models/task.dart';
import '../providers/planner_providers.dart';
import '../screens/task_detail_screen.dart';
import '../sheets/quick_add_task_sheet.dart';
import '../services/planner_api_service.dart';
import 'planner_ui_helpers.dart';

/// Responsive 2x2 Eisenhower Matrix view grouping active tasks by priority.
class EisenhowerMatrixView extends ConsumerWidget {
  const EisenhowerMatrixView({
    super.key,
    required this.tasks,
  });

  final List<Task> tasks;

  static const List<_QuadrantConfig> _quadrants = [
    _QuadrantConfig(
      id: 'q1',
      title: 'Urgent & Important',
      subtitle: 'Crises, deadlines, pressing issues',
      actionLabel: 'Do First',
      priority: PriorityLevel.urgent,
      includeNone: false,
      accent: CyberNoirTheme.roseRed,
      icon: LucideIcons.alertTriangle,
    ),
    _QuadrantConfig(
      id: 'q2',
      title: 'Not Urgent & Important',
      subtitle: 'Planning, strategy, long-term focus',
      actionLabel: 'Schedule',
      priority: PriorityLevel.high,
      includeNone: false,
      accent: CyberNoirTheme.amberOrange,
      icon: LucideIcons.calendar,
    ),
    _QuadrantConfig(
      id: 'q3',
      title: 'Urgent & Not Important',
      subtitle: 'Interruptions, busywork, delegations',
      actionLabel: 'Delegate',
      priority: PriorityLevel.medium,
      includeNone: false,
      accent: CyberNoirTheme.primaryViolet,
      icon: LucideIcons.users,
    ),
    _QuadrantConfig(
      id: 'q4',
      title: 'Not Urgent & Not Important',
      subtitle: 'Distractions, trivial tasks, low priority',
      actionLabel: 'Eliminate',
      priority: PriorityLevel.low,
      includeNone: true,
      accent: CyberNoirTheme.skyBlue,
      icon: LucideIcons.archive,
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

  List<Task> _tasksForQuadrant(_QuadrantConfig quad, List<Task> activeTasks) {
    return activeTasks.where((t) {
      if (quad.includeNone) {
        return t.priority == PriorityLevel.low ||
            t.priority == PriorityLevel.none;
      }
      return t.priority == quad.priority;
    }).toList();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todayIso = PlannerApiService.formatTodayIso();
    final activeTasks = tasks.where((t) {
      return !t.completed &&
          !t.wontDo &&
          t.status != TaskStatus.done &&
          t.status != TaskStatus.wontDo &&
          t.status != TaskStatus.trashed;
    }).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 600;

        Widget buildCard(_QuadrantConfig quad) {
          final quadTasks = _tasksForQuadrant(quad, activeTasks);
          final overdueCount = quadTasks
              .where((t) => isTaskOverdue(t, todayIso: todayIso))
              .length;

          return _QuadrantCard(
            config: quad,
            tasks: quadTasks,
            overdueCount: overdueCount,
            todayIso: todayIso,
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
        }

        if (isWide) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: buildCard(_quadrants[0])),
                    const SizedBox(width: 12),
                    Expanded(child: buildCard(_quadrants[1])),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: buildCard(_quadrants[2])),
                    const SizedBox(width: 12),
                    Expanded(child: buildCard(_quadrants[3])),
                  ],
                ),
              ),
            ],
          );
        }

        return ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          itemCount: _quadrants.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) => buildCard(_quadrants[index]),
        );
      },
    );
  }
}

class _QuadrantConfig {
  const _QuadrantConfig({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    required this.priority,
    required this.includeNone,
    required this.accent,
    required this.icon,
  });

  final String id;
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
    required this.onQuickAdd,
    required this.onTaskTap,
    required this.onToggleComplete,
  });

  final _QuadrantConfig config;
  final List<Task> tasks;
  final int overdueCount;
  final String todayIso;
  final VoidCallback onQuickAdd;
  final ValueChanged<Task> onTaskTap;
  final ValueChanged<Task> onToggleComplete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CyberNoirTheme.surfaceCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: config.accent.withValues(alpha: 0.28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: config.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  config.icon,
                  size: 18,
                  color: config.accent,
                ),
              ),
              const SizedBox(width: 10),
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
                          config.actionLabel,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: CyberNoirTheme.textPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: config.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            config.title,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: config.accent,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      config.subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: CyberNoirTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (overdueCount > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: CyberNoirTheme.roseRed.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$overdueCount late',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                          color: CyberNoirTheme.roseRed,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: CyberNoirTheme.surfaceCardElevated,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: CyberNoirTheme.borderSubtle),
                    ),
                    child: Text(
                      '${tasks.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                        color: CyberNoirTheme.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: onQuickAdd,
                    icon: const Icon(
                      LucideIcons.plus,
                      size: 18,
                      color: CyberNoirTheme.textPrimary,
                    ),
                    tooltip: 'Add task to ${config.actionLabel}',
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Divider(color: CyberNoirTheme.borderSubtle, height: 18),

          if (tasks.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
              decoration: BoxDecoration(
                color: CyberNoirTheme.surfaceCardElevated.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: CyberNoirTheme.borderSubtle),
              ),
              child: Text(
                'No tasks in ${config.actionLabel}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: CyberNoirTheme.textMuted,
                ),
              ),
            )
          else
            Column(
              children: tasks.map((task) {
                final overdue = isTaskOverdue(task, todayIso: todayIso);
                final dateText =
                    formatDueDateDisplay(task.dueDate, dueTime: task.dueTime);
                final totalSubtasks = task.subtasks.length;
                final doneSubtasks =
                    task.subtasks.where((s) => s.completed).length;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: CyberNoirTheme.surfaceCardElevated,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: CyberNoirTheme.borderSubtle),
                    ),
                    child: InkWell(
                      onTap: () => onTaskTap(task),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 4, 12, 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircularTaskCheckbox(
                              checked: task.completed,
                              priority: task.priority,
                              colorOverride: config.accent,
                              onTap: () => onToggleComplete(task),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      task.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: CyberNoirTheme.textPrimary,
                                      ),
                                    ),
                                    if (dateText.isNotEmpty ||
                                        totalSubtasks > 0) ...[
                                      const SizedBox(height: 5),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        children: [
                                          if (dateText.isNotEmpty)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  LucideIcons.clock,
                                                  size: 12,
                                                  color: overdue
                                                      ? CyberNoirTheme.roseRed
                                                      : CyberNoirTheme
                                                          .textSecondary,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  dateText,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: overdue
                                                        ? CyberNoirTheme.roseRed
                                                        : CyberNoirTheme
                                                            .textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          if (totalSubtasks > 0)
                                            Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  LucideIcons.checkSquare,
                                                  size: 12,
                                                  color: CyberNoirTheme
                                                      .textSecondary,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  '$doneSubtasks/$totalSubtasks',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontFeatures: [
                                                      FontFeature
                                                          .tabularFigures(),
                                                    ],
                                                    color: CyberNoirTheme
                                                        .textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
