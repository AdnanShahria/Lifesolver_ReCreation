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
import '../sheets/quick_add_task_sheet.dart';
import 'planner_library_primitives.dart';
import 'planner_ui_helpers.dart';

/// Intuitive Date-Wise & Sectioned Board view:
/// Shows one primary day column cleanly with a soft light-shaded preview of the
/// next day peeking on the right — swipe horizontally to glide day-by-day,
/// drag tasks between days to reschedule, or toggle to Kanban Sections when a
/// custom list defines sections.
class TaskKanbanView extends ConsumerStatefulWidget {
  const TaskKanbanView({
    super.key,
    required this.tasks,
  });

  final List<Task> tasks;

  static const String _unsectionedMenuSentinel = '__unsectioned__';

  @override
  ConsumerState<TaskKanbanView> createState() => _TaskKanbanViewState();
}

class _TaskKanbanViewState extends ConsumerState<TaskKanbanView> {
  static const int _dayHorizon = 10;

  bool _preferSections = false;
  late final PageController _pageController;
  int _activePage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.86);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  TaskList? _resolveTargetList(
    PlannerListsBundle? bundle,
    String? selectedListId,
    SmartView smartView,
  ) {
    if (bundle == null) return null;
    if (selectedListId != null) {
      for (final list in bundle.lists) {
        if (list.id == selectedListId) return list;
      }
      return null;
    }
    if (smartView == SmartView.inbox) {
      for (final list in bundle.lists) {
        if (list.isInbox || list.id == bundle.inboxId) return list;
      }
    }
    return null;
  }

  List<_DateBucket> _buildDateBuckets(List<Task> visibleTasks) {
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final todayIso = PlannerApiService.formatTodayIso(todayDate);

    final overdueTasks = <Task>[];
    final byDate = <String, List<Task>>{};
    final undatedTasks = <Task>[];
    final extraFutureDates = <String>{};

    final upcomingHorizonEndIso = PlannerApiService.formatTodayIso(
      todayDate.add(const Duration(days: _dayHorizon - 1)),
    );

    for (final task in visibleTasks) {
      final isDone = task.completed || task.status == TaskStatus.done;
      final raw = task.dueDate;
      if (raw == null || raw.isEmpty) {
        undatedTasks.add(task);
        continue;
      }
      final iso = raw.length >= 10 ? raw.substring(0, 10) : raw;
      if (!isDone && iso.compareTo(todayIso) < 0) {
        overdueTasks.add(task);
      } else {
        byDate.putIfAbsent(iso, () => []).add(task);
        if (iso.compareTo(upcomingHorizonEndIso) > 0) {
          extraFutureDates.add(iso);
        }
      }
    }

    final buckets = <_DateBucket>[];
    final c = FinanceColors.of(context);

    if (overdueTasks.isNotEmpty) {
      buckets.add(
        _DateBucket(
          key: 'overdue',
          title: 'Overdue',
          subtitle: 'Needs attention',
          targetDueDate: todayIso,
          accent: c.rose,
          isToday: false,
          tasks: overdueTasks,
        ),
      );
    }

    for (var offset = 0; offset < _dayHorizon; offset++) {
      final dt = todayDate.add(Duration(days: offset));
      final iso = PlannerApiService.formatTodayIso(dt);
      final title = switch (offset) {
        0 => 'Today',
        1 => 'Tomorrow',
        _ => DateFormat('EEEE').format(dt),
      };
      final subtitle = DateFormat('EEE, MMM d').format(dt);
      buckets.add(
        _DateBucket(
          key: iso,
          title: title,
          subtitle: subtitle,
          targetDueDate: iso,
          accent: offset == 0
              ? c.accent
              : offset == 1
                  ? c.sky
                  : c.emerald,
          isToday: offset == 0,
          tasks: byDate[iso] ?? const [],
        ),
      );
    }

    final sortedExtra = extraFutureDates.toList()..sort();
    for (final iso in sortedExtra) {
      final parsed = tryParseIsoDay(iso);
      buckets.add(
        _DateBucket(
          key: iso,
          title: parsed != null ? DateFormat('MMM d').format(parsed) : iso,
          subtitle: parsed != null ? DateFormat('EEEE, yyyy').format(parsed) : 'Scheduled',
          targetDueDate: iso,
          accent: c.amber,
          isToday: false,
          tasks: byDate[iso] ?? const [],
        ),
      );
    }

    buckets.add(
      _DateBucket(
        key: 'no_date',
        title: 'Anytime',
        subtitle: 'No due date set',
        targetDueDate: null,
        accent: c.textTertiary,
        isToday: false,
        tasks: undatedTasks,
      ),
    );

    return buckets;
  }

  Future<void> _toggleComplete(Task task) async {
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
      if (mounted) {
        showPlannerErrorSnackBar(context, err, fallback: 'Could not update task.');
      }
    }
  }

  Future<void> _rescheduleTaskToBucket(Task task, _DateBucket bucket) async {
    final currentIso =
        task.dueDate != null && task.dueDate!.length >= 10
            ? task.dueDate!.substring(0, 10)
            : null;
    if (currentIso == bucket.targetDueDate) return;

    HapticFeedback.selectionClick();
    try {
      await ref.read(tasksProvider.notifier).updateTask(
            task.id,
            bucket.targetDueDate != null
                ? UpdateTaskInput(dueDate: bucket.targetDueDate)
                : const UpdateTaskInput(clearDueDate: true),
          );
      if (!mounted) return;
      showPlannerInfoSnackBar(
        context,
        bucket.targetDueDate != null
            ? 'Moved to ${bucket.title}'
            : 'Cleared due date',
      );
    } catch (err) {
      if (mounted) {
        showPlannerErrorSnackBar(context, err, fallback: 'Could not move task.');
      }
    }
  }

  Future<void> _moveTaskToColumn(
    Task task,
    String? targetColumnId,
    int targetIndex,
  ) async {
    if (task.columnId == targetColumnId) return;
    try {
      await ref.read(tasksProvider.notifier).reorderTask(
            task.id,
            targetIndex,
            columnId: targetColumnId,
            clearColumn: targetColumnId == null,
          );
    } catch (err) {
      if (mounted) {
        showPlannerErrorSnackBar(
          context,
          err,
          fallback: 'Could not move task to section.',
        );
      }
    }
  }

  Future<void> _promptAddSection(TaskList list) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _SectionNameDialog(
        title: 'New section',
        hintText: 'Section name',
        confirmLabel: 'Add section',
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    try {
      await ref.read(plannerListsProvider.notifier).createColumn(list.id, name);
    } catch (err) {
      if (mounted) {
        showPlannerErrorSnackBar(context, err, fallback: 'Could not create section.');
      }
    }
  }

  Future<void> _promptRenameSection(TaskSection section) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _SectionNameDialog(
        title: 'Rename section',
        initialValue: section.name,
        hintText: 'Section name',
        confirmLabel: 'Save name',
      ),
    );
    if (name == null || name.isEmpty || name == section.name || !mounted) return;
    try {
      await ref.read(plannerListsProvider.notifier).renameColumn(section.id, name);
    } catch (err) {
      if (mounted) {
        showPlannerErrorSnackBar(context, err, fallback: 'Could not rename section.');
      }
    }
  }

  Future<void> _confirmDeleteSection(TaskSection section) async {
    final c = FinanceColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: c.bgSecondary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: c.glassCardBorder),
        ),
        title: Text(
          'Delete section',
          style: FinanceTypography.display(fontSize: 17, color: c.textPrimary),
        ),
        content: Text(
          'Delete "${section.name}"? Tasks in this section will move to Not Sectioned.',
          style: FinanceTypography.body(fontSize: 14, color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: c.rose,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete section'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await ref.read(plannerListsProvider.notifier).deleteColumn(section.id);
    } catch (err) {
      if (mounted) {
        showPlannerErrorSnackBar(context, err, fallback: 'Could not delete section.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final bundle = ref.watch(plannerListsProvider).valueOrNull;
    final selectedListId = ref.watch(selectedListIdProvider);
    final smartView = ref.watch(selectedSmartViewProvider);

    final targetList = _resolveTargetList(bundle, selectedListId, smartView);
    final hasSections = targetList != null && targetList.columns.isNotEmpty;
    final showSections = hasSections && _preferSections;

    final visibleTasks = widget.tasks
        .where((t) => !t.wontDo && t.status != TaskStatus.wontDo && t.status != TaskStatus.trashed)
        .toList();

    final buckets = _buildDateBuckets(visibleTasks);
    final safeActivePage = _activePage.clamp(0, buckets.isEmpty ? 0 : buckets.length - 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Day Pager Dots + Quick Jump / Section Switcher Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: showSections
                    ? Text(
                        '${targetList.name} Sections',
                        style: FinanceTypography.body(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: List.generate(buckets.length, (i) {
                            final bucket = buckets[i];
                            final active = i == safeActivePage;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: GestureDetector(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setState(() => _activePage = i);
                                  if (_pageController.hasClients) {
                                    _pageController.animateToPage(
                                      i,
                                      duration: const Duration(milliseconds: 280),
                                      curve: const Cubic(0.16, 1, 0.3, 1),
                                    );
                                  }
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? bucket.accent.withValues(alpha: 0.16)
                                        : c.bgSecondary,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: active
                                          ? bucket.accent.withValues(alpha: 0.55)
                                          : c.glassCardBorder,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        bucket.title,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: active
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                          color: active
                                              ? bucket.accent
                                              : c.textSecondary,
                                        ),
                                      ),
                                      if (bucket.tasks.isNotEmpty) ...[
                                        const SizedBox(width: 5),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 1,
                                          ),
                                          decoration: BoxDecoration(
                                            color: bucket.accent.withValues(alpha: 0.2),
                                            borderRadius: BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            '${bucket.tasks.length}',
                                            style: FinanceTypography.mono(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: bucket.accent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
              ),
              if (targetList != null) ...[
                const SizedBox(width: 8),
                TdPressable(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    if (!hasSections) {
                      _promptAddSection(targetList);
                    } else {
                      setState(() => _preferSections = !_preferSections);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: c.borderButton),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          showSections ? LucideIcons.calendar : LucideIcons.columns3,
                          size: 13,
                          color: c.accent,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          !hasSections
                              ? '+ Section'
                              : (showSections ? 'By Date' : 'Sections'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        Expanded(
          child: showSections
              ? _buildSectionBoard(targetList, visibleTasks)
              : PageView.builder(
                  controller: _pageController,
                  padEnds: false,
                  physics: const BouncingScrollPhysics(),
                  onPageChanged: (index) {
                    setState(() => _activePage = index);
                  },
                  itemCount: buckets.length,
                  itemBuilder: (context, index) {
                    final bucket = buckets[index];
                    final isFocused = index == safeActivePage;
                    return Padding(
                      padding: EdgeInsets.only(
                        left: index == 0 ? 14 : 6,
                        right: index == buckets.length - 1 ? 14 : 6,
                        bottom: 4,
                      ),
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 220),
                        opacity: isFocused ? 1.0 : 0.72,
                        child: _DateBoardColumnCard(
                          bucket: bucket,
                          allBuckets: buckets,
                          onAddTask: () => QuickAddTaskSheet.show(
                            context,
                            initialListId: targetList?.id,
                            initialDueDate: bucket.targetDueDate,
                          ),
                          onTaskTap: (task) {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => TaskDetailScreen(initialTask: task),
                              ),
                            );
                          },
                          onToggleComplete: _toggleComplete,
                          onAcceptTask: (task) =>
                              _rescheduleTaskToBucket(task, bucket),
                          onMoveTaskBucket: (task, target) =>
                              _rescheduleTaskToBucket(task, target),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildSectionBoard(TaskList targetList, List<Task> visibleTasks) {
    final columns = [...targetList.columns]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final knownColIds = columns.map((c) => c.id).toSet();

    final unsectionedTasks = visibleTasks
        .where((t) => t.columnId == null || !knownColIds.contains(t.columnId))
        .toList();

    final entries = <_KanbanColumnEntry>[
      _KanbanColumnEntry(
        section: null,
        title: 'Not Sectioned',
        tasks: unsectionedTasks,
      ),
      for (final col in columns)
        _KanbanColumnEntry(
          section: col,
          title: col.name,
          tasks: visibleTasks.where((t) => t.columnId == col.id).toList(),
        ),
    ];

    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
      itemCount: entries.length + 1,
      separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (context, index) {
        if (index == entries.length) {
          return _AddSectionColumnCard(
            onTap: () => _promptAddSection(targetList),
          );
        }
        final entry = entries[index];
        return _KanbanColumnCard(
          entry: entry,
          allColumns: columns,
          onAddTask: () => QuickAddTaskSheet.show(
            context,
            initialListId: targetList.id,
            initialColumnId: entry.section?.id,
          ),
          onTaskTap: (task) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TaskDetailScreen(initialTask: task),
              ),
            );
          },
          onToggleComplete: _toggleComplete,
          onAcceptTask: (task) =>
              _moveTaskToColumn(task, entry.section?.id, entry.tasks.length),
          onMoveTaskMenu: (task, menuValue) {
            final destColId =
                menuValue == TaskKanbanView._unsectionedMenuSentinel ? null : menuValue;
            final destLen = visibleTasks
                .where((t) => destColId == null
                    ? (t.columnId == null || !knownColIds.contains(t.columnId))
                    : t.columnId == destColId)
                .length;
            _moveTaskToColumn(task, destColId, destLen);
          },
          onRenameSection: entry.section != null
              ? () => _promptRenameSection(entry.section!)
              : null,
          onDeleteSection: entry.section != null
              ? () => _confirmDeleteSection(entry.section!)
              : null,
        );
      },
    );
  }
}

class _DateBucket {
  const _DateBucket({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.targetDueDate,
    required this.accent,
    required this.isToday,
    required this.tasks,
  });

  final String key;
  final String title;
  final String subtitle;
  final String? targetDueDate;
  final Color accent;
  final bool isToday;
  final List<Task> tasks;
}

class _DateBoardColumnCard extends StatelessWidget {
  const _DateBoardColumnCard({
    required this.bucket,
    required this.allBuckets,
    required this.onAddTask,
    required this.onTaskTap,
    required this.onToggleComplete,
    required this.onAcceptTask,
    required this.onMoveTaskBucket,
  });

  final _DateBucket bucket;
  final List<_DateBucket> allBuckets;
  final VoidCallback onAddTask;
  final ValueChanged<Task> onTaskTap;
  final ValueChanged<Task> onToggleComplete;
  final ValueChanged<Task> onAcceptTask;
  final void Function(Task task, _DateBucket target) onMoveTaskBucket;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return DragTarget<Task>(
      onWillAcceptWithDetails: (details) {
        final iso = details.data.dueDate != null && details.data.dueDate!.length >= 10
            ? details.data.dueDate!.substring(0, 10)
            : null;
        return iso != bucket.targetDueDate;
      },
      onAcceptWithDetails: (details) => onAcceptTask(details.data),
      builder: (context, candidateData, rejectedData) {
        final isHighlighted = candidateData.isNotEmpty;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                c.glassCardBg,
                bucket.accent.withValues(alpha: c.isDark ? 0.06 : 0.04),
              ],
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: isHighlighted
                  ? bucket.accent
                  : bucket.isToday
                      ? bucket.accent.withValues(alpha: 0.35)
                      : c.glassCardBorder,
              width: isHighlighted ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Day Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 10, 10),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: bucket.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bucket.title,
                            style: FinanceTypography.display(
                              fontSize: 15.5,
                              color: c.textPrimary,
                            ),
                          ),
                          Text(
                            bucket.subtitle,
                            style: FinanceTypography.body(
                              fontSize: 11.5,
                              color: c.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: bucket.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${bucket.tasks.length}',
                        style: FinanceTypography.mono(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: bucket.accent,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: onAddTask,
                      icon: Icon(LucideIcons.plus, size: 18, color: c.textPrimary),
                      tooltip: 'Add task for ${bucket.title}',
                      constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                    ),
                  ],
                ),
              ),
              Divider(color: c.glassCardBorder, height: 1),

              Expanded(
                child: bucket.tasks.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isHighlighted
                                    ? LucideIcons.arrowDownCircle
                                    : LucideIcons.calendarCheck2,
                                size: 28,
                                color: isHighlighted ? bucket.accent : c.textTertiary,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                isHighlighted
                                    ? 'Drop to move to ${bucket.title}'
                                    : 'Clear schedule for ${bucket.title}',
                                textAlign: TextAlign.center,
                                style: FinanceTypography.body(
                                  fontSize: 13.5,
                                  color: isHighlighted
                                      ? bucket.accent
                                      : c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: bucket.tasks.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final task = bucket.tasks[idx];
                          return TdRowSettleIn(
                            delay: Duration(milliseconds: (idx * 24).clamp(0, 140)),
                            child: _DateTaskDraggableCard(
                              task: task,
                              allBuckets: allBuckets,
                              currentBucketKey: bucket.key,
                              onTap: () => onTaskTap(task),
                              onToggleComplete: () => onToggleComplete(task),
                              onMoveSelected: (target) =>
                                  onMoveTaskBucket(task, target),
                            ),
                          );
                        },
                      ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: TdPressable(
                  onTap: onAddTask,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 42),
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.borderButton),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.plus, size: 15, color: bucket.accent),
                        const SizedBox(width: 6),
                        Text(
                          'Add task to ${bucket.title}',
                          style: FinanceTypography.body(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DateTaskDraggableCard extends StatelessWidget {
  const _DateTaskDraggableCard({
    required this.task,
    required this.allBuckets,
    required this.currentBucketKey,
    required this.onTap,
    required this.onToggleComplete,
    required this.onMoveSelected,
  });

  final Task task;
  final List<_DateBucket> allBuckets;
  final String currentBucketKey;
  final VoidCallback onTap;
  final VoidCallback onToggleComplete;
  final ValueChanged<_DateBucket> onMoveSelected;

  Widget _buildBody(BuildContext context, {bool isFeedback = false}) {
    final c = FinanceColors.of(context);
    final isDone = task.completed || task.status == TaskStatus.done;
    final doneSubtasks = task.subtasks.where((s) => s.completed).length;
    final totalSubtasks = task.subtasks.length;
    final prioColor = task.priority == PriorityLevel.none
        ? c.borderButtonHover
        : priorityColor(task.priority);

    return Material(
      color: c.bgSecondary,
      elevation: isFeedback ? 8 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: isFeedback ? c.accent : c.borderButton),
      ),
      child: InkWell(
        onTap: isFeedback ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BenchoTaskCheckbox(
                checked: isDone,
                squircle: true,
                priorityColor: prioColor,
                completedColor: c.emerald,
                onTap: isFeedback ? () {} : onToggleComplete,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: FinanceTypography.body(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: isDone ? c.textTertiary : c.textPrimary,
                        ).copyWith(
                          decoration: isDone
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                      ),
                      if (task.dueTime != null ||
                          totalSubtasks > 0 ||
                          task.tags.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (task.dueTime != null && task.dueTime!.isNotEmpty)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(LucideIcons.clock, size: 11, color: c.accent),
                                  const SizedBox(width: 3),
                                  Text(
                                    task.dueTime!,
                                    style: FinanceTypography.mono(
                                      fontSize: 11,
                                      color: c.accent,
                                    ),
                                  ),
                                ],
                              ),
                            if (totalSubtasks > 0)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    LucideIcons.checkSquare,
                                    size: 11,
                                    color: c.textTertiary,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    '$doneSubtasks/$totalSubtasks',
                                    style: FinanceTypography.mono(
                                      fontSize: 11,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                            ...task.tags.take(2).map(
                                  (tag) => Text(
                                    '#$tag',
                                    style: FinanceTypography.body(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: c.sky,
                                    ),
                                  ),
                                ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (!isFeedback)
                PopupMenuButton<String>(
                  tooltip: 'Move to day',
                  color: c.bgSecondary,
                  icon: Icon(
                    LucideIcons.calendarArrowUp,
                    size: 15,
                    color: c.textTertiary,
                  ),
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  onSelected: (key) {
                    final target = allBuckets.firstWhere(
                      (b) => b.key == key,
                      orElse: () => allBuckets.first,
                    );
                    onMoveSelected(target);
                  },
                  itemBuilder: (_) => allBuckets
                      .where((b) => b.key != currentBucketKey && b.key != 'overdue')
                      .take(6)
                      .map(
                        (b) => PopupMenuItem<String>(
                          value: b.key,
                          child: Text(
                            'Move to ${b.title} (${b.subtitle})',
                            style: FinanceTypography.body(color: c.textPrimary),
                          ),
                        ),
                      )
                      .toList(),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final card = _buildBody(context);
    return LongPressDraggable<Task>(
      data: task,
      feedback: SizedBox(width: 280, child: _buildBody(context, isFeedback: true)),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: card,
    );
  }
}

class _KanbanColumnEntry {
  const _KanbanColumnEntry({
    required this.section,
    required this.title,
    required this.tasks,
  });

  final TaskSection? section;
  final String title;
  final List<Task> tasks;
}

class _KanbanColumnCard extends StatelessWidget {
  const _KanbanColumnCard({
    required this.entry,
    required this.allColumns,
    required this.onAddTask,
    required this.onTaskTap,
    required this.onToggleComplete,
    required this.onAcceptTask,
    required this.onMoveTaskMenu,
    this.onRenameSection,
    this.onDeleteSection,
  });

  final _KanbanColumnEntry entry;
  final List<TaskSection> allColumns;
  final VoidCallback onAddTask;
  final ValueChanged<Task> onTaskTap;
  final ValueChanged<Task> onToggleComplete;
  final ValueChanged<Task> onAcceptTask;
  final void Function(Task task, String menuValue) onMoveTaskMenu;
  final VoidCallback? onRenameSection;
  final VoidCallback? onDeleteSection;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);

    return DragTarget<Task>(
      onWillAcceptWithDetails: (details) =>
          details.data.columnId != entry.section?.id,
      onAcceptWithDetails: (details) => onAcceptTask(details.data),
      builder: (context, candidateData, rejectedData) {
        final isHighlighted = candidateData.isNotEmpty;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 296,
          decoration: BoxDecoration(
            color: c.glassCardBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isHighlighted ? c.accent : c.glassCardBorder,
              width: isHighlighted ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 4, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FinanceTypography.display(
                          fontSize: 15,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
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
                        '${entry.tasks.length}',
                        style: FinanceTypography.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: onAddTask,
                      icon: Icon(LucideIcons.plus, size: 18, color: c.textSecondary),
                      tooltip: 'Add task to ${entry.title}',
                      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                    ),
                    if (entry.section != null)
                      PopupMenuButton<String>(
                        tooltip: 'Section options',
                        color: c.bgSecondary,
                        icon: Icon(
                          LucideIcons.moreVertical,
                          size: 16,
                          color: c.textSecondary,
                        ),
                        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                        onSelected: (action) {
                          if (action == 'rename') {
                            onRenameSection?.call();
                          } else if (action == 'delete') {
                            onDeleteSection?.call();
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem<String>(
                            value: 'rename',
                            child: Text(
                              'Rename section',
                              style: FinanceTypography.body(color: c.textPrimary),
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete',
                            child: Text(
                              'Delete section',
                              style: FinanceTypography.body(color: c.rose),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              Divider(color: c.glassCardBorder, height: 1),
              Expanded(
                child: entry.tasks.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            isHighlighted
                                ? 'Drop task here'
                                : 'No tasks in ${entry.title}',
                            textAlign: TextAlign.center,
                            style: FinanceTypography.body(
                              fontSize: 14,
                              color: isHighlighted ? c.accent : c.textTertiary,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(10),
                        itemCount: entry.tasks.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final task = entry.tasks[idx];
                          return _DraggableKanbanCard(
                            task: task,
                            allColumns: allColumns,
                            currentColumnId: entry.section?.id,
                            onTap: () => onTaskTap(task),
                            onToggleComplete: () => onToggleComplete(task),
                            onMoveSelected: (menuVal) =>
                                onMoveTaskMenu(task, menuVal),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                child: TdPressable(
                  onTap: onAddTask,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 42),
                    decoration: BoxDecoration(
                      color: c.bgSecondary,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: c.borderButton),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.plus, size: 16, color: c.textSecondary),
                        const SizedBox(width: 6),
                        Text(
                          'Add task',
                          style: FinanceTypography.body(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DraggableKanbanCard extends StatelessWidget {
  const _DraggableKanbanCard({
    required this.task,
    required this.allColumns,
    required this.currentColumnId,
    required this.onTap,
    required this.onToggleComplete,
    required this.onMoveSelected,
  });

  final Task task;
  final List<TaskSection> allColumns;
  final String? currentColumnId;
  final VoidCallback onTap;
  final VoidCallback onToggleComplete;
  final ValueChanged<String> onMoveSelected;

  Widget _buildCardBody(BuildContext context, {bool isFeedback = false}) {
    final c = FinanceColors.of(context);
    final isDone = task.completed || task.status == TaskStatus.done;
    final dateText = formatDueDateDisplay(task.dueDate, dueTime: task.dueTime);

    return Material(
      color: c.bgSecondary,
      elevation: isFeedback ? 6 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: isFeedback ? c.accent : c.borderButton),
      ),
      child: InkWell(
        onTap: isFeedback ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BenchoTaskCheckbox(
                checked: isDone,
                squircle: true,
                priorityColor: task.priority == PriorityLevel.none
                    ? c.borderButtonHover
                    : priorityColor(task.priority),
                completedColor: c.emerald,
                onTap: isFeedback ? () {} : onToggleComplete,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: FinanceTypography.body(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: isDone ? c.textTertiary : c.textPrimary,
                        ).copyWith(
                          decoration:
                              isDone ? TextDecoration.lineThrough : TextDecoration.none,
                        ),
                      ),
                      if (dateText.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          dateText,
                          style: FinanceTypography.mono(
                            fontSize: 11.5,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (!isFeedback && allColumns.isNotEmpty)
                PopupMenuButton<String>(
                  tooltip: 'Move to section',
                  color: c.bgSecondary,
                  icon: Icon(
                    LucideIcons.moreVertical,
                    size: 16,
                    color: c.textTertiary,
                  ),
                  constraints: const BoxConstraints(minWidth: 38, minHeight: 38),
                  onSelected: onMoveSelected,
                  itemBuilder: (_) => [
                    if (currentColumnId != null)
                      PopupMenuItem<String>(
                        value: TaskKanbanView._unsectionedMenuSentinel,
                        child: Text(
                          'Move to Not Sectioned',
                          style: FinanceTypography.body(color: c.textPrimary),
                        ),
                      ),
                    ...allColumns
                        .where((col) => col.id != currentColumnId)
                        .map(
                          (col) => PopupMenuItem<String>(
                            value: col.id,
                            child: Text(
                              'Move to ${col.name}',
                              style: FinanceTypography.body(color: c.textPrimary),
                            ),
                          ),
                        ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final card = _buildCardBody(context);
    return LongPressDraggable<Task>(
      data: task,
      feedback: SizedBox(width: 274, child: _buildCardBody(context, isFeedback: true)),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: card,
    );
  }
}

class _AddSectionColumnCard extends StatelessWidget {
  const _AddSectionColumnCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Align(
      alignment: Alignment.topCenter,
      child: TdPressable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: 240,
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: c.glassCardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.glassCardBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.plus, size: 18, color: c.accent),
              const SizedBox(width: 8),
              Text(
                'Add Section',
                style: FinanceTypography.body(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionNameDialog extends StatefulWidget {
  const _SectionNameDialog({
    required this.title,
    required this.hintText,
    required this.confirmLabel,
    this.initialValue = '',
  });

  final String title;
  final String hintText;
  final String confirmLabel;
  final String initialValue;

  @override
  State<_SectionNameDialog> createState() => _SectionNameDialogState();
}

class _SectionNameDialogState extends State<_SectionNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return AlertDialog(
      backgroundColor: c.bgSecondary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.glassCardBorder),
      ),
      title: Text(
        widget.title,
        style: FinanceTypography.display(fontSize: 17, color: c.textPrimary),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: (val) => Navigator.of(context).pop(val.trim()),
        style: FinanceTypography.body(fontSize: 15, color: c.textPrimary),
        decoration: InputDecoration(
          hintText: widget.hintText,
          hintStyle: TextStyle(color: c.textTertiary),
          filled: true,
          fillColor: c.bgPrimary,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: c.borderButton),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: c.borderButton),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: c.accent),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          style: FilledButton.styleFrom(
            backgroundColor: c.accent,
            foregroundColor: Colors.white,
          ),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
