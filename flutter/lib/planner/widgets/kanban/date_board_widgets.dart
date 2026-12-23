part of '../task_kanban_view.dart';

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

