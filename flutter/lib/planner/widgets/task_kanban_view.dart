import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/planner_enums.dart';
import '../models/task.dart';
import '../models/task_list.dart';
import '../providers/planner_providers.dart';
import '../screens/task_detail_screen.dart';
import '../sheets/quick_add_task_sheet.dart';
import 'planner_ui_helpers.dart';

/// Sectioned horizontal Kanban board with drag-and-drop and accessible move menus.
class TaskKanbanView extends ConsumerWidget {
  const TaskKanbanView({
    super.key,
    required this.tasks,
  });

  final List<Task> tasks;

  static const String _unsectionedMenuSentinel = '__unsectioned__';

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

  Future<void> _moveTaskToColumn(
    BuildContext context,
    WidgetRef ref,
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
      if (context.mounted) {
        showPlannerErrorSnackBar(
          context,
          err,
          fallback: 'Could not move task.',
        );
      }
    }
  }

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

  Future<void> _promptAddSection(
    BuildContext context,
    WidgetRef ref,
    TaskList list,
  ) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _SectionNameDialog(
        title: 'New section',
        hintText: 'Section name',
        confirmLabel: 'Add section',
      ),
    );

    if (name == null || name.isEmpty || !context.mounted) return;
    try {
      await ref.read(plannerListsProvider.notifier).createColumn(list.id, name);
    } catch (err) {
      if (context.mounted) {
        showPlannerErrorSnackBar(
          context,
          err,
          fallback: 'Could not create section.',
        );
      }
    }
  }

  Future<void> _promptRenameSection(
    BuildContext context,
    WidgetRef ref,
    TaskSection section,
  ) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _SectionNameDialog(
        title: 'Rename section',
        initialValue: section.name,
        hintText: 'Section name',
        confirmLabel: 'Save name',
      ),
    );

    if (name == null ||
        name.isEmpty ||
        name == section.name ||
        !context.mounted) {
      return;
    }
    try {
      await ref
          .read(plannerListsProvider.notifier)
          .renameColumn(section.id, name);
    } catch (err) {
      if (context.mounted) {
        showPlannerErrorSnackBar(
          context,
          err,
          fallback: 'Could not rename section.',
        );
      }
    }
  }

  Future<void> _confirmDeleteSection(
    BuildContext context,
    WidgetRef ref,
    TaskSection section,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: CyberNoirTheme.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: CyberNoirTheme.borderSubtle),
        ),
        title: const Text(
          'Delete section',
          style: TextStyle(color: CyberNoirTheme.textPrimary),
        ),
        content: Text(
          'Delete "${section.name}"? Tasks in this section will move to Not Sectioned.',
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
            child: const Text('Delete section'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(plannerListsProvider.notifier).deleteColumn(section.id);
    } catch (err) {
      if (context.mounted) {
        showPlannerErrorSnackBar(
          context,
          err,
          fallback: 'Could not delete section.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedListId = ref.watch(selectedListIdProvider);
    final smartView = ref.watch(selectedSmartViewProvider);
    final bundle = ref.watch(plannerListsProvider).valueOrNull;

    final targetList = _resolveTargetList(bundle, selectedListId, smartView);
    final columns = [...(targetList?.columns ?? const <TaskSection>[])]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final knownColIds = {for (final col in columns) col.id};

    final visibleTasks = tasks
        .where((t) => t.status != TaskStatus.trashed)
        .toList()
      ..sort((a, b) {
        final aDone = a.completed || a.status == TaskStatus.done ? 1 : 0;
        final bDone = b.completed || b.status == TaskStatus.done ? 1 : 0;
        if (aDone != bDone) return aDone.compareTo(bDone);
        return a.orderIndex.compareTo(b.orderIndex);
      });

    final unsectionedTasks = visibleTasks
        .where((t) => t.columnId == null || !knownColIds.contains(t.columnId))
        .toList();

    final columnEntries = <_KanbanColumnEntry>[
      _KanbanColumnEntry(
        section: null,
        title: 'Not Sectioned',
        tasks: unsectionedTasks,
      ),
      ...columns.map(
        (col) => _KanbanColumnEntry(
          section: col,
          title: col.name,
          tasks: visibleTasks.where((t) => t.columnId == col.id).toList(),
        ),
      ),
    ];

    final itemCount = columnEntries.length + (targetList != null ? 1 : 0);

    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      itemCount: itemCount,
      separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (context, index) {
        if (targetList != null && index == columnEntries.length) {
          return _AddSectionColumnCard(
            onTap: () => _promptAddSection(context, ref, targetList),
          );
        }

        final entry = columnEntries[index];
        return _KanbanColumnCard(
          entry: entry,
          allColumns: columns,
          targetListId: targetList?.id,
          onAddTask: () => QuickAddTaskSheet.show(
            context,
            initialListId: targetList?.id,
            initialColumnId: entry.section?.id,
          ),
          onTaskTap: (task) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => TaskDetailScreen(initialTask: task),
              ),
            );
          },
          onToggleComplete: (task) => _toggleComplete(context, ref, task),
          onAcceptTask: (task) => _moveTaskToColumn(
            context,
            ref,
            task,
            entry.section?.id,
            entry.tasks.length,
          ),
          onMoveTaskMenu: (task, menuValue) {
            final destColId =
                menuValue == _unsectionedMenuSentinel ? null : menuValue;
            final destLen = visibleTasks
                .where((t) =>
                    destColId == null
                        ? (t.columnId == null ||
                            !knownColIds.contains(t.columnId))
                        : t.columnId == destColId)
                .length;
            _moveTaskToColumn(context, ref, task, destColId, destLen);
          },
          onRenameSection: entry.section != null
              ? () => _promptRenameSection(context, ref, entry.section!)
              : null,
          onDeleteSection: entry.section != null
              ? () => _confirmDeleteSection(context, ref, entry.section!)
              : null,
        );
      },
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
    required this.targetListId,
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
  final String? targetListId;
  final VoidCallback onAddTask;
  final ValueChanged<Task> onTaskTap;
  final ValueChanged<Task> onToggleComplete;
  final ValueChanged<Task> onAcceptTask;
  final void Function(Task task, String menuValue) onMoveTaskMenu;
  final VoidCallback? onRenameSection;
  final VoidCallback? onDeleteSection;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    return DragTarget<Task>(
      onWillAcceptWithDetails: (details) =>
          details.data.columnId != entry.section?.id,
      onAcceptWithDetails: (details) => onAcceptTask(details.data),
      builder: (context, candidateData, rejectedData) {
        final isHighlighted = candidateData.isNotEmpty;

        return AnimatedContainer(
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 150),
          width: 296,
          decoration: BoxDecoration(
            color: CyberNoirTheme.surfaceCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isHighlighted
                  ? CyberNoirTheme.primaryViolet
                  : CyberNoirTheme.borderSubtle,
              width: isHighlighted ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Column Header
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 4, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: CyberNoirTheme.textPrimary,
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
                        color: CyberNoirTheme.surfaceCardElevated,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: CyberNoirTheme.borderSubtle),
                      ),
                      child: Text(
                        '${entry.tasks.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                          color: CyberNoirTheme.textSecondary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: onAddTask,
                      icon: const Icon(
                        LucideIcons.plus,
                        size: 18,
                        color: CyberNoirTheme.textSecondary,
                      ),
                      tooltip: 'Add task to ${entry.title}',
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                    ),
                    if (entry.section != null)
                      PopupMenuButton<String>(
                        tooltip: 'Section options',
                        color: CyberNoirTheme.surfaceCardElevated,
                        icon: const Icon(
                          LucideIcons.moreVertical,
                          size: 16,
                          color: CyberNoirTheme.textSecondary,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
                        onSelected: (action) {
                          if (action == 'rename') {
                            onRenameSection?.call();
                          } else if (action == 'delete') {
                            onDeleteSection?.call();
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem<String>(
                            value: 'rename',
                            child: Text(
                              'Rename section',
                              style: TextStyle(
                                color: CyberNoirTheme.textPrimary,
                              ),
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete',
                            child: Text(
                              'Delete section',
                              style: TextStyle(color: CyberNoirTheme.roseRed),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const Divider(color: CyberNoirTheme.borderSubtle, height: 1),

              // Tasks List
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
                            style: TextStyle(
                              fontSize: 14,
                              color: isHighlighted
                                  ? CyberNoirTheme.primaryViolet
                                  : CyberNoirTheme.textMuted,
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

              // Bottom Add Task Trigger
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                child: InkWell(
                  onTap: onAddTask,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: CyberNoirTheme.surfaceCardElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: CyberNoirTheme.borderSubtle),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          LucideIcons.plus,
                          size: 16,
                          color: CyberNoirTheme.textSecondary,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Add task',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: CyberNoirTheme.textSecondary,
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
    final isDone = task.completed || task.status == TaskStatus.done;
    final isWontDo = task.wontDo || task.status == TaskStatus.wontDo;
    final overdue = isTaskOverdue(task);
    final dateText = formatDueDateDisplay(task.dueDate, dueTime: task.dueTime);
    final doneSubtasks = task.subtasks.where((s) => s.completed).length;
    final totalSubtasks = task.subtasks.length;

    return Material(
      color: CyberNoirTheme.surfaceCardElevated,
      elevation: isFeedback ? 6 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isFeedback
              ? CyberNoirTheme.primaryViolet
              : CyberNoirTheme.borderSubtle,
        ),
      ),
      child: InkWell(
        onTap: isFeedback ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircularTaskCheckbox(
                checked: isDone,
                wontDo: isWontDo,
                priority: task.priority,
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
                        style: TextStyle(
                          fontSize: 14,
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
                      if (dateText.isNotEmpty || totalSubtasks > 0) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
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
                                        : CyberNoirTheme.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    dateText,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: overdue
                                          ? CyberNoirTheme.roseRed
                                          : CyberNoirTheme.textSecondary,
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
                                    color: CyberNoirTheme.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$doneSubtasks/$totalSubtasks',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: CyberNoirTheme.textSecondary,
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
              if (!isFeedback && allColumns.isNotEmpty)
                PopupMenuButton<String>(
                  tooltip: 'Move to section',
                  color: CyberNoirTheme.surfaceCard,
                  icon: const Icon(
                    LucideIcons.moreVertical,
                    size: 16,
                    color: CyberNoirTheme.textMuted,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                  onSelected: onMoveSelected,
                  itemBuilder: (_) {
                    return [
                      if (currentColumnId != null)
                        const PopupMenuItem<String>(
                          value: TaskKanbanView._unsectionedMenuSentinel,
                          child: Text(
                            'Move to Not Sectioned',
                            style: TextStyle(color: CyberNoirTheme.textPrimary),
                          ),
                        ),
                      ...allColumns
                          .where((col) => col.id != currentColumnId)
                          .map(
                            (col) => PopupMenuItem<String>(
                              value: col.id,
                              child: Text(
                                'Move to ${col.name}',
                                style: const TextStyle(
                                  color: CyberNoirTheme.textPrimary,
                                ),
                              ),
                            ),
                          ),
                    ];
                  },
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
      feedback: SizedBox(
        width: 274,
        child: _buildCardBody(context, isFeedback: true),
      ),
      childWhenDragging: Opacity(
        opacity: 0.35,
        child: card,
      ),
      child: card,
    );
  }
}

class _AddSectionColumnCard extends StatelessWidget {
  const _AddSectionColumnCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 240,
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: CyberNoirTheme.surfaceCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: CyberNoirTheme.borderSubtle),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                LucideIcons.plus,
                size: 18,
                color: CyberNoirTheme.primaryViolet,
              ),
              SizedBox(width: 8),
              Text(
                'Add Section',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: CyberNoirTheme.textPrimary,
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
    return AlertDialog(
      backgroundColor: CyberNoirTheme.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: CyberNoirTheme.borderSubtle),
      ),
      title: Text(
        widget.title,
        style: const TextStyle(color: CyberNoirTheme.textPrimary),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: (val) => Navigator.of(context).pop(val.trim()),
        style: const TextStyle(
          fontSize: 15,
          color: CyberNoirTheme.textPrimary,
        ),
        decoration: InputDecoration(
          hintText: widget.hintText,
          hintStyle: const TextStyle(color: CyberNoirTheme.textMuted),
          filled: true,
          fillColor: CyberNoirTheme.surfaceCardElevated,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: CyberNoirTheme.borderSubtle),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          style: FilledButton.styleFrom(
            backgroundColor: CyberNoirTheme.primaryViolet,
            foregroundColor: CyberNoirTheme.textPrimary,
          ),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
