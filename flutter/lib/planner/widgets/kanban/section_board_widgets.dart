part of '../task_kanban_view.dart';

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

