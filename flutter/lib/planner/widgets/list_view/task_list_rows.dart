part of '../task_list_view.dart';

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

class _MinimalTaskRow extends StatelessWidget {
  const _MinimalTaskRow({
    required this.task,
    required this.palette,
    required this.onTap,
    required this.onLongPress,
    required this.onToggleComplete,
    required this.onTrash,
    this.listName,
    this.isSelected = false,
  });

  final Task task;
  final String? listName;
  final PlannerPalette palette;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onToggleComplete;
  final VoidCallback onTrash;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final isDone = task.completed || task.status == TaskStatus.done;
    final isWontDo = task.wontDo || task.status == TaskStatus.wontDo;
    final overdue = isTaskOverdue(task);
    final totalSubtasks = task.subtasks.length;
    final doneSubtasks = task.subtasks.where((s) => s.completed).length;
    final isNote = task.kind.toUpperCase() == 'NOTE';
    final hasImage = task.notes.contains('![') && task.notes.contains('](');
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
        color: c.emerald.withValues(alpha: 0.16),
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            Icon(LucideIcons.check, size: 18, color: c.emerald),
            const SizedBox(width: 8),
            Text(
              isDone ? 'Reopen' : 'Complete',
              style: FinanceTypography.body(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.emerald,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        color: c.rose.withValues(alpha: 0.16),
        alignment: Alignment.centerRight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Trash',
              style: FinanceTypography.body(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: c.rose,
              ),
            ),
            const SizedBox(width: 8),
            Icon(LucideIcons.trash2, size: 18, color: c.rose),
          ],
        ),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 50),
          color: isSelected
              ? c.accent.withValues(alpha: c.isDark ? 0.14 : 0.08)
              : Colors.transparent,
          padding: const EdgeInsets.fromLTRB(6, 7, 16, 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              BenchoTaskCheckbox(
                checked: isDone,
                wontDo: isWontDo,
                squircle: true,
                priorityColor: task.priority == PriorityLevel.none
                    ? c.borderButtonHover
                    : priorityColor(task.priority),
                completedColor: c.emerald,
                semanticLabel: isDone ? 'Mark incomplete' : 'Mark complete',
                onTap: onToggleComplete,
              ),
              const SizedBox(width: 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: FinanceTypography.body(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                        color: (isDone || isWontDo)
                            ? c.textTertiary
                            : c.textPrimary,
                      ).copyWith(
                        decoration: (isDone || isWontDo)
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                      ),
                    ),
                    if (totalSubtasks > 0 ||
                        isNote ||
                        hasImage ||
                        listName != null ||
                        task.tags.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (isNote)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: c.accentSoft,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                'Note',
                                style: FinanceTypography.body(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.accent,
                                ),
                              ),
                            ),
                          if (hasImage)
                            Icon(
                              LucideIcons.image,
                              size: 12,
                              color: c.textTertiary,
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
                                    fontSize: 11.5,
                                    color: c.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                          if (listName != null)
                            Text(
                              listName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FinanceTypography.body(
                                fontSize: 11.5,
                                color: c.textSecondary,
                              ),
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
              if (dateText.isNotEmpty) ...[
                const SizedBox(width: 10),
                Text(
                  dateText,
                  style: FinanceTypography.mono(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isDone
                        ? c.textTertiary
                        : overdue
                            ? c.rose
                            : c.accent,
                  ),
                ),
              ],
              if (isSelected) ...[
                const SizedBox(width: 8),
                Icon(LucideIcons.checkCircle2, size: 17, color: c.accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TrashTaskTile extends StatelessWidget {
  const _TrashTaskTile({
    required this.task,
    required this.palette,
    required this.onTap,
    required this.onRestore,
    required this.onDeleteForever,
  });

  final Task task;
  final PlannerPalette palette;
  final VoidCallback onTap;
  final VoidCallback onRestore;
  final VoidCallback onDeleteForever;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final dateText = formatDueDateDisplay(task.dueDate, dueTime: task.dueTime);

    return FinanceGlassCard(
      borderRadius: 16,
      padding: EdgeInsets.zero,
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
                      style: FinanceTypography.body(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                    if (dateText.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        dateText,
                        style: FinanceTypography.mono(
                          fontSize: 12,
                          color: c.textTertiary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onRestore,
                icon: Icon(
                  LucideIcons.rotateCcw,
                  size: 18,
                  color: c.emerald,
                ),
                tooltip: 'Restore task',
                constraints: const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
              ),
              IconButton(
                onPressed: onDeleteForever,
                icon: Icon(
                  LucideIcons.trash2,
                  size: 18,
                  color: c.rose,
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

class _EmptyTasksView extends StatelessWidget {
  const _EmptyTasksView({
    required this.isTrashView,
    required this.smartView,
    required this.selectedListId,
    required this.selectedDate,
    required this.searchQuery,
    required this.bottomClearance,
    this.onQuickAdd,
  });

  final bool isTrashView;
  final SmartView smartView;
  final String? selectedListId;
  final String? selectedDate;
  final String searchQuery;
  final double bottomClearance;
  final VoidCallback? onQuickAdd;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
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
    } else if (selectedDate != null) {
      icon = LucideIcons.calendar;
      title = 'Nothing scheduled';
      subtitle = 'Tap + to add a task for this day.';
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
          padding: EdgeInsets.only(bottom: bottomClearance),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - bottomClearance).clamp(180.0, 9999.0),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: FinanceGlassCard(
                  borderRadius: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: c.glassCardBorder),
                        ),
                        child: Icon(
                          icon,
                          size: 24,
                          color: c.accent,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: FinanceTypography.display(
                          fontSize: 17,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: FinanceTypography.body(
                          fontSize: 13.5,
                          color: c.textSecondary,
                        ),
                      ),
                      if (canAdd) ...[
                        const SizedBox(height: 20),
                        BoardButton(
                          variant: 'primary',
                          leadingIcon: LucideIcons.plus,
                          label: 'New task',
                          onPressed: onQuickAdd,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

