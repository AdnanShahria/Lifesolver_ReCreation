import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/planner_enums.dart';
import '../models/task.dart';
import '../models/task_list.dart';
import '../providers/planner_providers.dart';
import '../screens/task_detail_screen.dart';
import '../services/planner_api_service.dart';
import 'planner_ui_helpers.dart';

/// Grouped task list view supporting normal views and Trash recovery.
class TaskListView extends ConsumerStatefulWidget {
  const TaskListView({
    super.key,
    required this.tasks,
    this.isTrashView = false,
    this.activeList,
    this.onQuickAdd,
  });

  final List<Task> tasks;
  final bool isTrashView;
  final TaskList? activeList;
  final VoidCallback? onQuickAdd;

  @override
  ConsumerState<TaskListView> createState() => _TaskListViewState();
}

class _TaskListViewState extends ConsumerState<TaskListView> {
  final Set<String> _collapsedGroups = {};

  Future<void> _handleToggleComplete(Task task) async {
    final wasDone = task.completed || task.status == TaskStatus.done;
    try {
      await ref.read(tasksProvider.notifier).toggleComplete(task);
      if (!mounted) return;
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
      if (!mounted) return;
      showPlannerErrorSnackBar(
        context,
        err,
        fallback: 'Could not update task status.',
      );
    }
  }

  Future<void> _handleTrashTask(Task task) async {
    try {
      await ref.read(tasksProvider.notifier).trashTask(task.id);
      if (!mounted) return;
      showPlannerUndoSnackBar(
        context,
        message: 'Moved "${task.title}" to trash',
        onUndo: () {
          ref.read(tasksProvider.notifier).restoreTask(task.id).catchError((_) {});
        },
      );
    } catch (err) {
      if (!mounted) return;
      showPlannerErrorSnackBar(
        context,
        err,
        fallback: 'Could not move task to trash.',
      );
    }
  }

  Future<void> _handleRestoreTask(Task task) async {
    try {
      await ref.read(tasksProvider.notifier).restoreTask(task.id);
      if (!mounted) return;
      showPlannerInfoSnackBar(context, 'Restored "${task.title}"');
    } catch (err) {
      if (!mounted) return;
      showPlannerErrorSnackBar(
        context,
        err,
        fallback: 'Could not restore task.',
      );
    }
  }

  Future<void> _confirmDeletePermanent(Task task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: CyberNoirTheme.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: CyberNoirTheme.borderSubtle),
        ),
        title: const Text(
          'Delete permanently',
          style: TextStyle(color: CyberNoirTheme.textPrimary),
        ),
        content: Text(
          'Delete "${task.title}" permanently? This cannot be undone.',
          style: const TextStyle(
            fontSize: 14,
            color: CyberNoirTheme.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: CyberNoirTheme.roseRed,
              foregroundColor: CyberNoirTheme.textPrimary,
            ),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await ref.read(tasksProvider.notifier).deletePermanent(task.id);
      if (!mounted) return;
      showPlannerInfoSnackBar(context, 'Task deleted permanently');
    } catch (err) {
      if (!mounted) return;
      showPlannerErrorSnackBar(
        context,
        err,
        fallback: 'Could not delete task permanently.',
      );
    }
  }

  void _openTaskDetail(Task task) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TaskDetailScreen(initialTask: task),
      ),
    );
  }

  List<_TaskGroup> _buildGroups(
    List<Task> tasks,
    SmartView smartView,
    String? selectedListId,
  ) {
    final todayIso = PlannerApiService.formatTodayIso();

    if (selectedListId == null && smartView == SmartView.completed) {
      return [
        _TaskGroup(
          key: 'completed',
          title: 'Completed',
          accent: CyberNoirTheme.emeraldGreen,
          tasks: tasks,
        ),
      ];
    }

    if (selectedListId == null && smartView == SmartView.wontDo) {
      return [
        _TaskGroup(
          key: 'wont_do',
          title: "Won't Do",
          accent: CyberNoirTheme.textMuted,
          tasks: tasks,
        ),
      ];
    }

    final activeList = widget.activeList;
    if (activeList != null && activeList.columns.isNotEmpty) {
      final sortedCols = [...activeList.columns]
        ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
      final colIds = {for (final c in sortedCols) c.id};

      final activeTasks = <Task>[];
      final finishedTasks = <Task>[];
      for (final task in tasks) {
        if (task.completed ||
            task.wontDo ||
            task.status == TaskStatus.done ||
            task.status == TaskStatus.wontDo) {
          finishedTasks.add(task);
        } else {
          activeTasks.add(task);
        }
      }

      final groups = <_TaskGroup>[];
      final unsectioned = activeTasks
          .where((t) => t.columnId == null || !colIds.contains(t.columnId))
          .toList();
      if (unsectioned.isNotEmpty) {
        groups.add(
          _TaskGroup(
            key: 'sec_none',
            title: 'Not Sectioned',
            accent: CyberNoirTheme.textSecondary,
            tasks: unsectioned,
          ),
        );
      }

      for (final col in sortedCols) {
        final colTasks =
            activeTasks.where((t) => t.columnId == col.id).toList();
        if (colTasks.isNotEmpty) {
          groups.add(
            _TaskGroup(
              key: 'sec_${col.id}',
              title: col.name,
              accent: CyberNoirTheme.primaryViolet,
              tasks: colTasks,
            ),
          );
        }
      }

      if (finishedTasks.isNotEmpty) {
        groups.add(
          _TaskGroup(
            key: 'finished',
            title: 'Completed',
            accent: CyberNoirTheme.emeraldGreen,
            tasks: finishedTasks,
          ),
        );
      }
      return groups;
    }

    final overdue = <Task>[];
    final today = <Task>[];
    final upcoming = <Task>[];
    final noDueDate = <Task>[];
    final finished = <Task>[];

    for (final task in tasks) {
      final isFinished = task.completed ||
          task.wontDo ||
          task.status == TaskStatus.done ||
          task.status == TaskStatus.wontDo;
      if (isFinished) {
        finished.add(task);
        continue;
      }
      final due = task.dueDate;
      if (due == null || due.isEmpty) {
        noDueDate.add(task);
      } else if (due.compareTo(todayIso) < 0) {
        overdue.add(task);
      } else if (due == todayIso) {
        today.add(task);
      } else {
        upcoming.add(task);
      }
    }

    return [
      if (overdue.isNotEmpty)
        _TaskGroup(
          key: 'overdue',
          title: 'Overdue',
          accent: CyberNoirTheme.roseRed,
          tasks: overdue,
        ),
      if (today.isNotEmpty)
        _TaskGroup(
          key: 'today',
          title: 'Today',
          accent: CyberNoirTheme.amberOrange,
          tasks: today,
        ),
      if (upcoming.isNotEmpty)
        _TaskGroup(
          key: 'upcoming',
          title: 'Upcoming',
          accent: CyberNoirTheme.cyanAccent,
          tasks: upcoming,
        ),
      if (noDueDate.isNotEmpty)
        _TaskGroup(
          key: 'no_due_date',
          title: 'No due date',
          accent: CyberNoirTheme.textSecondary,
          tasks: noDueDate,
        ),
      if (finished.isNotEmpty)
        _TaskGroup(
          key: 'finished',
          title: 'Completed',
          accent: CyberNoirTheme.emeraldGreen,
          tasks: finished,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final smartView = ref.watch(selectedSmartViewProvider);
    final selectedListId = ref.watch(selectedListIdProvider);
    final searchQuery = ref.watch(plannerSearchProvider).trim();
    final bundle = ref.watch(plannerListsProvider).valueOrNull;

    final listLookup = <String, TaskList>{
      if (bundle != null)
        for (final list in bundle.lists) list.id: list,
    };

    if (widget.tasks.isEmpty) {
      return _EmptyTasksView(
        isTrashView: widget.isTrashView,
        smartView: smartView,
        selectedListId: selectedListId,
        searchQuery: searchQuery,
        onQuickAdd: widget.onQuickAdd,
      );
    }

    if (widget.isTrashView) {
      return ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        itemCount: widget.tasks.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final task = widget.tasks[index];
          return _TrashTaskTile(
            task: task,
            onTap: () => _openTaskDetail(task),
            onRestore: () => _handleRestoreTask(task),
            onDeleteForever: () => _confirmDeletePermanent(task),
          );
        },
      );
    }

    final groups = _buildGroups(widget.tasks, smartView, selectedListId);

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: groups.length,
      itemBuilder: (context, groupIndex) {
        final group = groups[groupIndex];
        final isCollapsed = _collapsedGroups.contains(group.key);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () {
                  setState(() {
                    if (isCollapsed) {
                      _collapsedGroups.remove(group.key);
                    } else {
                      _collapsedGroups.add(group.key);
                    }
                  });
                },
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      children: [
                        Icon(
                          isCollapsed
                              ? LucideIcons.chevronRight
                              : LucideIcons.chevronDown,
                          size: 16,
                          color: CyberNoirTheme.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: group.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            group.title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: CyberNoirTheme.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: CyberNoirTheme.surfaceCardElevated,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: CyberNoirTheme.borderSubtle,
                            ),
                          ),
                          child: Text(
                            '${group.tasks.length}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              fontFeatures: [FontFeature.tabularFigures()],
                              color: CyberNoirTheme.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!isCollapsed) ...[
                const SizedBox(height: 6),
                ...group.tasks.map((task) {
                  final listObj =
                      task.listId != null ? listLookup[task.listId!] : null;
                  final showListChip = selectedListId == null &&
                      listObj != null &&
                      !listObj.isInbox;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _SwipeableTaskTile(
                      task: task,
                      taskList: showListChip ? listObj : null,
                      onTap: () => _openTaskDetail(task),
                      onToggleComplete: () => _handleToggleComplete(task),
                      onTrash: () => _handleTrashTask(task),
                    ),
                  );
                }),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _TaskGroup {
  const _TaskGroup({
    required this.key,
    required this.title,
    required this.accent,
    required this.tasks,
  });

  final String key;
  final String title;
  final Color accent;
  final List<Task> tasks;
}

class _SwipeableTaskTile extends StatelessWidget {
  const _SwipeableTaskTile({
    required this.task,
    required this.onTap,
    required this.onToggleComplete,
    required this.onTrash,
    this.taskList,
  });

  final Task task;
  final TaskList? taskList;
  final VoidCallback onTap;
  final VoidCallback onToggleComplete;
  final VoidCallback onTrash;

  @override
  Widget build(BuildContext context) {
    final isDone = task.completed || task.status == TaskStatus.done;
    final isWontDo = task.wontDo || task.status == TaskStatus.wontDo;
    final overdue = isTaskOverdue(task);
    final totalSubtasks = task.subtasks.length;
    final doneSubtasks = task.subtasks.where((s) => s.completed).length;
    final dateText = formatDueDateDisplay(task.dueDate, dueTime: task.dueTime);

    return Dismissible(
      key: ValueKey('task_${task.id}'),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          onToggleComplete();
          return false;
        }
        return true;
      },
      onDismissed: (direction) {
        if (direction == DismissDirection.endToStart) {
          onTrash();
        }
      },
      background: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: CyberNoirTheme.emeraldGreen.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: CyberNoirTheme.emeraldGreen.withValues(alpha: 0.35),
          ),
        ),
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            const Icon(
              LucideIcons.check,
              size: 18,
              color: CyberNoirTheme.emeraldGreen,
            ),
            const SizedBox(width: 8),
            Text(
              isDone ? 'Reopen' : 'Complete',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: CyberNoirTheme.emeraldGreen,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: CyberNoirTheme.roseRed.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: CyberNoirTheme.roseRed.withValues(alpha: 0.35),
          ),
        ),
        alignment: Alignment.centerRight,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Trash',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: CyberNoirTheme.roseRed,
              ),
            ),
            SizedBox(width: 8),
            Icon(
              LucideIcons.trash2,
              size: 18,
              color: CyberNoirTheme.roseRed,
            ),
          ],
        ),
      ),
      child: Material(
        color: CyberNoirTheme.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: CyberNoirTheme.borderSubtle),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircularTaskCheckbox(
                  checked: isDone,
                  wontDo: isWontDo,
                  priority: task.priority,
                  onTap: onToggleComplete,
                ),
                const SizedBox(width: 4),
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
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            height: 1.35,
                            color: (isDone || isWontDo)
                                ? CyberNoirTheme.textSecondary
                                : CyberNoirTheme.textPrimary,
                            decoration: (isDone || isWontDo)
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                          ),
                        ),
                        if (dateText.isNotEmpty ||
                            taskList != null ||
                            totalSubtasks > 0 ||
                            task.tags.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              if (dateText.isNotEmpty)
                                _MetaPill(
                                  icon: LucideIcons.clock,
                                  label: dateText,
                                  color: overdue
                                      ? CyberNoirTheme.roseRed
                                      : CyberNoirTheme.textSecondary,
                                  backgroundColor: overdue
                                      ? CyberNoirTheme.roseRed
                                          .withValues(alpha: 0.14)
                                      : CyberNoirTheme.surfaceCardElevated,
                                ),
                              if (taskList != null)
                                _MetaPill(
                                  dotColor: parseHexColor(taskList!.color),
                                  label: taskList!.name,
                                  color: CyberNoirTheme.textSecondary,
                                  backgroundColor:
                                      CyberNoirTheme.surfaceCardElevated,
                                ),
                              if (totalSubtasks > 0)
                                _MetaPill(
                                  icon: LucideIcons.checkSquare,
                                  label: '$doneSubtasks/$totalSubtasks',
                                  color: CyberNoirTheme.textSecondary,
                                  backgroundColor:
                                      CyberNoirTheme.surfaceCardElevated,
                                  tabular: true,
                                ),
                              ...task.tags.take(2).map(
                                    (tag) => _MetaPill(
                                      icon: LucideIcons.tag,
                                      label: '#$tag',
                                      color: CyberNoirTheme.cyanAccent,
                                      backgroundColor:
                                          CyberNoirTheme.surfaceCardElevated,
                                    ),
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
  }
}

class _TrashTaskTile extends StatelessWidget {
  const _TrashTaskTile({
    required this.task,
    required this.onTap,
    required this.onRestore,
    required this.onDeleteForever,
  });

  final Task task;
  final VoidCallback onTap;
  final VoidCallback onRestore;
  final VoidCallback onDeleteForever;

  @override
  Widget build(BuildContext context) {
    final dateText = formatDueDateDisplay(task.dueDate, dueTime: task.dueTime);

    return Material(
      color: CyberNoirTheme.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: CyberNoirTheme.borderSubtle),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: CyberNoirTheme.textSecondary,
                      ),
                    ),
                    if (dateText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        dateText,
                        style: const TextStyle(
                          fontSize: 13,
                          color: CyberNoirTheme.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onRestore,
                icon: const Icon(
                  LucideIcons.rotateCcw,
                  size: 18,
                  color: CyberNoirTheme.emeraldGreen,
                ),
                tooltip: 'Restore task',
                constraints: const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
              ),
              IconButton(
                onPressed: onDeleteForever,
                icon: const Icon(
                  LucideIcons.trash2,
                  size: 18,
                  color: CyberNoirTheme.roseRed,
                ),
                tooltip: 'Delete permanently',
                constraints: const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.label,
    required this.color,
    required this.backgroundColor,
    this.icon,
    this.dotColor,
    this.tabular = false,
  });

  final String label;
  final Color color;
  final Color backgroundColor;
  final IconData? icon;
  final Color? dotColor;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ] else if (dotColor != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              fontFeatures:
                  tabular ? const [FontFeature.tabularFigures()] : null,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTasksView extends StatelessWidget {
  const _EmptyTasksView({
    required this.isTrashView,
    required this.smartView,
    required this.selectedListId,
    required this.searchQuery,
    this.onQuickAdd,
  });

  final bool isTrashView;
  final SmartView smartView;
  final String? selectedListId;
  final String searchQuery;
  final VoidCallback? onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final String title;
    final String subtitle;

    if (searchQuery.isNotEmpty) {
      icon = LucideIcons.search;
      title = 'No matching tasks';
      subtitle = 'Try a different keyword or clear your search filter.';
    } else if (isTrashView) {
      icon = LucideIcons.trash2;
      title = 'Trash is empty';
      subtitle = 'Deleted tasks stay here until you restore or remove them.';
    } else if (selectedListId == null && smartView == SmartView.completed) {
      icon = LucideIcons.checkSquare;
      title = 'No completed tasks yet';
      subtitle = 'Checked-off tasks appear here for review.';
    } else if (selectedListId == null && smartView == SmartView.wontDo) {
      icon = LucideIcons.ban;
      title = "Nothing marked Won't Do";
      subtitle = 'Tasks you intentionally skip will be listed here.';
    } else if (selectedListId == null && smartView == SmartView.today) {
      icon = LucideIcons.sun;
      title = 'Clear schedule for today';
      subtitle = 'Add a task for today or check your Inbox.';
    } else {
      icon = LucideIcons.inbox;
      title = 'No tasks here';
      subtitle = 'Add a task to start organizing your work.';
    }

    final canAdd = !isTrashView &&
        searchQuery.isEmpty &&
        !(selectedListId == null &&
            (smartView == SmartView.completed ||
                smartView == SmartView.wontDo)) &&
        onQuickAdd != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: CyberNoirTheme.surfaceCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: CyberNoirTheme.borderSubtle),
                      ),
                      child: Icon(
                        icon,
                        size: 24,
                        color: CyberNoirTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: CyberNoirTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: CyberNoirTheme.textSecondary,
                      ),
                    ),
                    if (canAdd) ...[
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 44,
                        child: FilledButton.icon(
                          onPressed: onQuickAdd,
                          style: FilledButton.styleFrom(
                            backgroundColor: CyberNoirTheme.primaryViolet,
                            foregroundColor: CyberNoirTheme.textPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: const Icon(LucideIcons.plus, size: 16),
                          label: const Text('New task'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
