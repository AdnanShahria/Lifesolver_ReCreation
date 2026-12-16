import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/planner_enums.dart';
import '../models/subtask.dart';
import '../models/task.dart';
import '../models/task_list.dart';
import '../providers/planner_providers.dart';
import '../services/planner_api_service.dart';
import '../widgets/planner_ui_helpers.dart';

/// Full-screen editor and subtask manager for a single Planner [Task].
class TaskDetailScreen extends ConsumerStatefulWidget {
  const TaskDetailScreen({super.key, required this.initialTask});

  final Task initialTask;

  @override
  ConsumerState<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends ConsumerState<TaskDetailScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  final _subtaskController = TextEditingController();

  late Task _fallbackTask;
  late String _lastSavedTitle;
  late String _lastSavedNotes;
  bool _isSavingText = false;
  bool _isAddingSubtask = false;
  bool _isBusyAction = false;

  @override
  void initState() {
    super.initState();
    _fallbackTask = widget.initialTask;
    _lastSavedTitle = widget.initialTask.title;
    _lastSavedNotes = widget.initialTask.notes;
    _titleController = TextEditingController(text: widget.initialTask.title)
      ..addListener(_onTextChanged);
    _notesController = TextEditingController(text: widget.initialTask.notes)
      ..addListener(_onTextChanged);
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _titleController
      ..removeListener(_onTextChanged)
      ..dispose();
    _notesController
      ..removeListener(_onTextChanged)
      ..dispose();
    _subtaskController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedText {
    return _titleController.text.trim() != _lastSavedTitle.trim() ||
        _notesController.text != _lastSavedNotes;
  }

  Task _resolveLiveTask(List<Task>? tasks) {
    if (tasks != null) {
      for (final task in tasks) {
        if (task.id == widget.initialTask.id) {
          _fallbackTask = task;
          return task;
        }
      }
    }
    return _fallbackTask;
  }

  Future<void> _saveTextChanges(Task task) async {
    final trimmedTitle = _titleController.text.trim();
    if (trimmedTitle.isEmpty) {
      showPlannerErrorSnackBar(
        context,
        Exception(),
        fallback: 'Task title cannot be empty.',
      );
      return;
    }
    if (_isSavingText) return;

    setState(() => _isSavingText = true);
    try {
      final updated = await ref.read(tasksProvider.notifier).updateTask(
            task.id,
            UpdateTaskInput(
              title: trimmedTitle,
              notes: _notesController.text,
            ),
          );
      if (!mounted) return;
      setState(() {
        _fallbackTask = updated;
        _lastSavedTitle = updated.title;
        _lastSavedNotes = updated.notes;
        _isSavingText = false;
      });
      showPlannerInfoSnackBar(context, 'Changes saved');
    } catch (err) {
      if (!mounted) return;
      setState(() => _isSavingText = false);
      showPlannerErrorSnackBar(context, err, fallback: 'Could not save changes.');
    }
  }

  Future<void> _updateTaskField(Task task, UpdateTaskInput input) async {
    try {
      final updated =
          await ref.read(tasksProvider.notifier).updateTask(task.id, input);
      if (!mounted) return;
      setState(() => _fallbackTask = updated);
    } catch (err) {
      if (!mounted) return;
      showPlannerErrorSnackBar(context, err, fallback: 'Could not update task.');
    }
  }

  Future<void> _toggleComplete(Task task) async {
    try {
      await ref.read(tasksProvider.notifier).toggleComplete(task);
    } catch (err) {
      if (!mounted) return;
      showPlannerErrorSnackBar(context, err, fallback: 'Could not update status.');
    }
  }

  Future<void> _toggleWontDo(Task task, bool value) async {
    try {
      await ref.read(tasksProvider.notifier).setWontDo(task, value);
    } catch (err) {
      if (!mounted) return;
      showPlannerErrorSnackBar(context, err, fallback: 'Could not update status.');
    }
  }

  Future<void> _pickDueDate(Task task) async {
    final now = DateTime.now();
    final initial = tryParseIsoDay(task.dueDate) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 10),
      builder: (context, child) => Theme(
        data: CyberNoirTheme.darkTheme,
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    await _updateTaskField(
      task,
      UpdateTaskInput(dueDate: PlannerApiService.formatTodayIso(picked)),
    );
  }

  Future<void> _pickDueTime(Task task) async {
    TimeOfDay initial = const TimeOfDay(hour: 9, minute: 0);
    if (task.dueTime != null && task.dueTime!.contains(':')) {
      final parts = task.dueTime!.split(':');
      final h = int.tryParse(parts[0]);
      final m = parts.length > 1 ? int.tryParse(parts[1]) : null;
      if (h != null && m != null) {
        initial = TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
      }
    }

    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) => Theme(
        data: CyberNoirTheme.darkTheme,
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    await _updateTaskField(
      task,
      UpdateTaskInput(dueTime: '$hh:$mm'),
    );
  }

  Future<void> _pickList(Task task, PlannerListsBundle? bundle) async {
    final lists = bundle?.lists ?? const <TaskList>[];
    final inboxId = bundle?.inboxId;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: CyberNoirTheme.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final isInbox = task.listId == null ||
            task.listId == inboxId ||
            task.listId == 'inbox';
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Text(
                    'Move to list',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: CyberNoirTheme.textPrimary,
                    ),
                  ),
                ),
                ListTile(
                  minTileHeight: 48,
                  leading: const Icon(
                    LucideIcons.inbox,
                    size: 18,
                    color: CyberNoirTheme.skyBlue,
                  ),
                  title: const Text(
                    'Inbox',
                    style: TextStyle(
                      fontSize: 15,
                      color: CyberNoirTheme.textPrimary,
                    ),
                  ),
                  trailing: isInbox
                      ? const Icon(
                          LucideIcons.check,
                          size: 18,
                          color: CyberNoirTheme.primaryViolet,
                        )
                      : null,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _updateTaskField(
                      task,
                      UpdateTaskInput(
                        listId: inboxId,
                        clearListId: inboxId == null,
                        clearColumnId: true,
                      ),
                    );
                  },
                ),
                ...lists.where((l) => !l.isInbox).map((list) {
                  final color = parseHexColor(list.color);
                  final selected = task.listId == list.id;
                  return ListTile(
                    minTileHeight: 48,
                    leading: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    title: Text(
                      list.name,
                      style: const TextStyle(
                        fontSize: 15,
                        color: CyberNoirTheme.textPrimary,
                      ),
                    ),
                    trailing: selected
                        ? const Icon(
                            LucideIcons.check,
                            size: 18,
                            color: CyberNoirTheme.primaryViolet,
                          )
                        : null,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _updateTaskField(
                        task,
                        UpdateTaskInput(
                          listId: list.id,
                          clearColumnId: true,
                        ),
                      );
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _addSubtask(Task task) async {
    final title = _subtaskController.text.trim();
    if (title.isEmpty || _isAddingSubtask) return;

    setState(() => _isAddingSubtask = true);
    try {
      final created =
          await ref.read(tasksProvider.notifier).addSubtask(task.id, title);
      if (!mounted) return;
      _subtaskController.clear();
      setState(() {
        _fallbackTask = _fallbackTask.copyWith(
          subtasks: [..._fallbackTask.subtasks, created],
        );
        _isAddingSubtask = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() => _isAddingSubtask = false);
      showPlannerErrorSnackBar(context, err, fallback: 'Could not add subtask.');
    }
  }

  Future<void> _toggleSubtask(Task task, Subtask subtask) async {
    final nextDone = !subtask.completed;
    setState(() {
      _fallbackTask = _fallbackTask.copyWith(
        subtasks: _fallbackTask.subtasks
            .map((s) => s.id == subtask.id ? s.copyWith(completed: nextDone) : s)
            .toList(),
      );
    });
    try {
      await ref
          .read(tasksProvider.notifier)
          .toggleSubtask(task.id, subtask.id, nextDone);
    } catch (err) {
      if (!mounted) return;
      showPlannerErrorSnackBar(context, err, fallback: 'Could not update subtask.');
    }
  }

  Future<void> _deleteSubtask(Task task, Subtask subtask) async {
    setState(() {
      _fallbackTask = _fallbackTask.copyWith(
        subtasks:
            _fallbackTask.subtasks.where((s) => s.id != subtask.id).toList(),
      );
    });
    try {
      await ref.read(tasksProvider.notifier).deleteSubtask(task.id, subtask.id);
    } catch (err) {
      if (!mounted) return;
      showPlannerErrorSnackBar(context, err, fallback: 'Could not delete subtask.');
    }
  }

  Future<void> _moveToTrash(Task task) async {
    if (_isBusyAction) return;
    setState(() => _isBusyAction = true);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final notifier = ref.read(tasksProvider.notifier);

    try {
      await notifier.trashTask(task.id);
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: CyberNoirTheme.surfaceCardElevated,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: CyberNoirTheme.borderSubtle),
            ),
            content: const Text(
              'Task moved to trash',
              style: TextStyle(
                color: CyberNoirTheme.textPrimary,
                fontSize: 14,
              ),
            ),
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Undo',
              textColor: CyberNoirTheme.primaryViolet,
              onPressed: () {
                notifier.restoreTask(task.id).catchError((_) {});
              },
            ),
          ),
        );
    } catch (err) {
      if (!mounted) return;
      setState(() => _isBusyAction = false);
      showPlannerErrorSnackBar(context, err, fallback: 'Could not trash task.');
    }
  }

  Future<void> _restoreFromTrash(Task task) async {
    if (_isBusyAction) return;
    setState(() => _isBusyAction = true);
    try {
      await ref.read(tasksProvider.notifier).restoreTask(task.id);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (err) {
      if (!mounted) return;
      setState(() => _isBusyAction = false);
      showPlannerErrorSnackBar(context, err, fallback: 'Could not restore task.');
    }
  }

  Future<void> _deleteForever(Task task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: CyberNoirTheme.surfaceCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: CyberNoirTheme.borderSubtle),
        ),
        title: const Text(
          'Delete task permanently',
          style: TextStyle(color: CyberNoirTheme.textPrimary),
        ),
        content: Text(
          'Permanently delete "${task.title}"? This action cannot be undone.',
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
            child: const Text('Delete forever'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isBusyAction = true);
    try {
      await ref.read(tasksProvider.notifier).deletePermanent(task.id);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (err) {
      if (!mounted) return;
      setState(() => _isBusyAction = false);
      showPlannerErrorSnackBar(
        context,
        err,
        fallback: 'Could not delete task permanently.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasks = ref.watch(tasksProvider).valueOrNull;
    final task = _resolveLiveTask(tasks);
    final bundle = ref.watch(plannerListsProvider).valueOrNull;

    final isDone = task.completed || task.status == TaskStatus.done;
    final isWontDo = task.wontDo || task.status == TaskStatus.wontDo;
    final isTrashed = task.status == TaskStatus.trashed;
    final overdue = isTaskOverdue(task);

    TaskList? currentList;
    if (bundle != null && task.listId != null) {
      for (final list in bundle.lists) {
        if (list.id == task.listId) {
          currentList = list;
          break;
        }
      }
    }

    final listLabel = (currentList != null && !currentList.isInbox)
        ? currentList.name
        : 'Inbox';
    final listColor = (currentList != null && !currentList.isInbox)
        ? parseHexColor(currentList.color)
        : CyberNoirTheme.skyBlue;

    final completedSubtasks = task.subtasks.where((s) => s.completed).length;

    return Scaffold(
      backgroundColor: CyberNoirTheme.bgRoot,
      appBar: AppBar(
        backgroundColor: CyberNoirTheme.bgRoot,
        title: const Text(
          'Task details',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: CyberNoirTheme.textPrimary,
          ),
        ),
        actions: [
          if (_hasUnsavedText)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                onPressed: _isSavingText ? null : () => _saveTextChanges(task),
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: CyberNoirTheme.primaryViolet,
                ),
                child: _isSavingText
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: CyberNoirTheme.primaryViolet,
                        ),
                      )
                    : const Text(
                        'Save changes',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Title & Status Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CyberNoirTheme.surfaceCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: CyberNoirTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircularTaskCheckbox(
                      checked: isDone,
                      wontDo: isWontDo,
                      priority: task.priority,
                      onTap: () => _toggleComplete(task),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: _titleController,
                        maxLines: null,
                        textCapitalization: TextCapitalization.sentences,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: (isDone || isWontDo)
                              ? CyberNoirTheme.textSecondary
                              : CyberNoirTheme.textPrimary,
                          decoration: (isDone || isWontDo)
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Task title',
                          hintStyle: TextStyle(
                            fontSize: 18,
                            color: CyberNoirTheme.textMuted,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(
                  color: CyberNoirTheme.borderSubtle,
                  height: 20,
                ),
                TextField(
                  controller: _notesController,
                  minLines: 3,
                  maxLines: 8,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: CyberNoirTheme.textPrimary,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Add notes or context...',
                    hintStyle: TextStyle(
                      fontSize: 14,
                      color: CyberNoirTheme.textMuted,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                  ),
                ),
                if (_hasUnsavedText) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      height: 44,
                      child: FilledButton.icon(
                        onPressed:
                            _isSavingText ? null : () => _saveTextChanges(task),
                        style: FilledButton.styleFrom(
                          backgroundColor: CyberNoirTheme.primaryViolet,
                          foregroundColor: CyberNoirTheme.textPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: _isSavingText
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: CyberNoirTheme.textPrimary,
                                ),
                              )
                            : const Icon(LucideIcons.check, size: 16),
                        label: const Text('Save changes'),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Properties Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CyberNoirTheme.surfaceCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: CyberNoirTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Priority',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: CyberNoirTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: PriorityLevel.values.map((level) {
                    final selected = task.priority == level;
                    final color = priorityColor(level);
                    return InkWell(
                      onTap: () => _updateTaskField(
                        task,
                        UpdateTaskInput(priority: level),
                      ),
                      borderRadius: BorderRadius.circular(12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 44),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? color.withValues(alpha: 0.16)
                                : CyberNoirTheme.surfaceCardElevated,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? color
                                  : CyberNoirTheme.borderSubtle,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                level.label,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: CyberNoirTheme.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const Divider(color: CyberNoirTheme.borderSubtle, height: 24),
                _PropertyActionRow(
                  icon: LucideIcons.calendar,
                  iconColor: overdue
                      ? CyberNoirTheme.roseRed
                      : CyberNoirTheme.primaryViolet,
                  label: 'Due date',
                  value: task.dueDate != null
                      ? formatDueDateDisplay(task.dueDate)
                      : 'Set due date',
                  valueColor: overdue
                      ? CyberNoirTheme.roseRed
                      : task.dueDate != null
                          ? CyberNoirTheme.textPrimary
                          : CyberNoirTheme.textMuted,
                  onTap: () => _pickDueDate(task),
                  onClear: task.dueDate != null
                      ? () => _updateTaskField(
                            task,
                            const UpdateTaskInput(clearDueDate: true),
                          )
                      : null,
                  clearTooltip: 'Clear due date',
                ),
                const Divider(color: CyberNoirTheme.borderSubtle, height: 12),
                _PropertyActionRow(
                  icon: LucideIcons.clock,
                  iconColor: CyberNoirTheme.cyanAccent,
                  label: 'Due time',
                  value: (task.dueTime != null && task.dueTime!.isNotEmpty)
                      ? task.dueTime!
                      : 'Set time',
                  valueColor: (task.dueTime != null && task.dueTime!.isNotEmpty)
                      ? CyberNoirTheme.textPrimary
                      : CyberNoirTheme.textMuted,
                  onTap: () => _pickDueTime(task),
                  onClear: (task.dueTime != null && task.dueTime!.isNotEmpty)
                      ? () => _updateTaskField(
                            task,
                            const UpdateTaskInput(clearDueTime: true),
                          )
                      : null,
                  clearTooltip: 'Clear due time',
                ),
                const Divider(color: CyberNoirTheme.borderSubtle, height: 12),
                _PropertyActionRow(
                  icon: LucideIcons.folder,
                  iconColor: listColor,
                  label: 'List',
                  value: listLabel,
                  valueColor: CyberNoirTheme.textPrimary,
                  onTap: () => _pickList(task, bundle),
                ),
                const Divider(color: CyberNoirTheme.borderSubtle, height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: isWontDo,
                  onChanged: (val) => _toggleWontDo(task, val),
                  activeColor: CyberNoirTheme.primaryViolet,
                  title: const Text(
                    "Won't do",
                    style: TextStyle(
                      fontSize: 15,
                      color: CyberNoirTheme.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'Mark as skipped without deleting',
                    style: TextStyle(
                      fontSize: 13,
                      color: CyberNoirTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Subtasks Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: CyberNoirTheme.surfaceCard,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: CyberNoirTheme.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      LucideIcons.checkSquare,
                      size: 16,
                      color: CyberNoirTheme.primaryViolet,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Subtasks',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: CyberNoirTheme.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    if (task.subtasks.isNotEmpty)
                      Text(
                        '$completedSubtasks/${task.subtasks.length}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontFeatures: [FontFeature.tabularFigures()],
                          color: CyberNoirTheme.textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (task.subtasks.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Break this task into smaller steps.',
                      style: TextStyle(
                        fontSize: 14,
                        color: CyberNoirTheme.textMuted,
                      ),
                    ),
                  )
                else
                  ...task.subtasks.map(
                    (sub) => Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        children: [
                          CircularTaskCheckbox(
                            checked: sub.completed,
                            priority: PriorityLevel.medium,
                            colorOverride: CyberNoirTheme.primaryViolet,
                            semanticLabel: sub.completed
                                ? 'Mark subtask incomplete'
                                : 'Mark subtask complete',
                            onTap: () => _toggleSubtask(task, sub),
                          ),
                          Expanded(
                            child: Text(
                              sub.title,
                              style: TextStyle(
                                fontSize: 14,
                                color: sub.completed
                                    ? CyberNoirTheme.textSecondary
                                    : CyberNoirTheme.textPrimary,
                                decoration: sub.completed
                                    ? TextDecoration.lineThrough
                                    : TextDecoration.none,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => _deleteSubtask(task, sub),
                            icon: const Icon(
                              LucideIcons.x,
                              size: 16,
                              color: CyberNoirTheme.textMuted,
                            ),
                            tooltip: 'Delete subtask',
                            constraints: const BoxConstraints(
                              minWidth: 44,
                              minHeight: 44,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _subtaskController,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _addSubtask(task),
                        style: const TextStyle(
                          fontSize: 14,
                          color: CyberNoirTheme.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Add subtask',
                          hintStyle: const TextStyle(
                            fontSize: 14,
                            color: CyberNoirTheme.textMuted,
                          ),
                          filled: true,
                          fillColor: CyberNoirTheme.surfaceCardElevated,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: CyberNoirTheme.borderSubtle,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: CyberNoirTheme.borderSubtle,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: CyberNoirTheme.primaryViolet,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: FilledButton(
                        onPressed:
                            _isAddingSubtask ? null : () => _addSubtask(task),
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.zero,
                          backgroundColor: CyberNoirTheme.primaryViolet,
                          foregroundColor: CyberNoirTheme.textPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _isAddingSubtask
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: CyberNoirTheme.textPrimary,
                                ),
                              )
                            : const Tooltip(
                                message: 'Add subtask',
                                child: Icon(LucideIcons.plus, size: 18),
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Bottom Lifecycle Actions
          if (isTrashed) ...[
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed:
                    _isBusyAction ? null : () => _restoreFromTrash(task),
                style: FilledButton.styleFrom(
                  backgroundColor: CyberNoirTheme.emeraldGreen,
                  foregroundColor: CyberNoirTheme.bgRoot,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(LucideIcons.rotateCcw, size: 18),
                label: const Text(
                  'Restore task',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _isBusyAction ? null : () => _deleteForever(task),
                style: OutlinedButton.styleFrom(
                  foregroundColor: CyberNoirTheme.roseRed,
                  side: BorderSide(
                    color: CyberNoirTheme.roseRed.withValues(alpha: 0.5),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(LucideIcons.trash2, size: 18),
                label: const Text(
                  'Delete forever',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ] else
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                onPressed: _isBusyAction ? null : () => _moveToTrash(task),
                style: OutlinedButton.styleFrom(
                  foregroundColor: CyberNoirTheme.roseRed,
                  side: BorderSide(
                    color: CyberNoirTheme.roseRed.withValues(alpha: 0.45),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(LucideIcons.trash2, size: 18),
                label: const Text(
                  'Move to trash',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PropertyActionRow extends StatelessWidget {
  const _PropertyActionRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.valueColor,
    required this.onTap,
    this.onClear,
    this.clearTooltip,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final Color valueColor;
  final VoidCallback onTap;
  final VoidCallback? onClear;
  final String? clearTooltip;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 12),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  color: CyberNoirTheme.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: valueColor,
                  ),
                ),
              ),
              if (onClear != null)
                IconButton(
                  onPressed: onClear,
                  icon: const Icon(
                    LucideIcons.x,
                    size: 16,
                    color: CyberNoirTheme.textMuted,
                  ),
                  tooltip: clearTooltip ?? 'Clear',
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
                )
              else
                const Padding(
                  padding: EdgeInsets.only(left: 8),
                  child: Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: CyberNoirTheme.textMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
