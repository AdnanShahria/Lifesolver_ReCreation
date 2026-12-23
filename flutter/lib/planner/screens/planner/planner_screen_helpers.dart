part of '../planner_screen.dart';

class _InlinePlannerSearchPanel extends StatelessWidget {
  const _InlinePlannerSearchPanel({
    required this.query,
    required this.tasks,
    required this.lists,
    required this.onSelectTask,
    required this.onSelectList,
  });

  final String query;
  final List<Task> tasks;
  final List<TaskList> lists;
  final ValueChanged<Task> onSelectTask;
  final ValueChanged<TaskList> onSelectList;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final q = query.trim().toLowerCase();

    final matchingLists = q.isEmpty
        ? lists.take(4).toList()
        : lists.where((l) => l.name.toLowerCase().contains(q)).take(4).toList();

    final matchingTasks = (q.isEmpty
            ? tasks
            : tasks.where((t) {
                return t.title.toLowerCase().contains(q) ||
                    t.notes.toLowerCase().contains(q) ||
                    t.tags.any((tag) => tag.toLowerCase().contains(q));
              }))
        .take(6)
        .toList();

    return TdPopoverReveal(
      alignment: Alignment.bottomCenter,
      translateY: 12,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 330),
        child: FinanceGlassCard(
          borderRadius: 20,
          padding: const EdgeInsets.all(14),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(LucideIcons.search, size: 14, color: c.accent),
                    const SizedBox(width: 6),
                    Text(
                      q.isEmpty ? 'Quick Jump & Recent' : 'Search Results',
                      style: FinanceTypography.body(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: c.textTertiary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${matchingTasks.length} tasks',
                      style: FinanceTypography.mono(
                        fontSize: 11,
                        color: c.textTertiary,
                      ),
                    ),
                  ],
                ),
                if (matchingLists.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: matchingLists.map((list) {
                      final color = parseHexColor(list.color);
                      return TdPressable(
                        onTap: () => onSelectList(list),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: c.bgSecondary,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: c.borderButton),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                list.name,
                                style: FinanceTypography.body(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 10),
                if (matchingTasks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Center(
                      child: Text(
                        q.isEmpty
                            ? 'Type to filter tasks, notes, tags, or lists'
                            : 'No matching tasks for "$query"',
                        style: FinanceTypography.body(
                          fontSize: 13,
                          color: c.textSecondary,
                        ),
                      ),
                    ),
                  )
                else
                  ...matchingTasks.map((task) {
                    final prioColor = priorityColor(task.priority);
                    final due = formatDueDateDisplay(
                      task.dueDate,
                      dueTime: task.dueTime,
                    );
                    return TdPressable(
                      onTap: () => onSelectTask(task),
                      borderRadius: BorderRadius.circular(10),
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
                                color: prioColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                task.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FinanceTypography.body(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                            if (due.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Text(
                                due,
                                style: FinanceTypography.mono(
                                  fontSize: 11,
                                  color: c.textTertiary,
                                ),
                              ),
                            ],
                            const SizedBox(width: 4),
                            Icon(
                              LucideIcons.chevronRight,
                              size: 14,
                              color: c.textTertiary,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlannerErrorView extends StatelessWidget {
  const _PlannerErrorView({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: FinanceGlassCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.alertCircle, size: 30, color: c.rose),
              const SizedBox(height: 12),
              Text(
                'Could not load tasks',
                style: FinanceTypography.display(fontSize: 16, color: c.textPrimary),
              ),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: FinanceTypography.body(fontSize: 12.5, color: c.textSecondary),
              ),
              const SizedBox(height: 16),
              BoardButton(
                variant: 'primary',
                leadingIcon: LucideIcons.rotateCcw,
                label: 'Retry',
                onPressed: onRetry,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

