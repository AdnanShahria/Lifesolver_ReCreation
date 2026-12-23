import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/planner_enums.dart';
import '../models/task.dart';
import '../models/task_list.dart';
import '../providers/planner_providers.dart';
import '../screens/task_detail_screen.dart';
import '../services/planner_api_service.dart';
import 'planner_library_primitives.dart';
import 'planner_ui_helpers.dart';

part 'list_view/task_list_rows.dart';

/// Grouped Planner task list styled with Finance Glass Cards,
/// Transitions.dev staggered row motion, and Bencho squircle checkboxes.
class TaskListView extends ConsumerStatefulWidget {
  const TaskListView({
    super.key,
    required this.tasks,
    this.isTrashView = false,
    this.activeList,
    this.onQuickAdd,
    this.bottomClearance = 120.0,
    this.onSelectTask,
    this.selectedTaskId,
    this.isDesktopCards = false,
  });

  final List<Task> tasks;
  final bool isTrashView;
  final TaskList? activeList;
  final VoidCallback? onQuickAdd;
  final double bottomClearance;
  final ValueChanged<Task>? onSelectTask;
  final String? selectedTaskId;
  final bool isDesktopCards;

  @override
  ConsumerState<TaskListView> createState() => _TaskListViewState();
}

class _TaskListViewState extends ConsumerState<TaskListView> {
  final Set<String> _collapsedGroups = {'finished'};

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
    final palette = PlannerPalette.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: palette.elevatedSheet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.hairline),
        ),
        title: Text(
          'Delete permanently',
          style: TextStyle(color: palette.textPrimary),
        ),
        content: Text(
          'Delete "${task.title}" permanently? This cannot be undone.',
          style: TextStyle(
            fontSize: 14,
            color: palette.textSecondary,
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
              backgroundColor: PlannerPalette.priorityHigh,
              foregroundColor: Colors.white,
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
    if (widget.onSelectTask != null) {
      widget.onSelectTask!(task);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TaskDetailScreen(initialTask: task),
      ),
    );
  }

  Future<void> _rescheduleAllOverdueToday(List<Task> overdueTasks) async {
    if (overdueTasks.isEmpty) return;
    final todayIso = PlannerApiService.formatTodayIso();
    try {
      await ref.read(tasksProvider.notifier).batchTasks(
        taskIds: overdueTasks.map((t) => t.id).toList(),
        action: 'move',
        data: {'dueDate': todayIso},
      );
      if (!mounted) return;
      showPlannerInfoSnackBar(
        context,
        'Rescheduled ${overdueTasks.length} overdue tasks to Today',
      );
    } catch (err) {
      if (!mounted) return;
      showPlannerErrorSnackBar(
        context,
        err,
        fallback: 'Could not reschedule overdue tasks.',
      );
    }
  }

  String _selectedDayGroupTitle(String selectedDate, String todayIso) {
    if (selectedDate == todayIso) return 'Today';
    final parsed = tryParseIsoDay(selectedDate);
    if (parsed == null) return selectedDate;
    final today = tryParseIsoDay(todayIso) ?? DateTime.now();
    final diff = parsed.difference(today).inDays;
    if (diff == 1) return 'Tomorrow';
    if (diff == -1) return 'Yesterday';
    return DateFormat('EEE, MMM d').format(parsed);
  }

  List<_TaskGroup> _buildGroups(
    List<Task> tasks,
    SmartView smartView,
    String? selectedListId,
    String? selectedDate,
  ) {
    final todayIso = PlannerApiService.formatTodayIso();

    if (selectedListId == null && smartView == SmartView.completed) {
      return [
        _TaskGroup(
          key: 'completed_only',
          title: 'Completed',
          accent: PlannerPalette.addEmerald,
          tasks: tasks,
        ),
      ];
    }

    if (selectedListId == null && smartView == SmartView.wontDo) {
      return [
        _TaskGroup(
          key: 'wont_do',
          title: "Won't Do",
          accent: PlannerPalette.priorityNone,
          tasks: tasks,
        ),
      ];
    }

    if (selectedDate != null) {
      final overdue = <Task>[];
      final selectedDayTasks = <Task>[];
      final finished = <Task>[];
      final isSelectedToday = selectedDate == todayIso;

      for (final task in tasks) {
        final isFinished = task.completed ||
            task.wontDo ||
            task.status == TaskStatus.done ||
            task.status == TaskStatus.wontDo;
        final due = task.dueDate;
        if (isFinished) {
          if (due == selectedDate || (isSelectedToday && due != null && due.compareTo(todayIso) <= 0)) {
            finished.add(task);
          }
          continue;
        }
        if (due == selectedDate) {
          selectedDayTasks.add(task);
        } else if (isSelectedToday && due != null && due.isNotEmpty && due.compareTo(todayIso) < 0) {
          overdue.add(task);
        }
      }

      return [
        if (overdue.isNotEmpty)
          _TaskGroup(
            key: 'overdue',
            title: 'Overdue',
            accent: PlannerPalette.priorityHigh,
            tasks: overdue,
          ),
        if (selectedDayTasks.isNotEmpty)
          _TaskGroup(
            key: 'selected_day',
            title: _selectedDayGroupTitle(selectedDate, todayIso),
            accent: PlannerPalette.accentBlue,
            tasks: selectedDayTasks,
          ),
        if (finished.isNotEmpty)
          _TaskGroup(
            key: 'finished',
            title: 'Completed',
            accent: PlannerPalette.addEmerald,
            tasks: finished,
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
            accent: PlannerPalette.priorityNone,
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
              accent: PlannerPalette.accentBlue,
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
            accent: PlannerPalette.addEmerald,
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
          accent: PlannerPalette.priorityHigh,
          tasks: overdue,
        ),
      if (today.isNotEmpty)
        _TaskGroup(
          key: 'today',
          title: 'Today',
          accent: PlannerPalette.accentBlue,
          tasks: today,
        ),
      if (upcoming.isNotEmpty)
        _TaskGroup(
          key: 'upcoming',
          title: 'Upcoming',
          accent: PlannerPalette.accentBlue,
          tasks: upcoming,
        ),
      if (noDueDate.isNotEmpty)
        _TaskGroup(
          key: 'no_due_date',
          title: 'No due date',
          accent: PlannerPalette.priorityNone,
          tasks: noDueDate,
        ),
      if (finished.isNotEmpty)
        _TaskGroup(
          key: 'finished',
          title: 'Completed',
          accent: PlannerPalette.addEmerald,
          tasks: finished,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final palette = PlannerPalette.of(context);
    final smartView = ref.watch(selectedSmartViewProvider);
    final selectedListId = ref.watch(selectedListIdProvider);
    final selectedDate = ref.watch(selectedPlannerDateProvider);
    final searchQuery = ref.watch(plannerSearchProvider).trim();
    final bundle = ref.watch(plannerListsProvider).valueOrNull;

    final listLookup = <String, TaskList>{
      if (bundle != null)
        for (final list in bundle.lists) list.id: list,
    };

    final c = FinanceColors.of(context);
    final selectedIds = ref.watch(selectedPlannerTaskIdsProvider);
    final selectionMode = selectedIds.isNotEmpty;

    void toggleSelection(Task task) {
      HapticFeedback.selectionClick();
      final next = Set<String>.from(selectedIds);
      if (next.contains(task.id)) {
        next.remove(task.id);
      } else {
        next.add(task.id);
      }
      ref.read(selectedPlannerTaskIdsProvider.notifier).state = next;
    }

    if (widget.isTrashView) {
      if (widget.tasks.isEmpty) {
        return _EmptyTasksView(
          isTrashView: true,
          smartView: smartView,
          selectedListId: selectedListId,
          selectedDate: selectedDate,
          searchQuery: searchQuery,
          bottomClearance: widget.bottomClearance,
          onQuickAdd: widget.onQuickAdd,
        );
      }
      return ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 10, 16, widget.bottomClearance),
        itemCount: widget.tasks.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final task = widget.tasks[index];
          return TdRowSettleIn(
            delay: Duration(milliseconds: (index * 24).clamp(0, 160)),
            child: _TrashTaskTile(
              task: task,
              palette: palette,
              onTap: () => _openTaskDetail(task),
              onRestore: () => _handleRestoreTask(task),
              onDeleteForever: () => _confirmDeletePermanent(task),
            ),
          );
        },
      );
    }

    final groups = _buildGroups(
      widget.tasks,
      smartView,
      selectedListId,
      selectedDate,
    );

    if (groups.isEmpty) {
      return _EmptyTasksView(
        isTrashView: false,
        smartView: smartView,
        selectedListId: selectedListId,
        selectedDate: selectedDate,
        searchQuery: searchQuery,
        bottomClearance: widget.bottomClearance,
        onQuickAdd: widget.onQuickAdd,
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 8, 16, widget.bottomClearance),
      itemCount: groups.length,
      itemBuilder: (context, groupIndex) {
        final group = groups[groupIndex];
        final isCollapsed = _collapsedGroups.contains(group.key);
        final isOverdueGroup = group.key == 'overdue';
        final isFinishedGroup = group.key == 'finished';

        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: widget.isDesktopCards ? 960 : double.infinity,
            ),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: widget.isDesktopCards
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () {
                            setState(() {
                              if (isCollapsed) {
                                _collapsedGroups.remove(group.key);
                              } else {
                                _collapsedGroups.add(group.key);
                              }
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: isOverdueGroup
                                        ? c.rose
                                        : isFinishedGroup
                                            ? c.emerald
                                            : c.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  group.title,
                                  style: FinanceTypography.body(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: isOverdueGroup
                                        ? c.rose
                                        : isFinishedGroup
                                            ? c.textSecondary
                                            : c.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.bgSecondary,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(color: c.borderButton),
                                  ),
                                  child: Text(
                                    '${group.tasks.length}',
                                    style: FinanceTypography.mono(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                if (isOverdueGroup && group.tasks.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: TdPressable(
                                      onTap: () =>
                                          _rescheduleAllOverdueToday(group.tasks),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: c.accentSoft,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(
                                            color: c.accent.withValues(alpha: 0.35),
                                          ),
                                        ),
                                        child: Text(
                                          'Reschedule All to Today',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: c.accent,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                Icon(
                                  isCollapsed
                                      ? LucideIcons.chevronRight
                                      : LucideIcons.chevronDown,
                                  size: 16,
                                  color: c.textTertiary,
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (!isCollapsed)
                          for (var i = 0; i < group.tasks.length; i++)
                            Builder(
                              builder: (context) {
                                final task = group.tasks[i];
                                final listObj = task.listId != null
                                    ? listLookup[task.listId!]
                                    : null;
                                final showListName = selectedListId == null &&
                                    listObj != null &&
                                    !listObj.isInbox;
                                final isSelected = selectedIds.contains(task.id) ||
                                    widget.selectedTaskId == task.id;
                                final pColor = task.priority == PriorityLevel.none
                                    ? c.borderButtonHover
                                    : priorityColor(task.priority);

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: TdRowSettleIn(
                                    delay: Duration(
                                      milliseconds: (i * 20).clamp(0, 140),
                                    ),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: c.bgSecondary.withValues(
                                          alpha: c.isDark ? 0.72 : 0.96,
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: isSelected
                                              ? c.accent.withValues(alpha: 0.6)
                                              : c.borderButton,
                                        ),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: IntrinsicHeight(
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Container(
                                              width: 4,
                                              color: pColor,
                                            ),
                                            Expanded(
                                              child: _MinimalTaskRow(
                                                task: task,
                                                listName: showListName
                                                    ? listObj.name
                                                    : null,
                                                palette: palette,
                                                isSelected: isSelected,
                                                onTap: selectionMode
                                                    ? () => toggleSelection(task)
                                                    : () => _openTaskDetail(task),
                                                onLongPress: () =>
                                                    toggleSelection(task),
                                                onToggleComplete: () =>
                                                    _handleToggleComplete(task),
                                                onTrash: () =>
                                                    _handleTrashTask(task),
                                              ),
                                            ),
                                            if (!selectionMode)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  right: 8,
                                                ),
                                                child: Center(
                                                  child: IconButton(
                                                    tooltip: 'Move to trash',
                                                    visualDensity:
                                                        VisualDensity.compact,
                                                    onPressed: () =>
                                                        _handleTrashTask(task),
                                                    icon: Icon(
                                                      LucideIcons.trash2,
                                                      size: 14,
                                                      color: c.textTertiary,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                      ],
                    )
                  : FinanceGlassCard(
                      borderRadius: 18,
                      padding: EdgeInsets.zero,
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
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        color: isOverdueGroup
                                            ? c.rose
                                            : isFinishedGroup
                                                ? c.emerald
                                                : c.accent,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        group.title,
                                        style: FinanceTypography.body(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: isOverdueGroup
                                              ? c.rose
                                              : isFinishedGroup
                                                  ? c.textSecondary
                                                  : c.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.bgSecondary,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        '${group.tasks.length}',
                                        style: FinanceTypography.mono(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: c.textTertiary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Icon(
                                      isCollapsed
                                          ? LucideIcons.chevronRight
                                          : LucideIcons.chevronDown,
                                      size: 16,
                                      color: c.textTertiary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (!isCollapsed) ...[
                            Divider(height: 1, color: c.glassCardBorder),
                            for (var i = 0; i < group.tasks.length; i++) ...[
                              Builder(
                                builder: (context) {
                                  final task = group.tasks[i];
                                  final listObj = task.listId != null
                                      ? listLookup[task.listId!]
                                      : null;
                                  final showListName = selectedListId == null &&
                                      listObj != null &&
                                      !listObj.isInbox;
                                  final isSelected = selectedIds.contains(task.id);

                                  return TdRowSettleIn(
                                    delay: Duration(
                                      milliseconds: (i * 22).clamp(0, 160),
                                    ),
                                    child: _MinimalTaskRow(
                                      task: task,
                                      listName: showListName ? listObj.name : null,
                                      palette: palette,
                                      isSelected: isSelected,
                                      onTap: selectionMode
                                          ? () => toggleSelection(task)
                                          : () => _openTaskDetail(task),
                                      onLongPress: () => toggleSelection(task),
                                      onToggleComplete: () =>
                                          _handleToggleComplete(task),
                                      onTrash: () => _handleTrashTask(task),
                                    ),
                                  );
                                },
                              ),
                              if (i < group.tasks.length - 1)
                                Divider(
                                  height: 1,
                                  indent: 50,
                                  endIndent: 16,
                                  color: c.glassCardBorder,
                                ),
                            ],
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

