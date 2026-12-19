import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../_core/env.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/planner_enums.dart';
import '../models/subtask.dart';
import '../models/task.dart';
import '../models/task_list.dart';
import '../providers/planner_providers.dart';
import '../services/planner_api_service.dart';
import '../widgets/planner_library_primitives.dart';
import '../widgets/planner_ui_helpers.dart';

/// Full-screen editor and subtask manager for a single Planner [Task],
/// styled with the Finance Design System with inline image previews & voice dictation.
class TaskDetailScreen extends ConsumerStatefulWidget {
  const TaskDetailScreen({
    super.key,
    required this.initialTask,
    this.isEmbedded = false,
    this.onClose,
  });

  final Task initialTask;
  final bool isEmbedded;
  final VoidCallback? onClose;

  @override
  ConsumerState<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends ConsumerState<TaskDetailScreen> {
  static final _imageMdRegex = RegExp(r'!\[([^\]]*)\]\(([^)]+)\)');

  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  final _subtaskController = TextEditingController();
  final SpeechToText _speech = SpeechToText();
  final ImagePicker _imagePicker = ImagePicker();

  late Task _fallbackTask;
  late String _lastSavedTitle;
  late String _lastSavedNotes;
  bool _isSavingText = false;
  bool _isAddingSubtask = false;
  bool _isBusyAction = false;
  bool _isListeningVoice = false;
  bool _isUploadingImage = false;
  String _notesBeforeVoice = '';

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
    _speech.stop();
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

  List<_AttachedImageRef> _extractImages(String notes) {
    return _imageMdRegex.allMatches(notes).map((m) {
      final rawUrl = (m.group(2) ?? '').trim();
      final resolved = rawUrl.startsWith('/')
          ? '${Env.apiBaseUrl}$rawUrl'
          : rawUrl;
      return _AttachedImageRef(
        alt: (m.group(1) ?? 'Image').trim(),
        url: resolved,
      );
    }).toList();
  }

  Future<void> _toggleVoiceDictation() async {
    if (_isListeningVoice) {
      await _speech.stop();
      if (mounted) setState(() => _isListeningVoice = false);
      return;
    }

    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListeningVoice = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListeningVoice = false);
        },
      );
      if (!available) {
        if (!mounted) return;
        showPlannerInfoSnackBar(context, 'Microphone permission or speech engine unavailable.');
        return;
      }

      _notesBeforeVoice = _notesController.text.trim();
      setState(() => _isListeningVoice = true);
      await _speech.listen(
        listenFor: const Duration(seconds: 45),
        pauseFor: const Duration(seconds: 4),
        onResult: (result) {
          if (!mounted) return;
          final words = result.recognizedWords.trim();
          if (words.isEmpty) return;
          final next = _notesBeforeVoice.isEmpty
              ? words
              : '$_notesBeforeVoice\n$words';
          _notesController.text = next;
          if (result.finalResult) {
            setState(() => _isListeningVoice = false);
          }
        },
      );
    } catch (err) {
      if (!mounted) return;
      setState(() => _isListeningVoice = false);
      showPlannerErrorSnackBar(context, err, fallback: 'Voice dictation failed.');
    }
  }

  Future<void> _attachImageFromGallery() async {
    if (_isUploadingImage) return;
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null || !mounted) return;
      setState(() => _isUploadingImage = true);
      final bytes = await picked.readAsBytes();
      final url = await ref.read(plannerApiServiceProvider).uploadPlannerImage(
            bytes: bytes,
            filename: picked.name.isNotEmpty ? picked.name : 'planner_image.jpg',
          );
      if (!mounted) return;
      final existing = _notesController.text.trim();
      _notesController.text = existing.isEmpty
          ? '![image]($url)'
          : '$existing\n![image]($url)';
      setState(() => _isUploadingImage = false);
    } catch (err) {
      if (!mounted) return;
      setState(() => _isUploadingImage = false);
      showPlannerErrorSnackBar(context, err, fallback: 'Could not upload image.');
    }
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

  Future<void> _pickDueDate(Task task, ThemeData financeTheme) async {
    final now = DateTime.now();
    final initial = tryParseIsoDay(task.dueDate) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 10),
      builder: (context, child) => Theme(data: financeTheme, child: child!),
    );
    if (picked == null || !mounted) return;
    await _updateTaskField(
      task,
      UpdateTaskInput(dueDate: PlannerApiService.formatTodayIso(picked)),
    );
  }

  Future<void> _pickDueTime(Task task, ThemeData financeTheme) async {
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
      builder: (context, child) => Theme(data: financeTheme, child: child!),
    );
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    await _updateTaskField(
      task,
      UpdateTaskInput(dueTime: '$hh:$mm'),
    );
  }

  Future<void> _pickList(
    Task task,
    PlannerListsBundle? bundle,
    ThemeData financeTheme,
  ) async {
    final lists = bundle?.lists ?? const <TaskList>[];
    final inboxId = bundle?.inboxId;

    await FinanceModalSheet.show<void>(
      context,
      builder: (sheetContext) {
        final c = FinanceColors.of(sheetContext);
        final isInbox = task.listId == null ||
            task.listId == inboxId ||
            task.listId == 'inbox';
        return Theme(
          data: financeTheme,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                    child: Text(
                      'Move to list',
                      style: FinanceTypography.display(
                        fontSize: 16,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  ListTile(
                    minTileHeight: 48,
                    leading: Icon(LucideIcons.inbox, size: 18, color: c.sky),
                    title: Text(
                      'Inbox',
                      style: FinanceTypography.body(fontSize: 15, color: c.textPrimary),
                    ),
                    trailing: isInbox
                        ? Icon(LucideIcons.check, size: 18, color: c.accent)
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
                        style: FinanceTypography.body(fontSize: 15, color: c.textPrimary),
                      ),
                      trailing: selected
                          ? Icon(LucideIcons.check, size: 18, color: c.accent)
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
    final notifier = ref.read(tasksProvider.notifier);

    try {
      await notifier.trashTask(task.id);
      if (!mounted) return;
      if (widget.isEmbedded) {
        widget.onClose?.call();
      } else {
        Navigator.of(context).pop();
      }
      showPlannerUndoSnackBar(
        context,
        message: 'Task moved to trash',
        onUndo: () => notifier.restoreTask(task.id).catchError((_) {}),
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
      if (widget.isEmbedded) {
        widget.onClose?.call();
      } else {
        Navigator.of(context).pop();
      }
    } catch (err) {
      if (!mounted) return;
      setState(() => _isBusyAction = false);
      showPlannerErrorSnackBar(context, err, fallback: 'Could not restore task.');
    }
  }

  Future<void> _deleteForever(Task task) async {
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
          'Delete task permanently',
          style: FinanceTypography.display(fontSize: 17, color: c.textPrimary),
        ),
        content: Text(
          'Permanently delete "${task.title}"? This action cannot be undone.',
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
      if (widget.isEmbedded) {
        widget.onClose?.call();
      } else {
        Navigator.of(context).pop();
      }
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
    final themeMode = ref.watch(financeThemeModeProvider);
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final effectiveBrightness = switch (themeMode) {
      ThemeMode.dark => Brightness.dark,
      ThemeMode.light => Brightness.light,
      ThemeMode.system => platformBrightness,
    };
    final financeTheme = FinanceTheme.build(effectiveBrightness);
    final c = financeTheme.extension<FinanceColors>()!;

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
        : c.sky;

    final completedSubtasks = task.subtasks.where((s) => s.completed).length;
    final attachedImages = _extractImages(_notesController.text);

    return Theme(
      data: financeTheme,
      child: Scaffold(
        backgroundColor: c.bgPrimary,
        appBar: AppBar(
          automaticallyImplyLeading: !widget.isEmbedded,
          backgroundColor: c.bgPrimary,
          surfaceTintColor: Colors.transparent,
          foregroundColor: c.textPrimary,
          title: Text(
            'Task details',
            style: FinanceTypography.display(fontSize: 17, color: c.textPrimary),
          ),
          actions: [
            if (_hasUnsavedText)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: BoardButton(
                  variant: 'primary',
                  height: 32,
                  loading: _isSavingText,
                  label: 'Save',
                  onPressed: () => _saveTextChanges(task),
                ),
              ),
            if (widget.isEmbedded && widget.onClose != null)
              IconButton(
                tooltip: 'Close panel',
                onPressed: widget.onClose,
                icon: Icon(LucideIcons.x, size: 18, color: c.textSecondary),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            // Title & Notes Card
            FinanceGlassCard(
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BenchoTaskCheckbox(
                        checked: isDone,
                        wontDo: isWontDo,
                        squircle: true,
                        priorityColor: task.priority == PriorityLevel.none
                            ? c.borderButtonHover
                            : priorityColor(task.priority),
                        completedColor: c.emerald,
                        onTap: () => _toggleComplete(task),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _titleController,
                          maxLines: null,
                          textCapitalization: TextCapitalization.sentences,
                          style: FinanceTypography.display(
                            fontSize: 18,
                            color: (isDone || isWontDo)
                                ? c.textTertiary
                                : c.textPrimary,
                          ).copyWith(
                            decoration: (isDone || isWontDo)
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Task title',
                            hintStyle: TextStyle(fontSize: 18, color: c.textTertiary),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Divider(color: c.glassCardBorder, height: 20),
                  TextField(
                    controller: _notesController,
                    minLines: 3,
                    maxLines: 8,
                    textCapitalization: TextCapitalization.sentences,
                    style: FinanceTypography.body(
                      fontSize: 14,
                      height: 1.45,
                      color: c.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Add notes, image markdown, or dictate via voice...',
                      hintStyle: TextStyle(fontSize: 14, color: c.textTertiary),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      BoardButton(
                        variant: _isListeningVoice ? 'danger' : 'secondary',
                        height: 36,
                        leadingIcon: _isListeningVoice
                            ? LucideIcons.square
                            : LucideIcons.mic,
                        label: _isListeningVoice ? 'Stop voice' : 'Voice note',
                        onPressed: _toggleVoiceDictation,
                      ),
                      const SizedBox(width: 8),
                      BoardButton(
                        variant: 'secondary',
                        height: 36,
                        loading: _isUploadingImage,
                        leadingIcon: LucideIcons.image,
                        label: 'Add image',
                        onPressed: _attachImageFromGallery,
                      ),
                      const Spacer(),
                      if (_hasUnsavedText)
                        BoardButton(
                          variant: 'primary',
                          height: 36,
                          loading: _isSavingText,
                          leadingIcon: LucideIcons.check,
                          label: 'Save',
                          onPressed: () => _saveTextChanges(task),
                        ),
                    ],
                  ),
                  if (attachedImages.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 92,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: attachedImages.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final img = attachedImages[idx];
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              img.url,
                              width: 112,
                              height: 92,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 112,
                                height: 92,
                                color: c.bgSecondary,
                                alignment: Alignment.center,
                                child: Icon(
                                  LucideIcons.imageOff,
                                  size: 20,
                                  color: c.textTertiary,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Properties Card
            FinanceGlassCard(
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Priority',
                    style: FinanceTypography.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: c.textTertiary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: PriorityLevel.values.map((level) {
                      final selected = task.priority == level;
                      final color = priorityColor(level);
                      return TdPressable(
                        onTap: () => _updateTaskField(
                          task,
                          UpdateTaskInput(priority: level),
                        ),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 42),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? color.withValues(alpha: 0.16)
                                : c.bgSecondary,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected ? color : c.borderButton,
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
                                style: FinanceTypography.body(
                                  fontSize: 13.5,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  Divider(color: c.glassCardBorder, height: 24),
                  _PropertyActionRow(
                    icon: LucideIcons.calendar,
                    iconColor: overdue ? c.rose : c.accent,
                    label: 'Due date',
                    value: task.dueDate != null
                        ? formatDueDateDisplay(task.dueDate)
                        : 'Set due date',
                    valueColor: overdue
                        ? c.rose
                        : task.dueDate != null
                            ? c.textPrimary
                            : c.textTertiary,
                    onTap: () => _pickDueDate(task, financeTheme),
                    onClear: task.dueDate != null
                        ? () => _updateTaskField(
                              task,
                              const UpdateTaskInput(clearDueDate: true),
                            )
                        : null,
                    clearTooltip: 'Clear due date',
                  ),
                  Divider(color: c.glassCardBorder, height: 12),
                  _PropertyActionRow(
                    icon: LucideIcons.clock,
                    iconColor: c.sky,
                    label: 'Due time',
                    value: (task.dueTime != null && task.dueTime!.isNotEmpty)
                        ? task.dueTime!
                        : 'Set time',
                    valueColor: (task.dueTime != null && task.dueTime!.isNotEmpty)
                        ? c.textPrimary
                        : c.textTertiary,
                    onTap: () => _pickDueTime(task, financeTheme),
                    onClear: (task.dueTime != null && task.dueTime!.isNotEmpty)
                        ? () => _updateTaskField(
                              task,
                              const UpdateTaskInput(clearDueTime: true),
                            )
                        : null,
                    clearTooltip: 'Clear due time',
                  ),
                  Divider(color: c.glassCardBorder, height: 12),
                  _PropertyActionRow(
                    icon: LucideIcons.folder,
                    iconColor: listColor,
                    label: 'List',
                    value: listLabel,
                    valueColor: c.textPrimary,
                    onTap: () => _pickList(task, bundle, financeTheme),
                  ),
                  Divider(color: c.glassCardBorder, height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: isWontDo,
                    onChanged: (val) => _toggleWontDo(task, val),
                    activeThumbColor: c.accent,
                    title: Text(
                      "Won't do",
                      style: FinanceTypography.body(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      'Mark as skipped without deleting',
                      style: FinanceTypography.body(
                        fontSize: 12.5,
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Subtasks Card
            FinanceGlassCard(
              borderRadius: 20,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.checkSquare, size: 16, color: c.accent),
                      const SizedBox(width: 8),
                      Text(
                        'Subtasks',
                        style: FinanceTypography.display(
                          fontSize: 15,
                          color: c.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      if (task.subtasks.isNotEmpty)
                        Text(
                          '$completedSubtasks/${task.subtasks.length}',
                          style: FinanceTypography.mono(
                            fontSize: 12.5,
                            color: c.textSecondary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (task.subtasks.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Break this task into smaller steps.',
                        style: FinanceTypography.body(
                          fontSize: 13.5,
                          color: c.textTertiary,
                        ),
                      ),
                    )
                  else
                    ...task.subtasks.map(
                      (sub) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            BenchoTaskCheckbox(
                              checked: sub.completed,
                              squircle: true,
                              priorityColor: c.accent,
                              completedColor: c.emerald,
                              semanticLabel: sub.completed
                                  ? 'Mark subtask incomplete'
                                  : 'Mark subtask complete',
                              onTap: () => _toggleSubtask(task, sub),
                            ),
                            Expanded(
                              child: Text(
                                sub.title,
                                style: FinanceTypography.body(
                                  fontSize: 14,
                                  color: sub.completed
                                      ? c.textTertiary
                                      : c.textPrimary,
                                ).copyWith(
                                  decoration: sub.completed
                                      ? TextDecoration.lineThrough
                                      : TextDecoration.none,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => _deleteSubtask(task, sub),
                              icon: Icon(
                                LucideIcons.x,
                                size: 16,
                                color: c.textTertiary,
                              ),
                              tooltip: 'Delete subtask',
                              constraints: const BoxConstraints(
                                minWidth: 40,
                                minHeight: 40,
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
                          style: FinanceTypography.body(
                            fontSize: 14,
                            color: c.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Add subtask',
                            hintStyle: TextStyle(fontSize: 14, color: c.textTertiary),
                            filled: true,
                            fillColor: c.bgSecondary,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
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
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: BoardButton(
                          variant: 'primary',
                          height: 44,
                          loading: _isAddingSubtask,
                          leadingIcon: LucideIcons.plus,
                          label: '',
                          onPressed: () => _addSubtask(task),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Lifecycle Actions
            if (isTrashed) ...[
              BoardButton(
                variant: 'primary',
                loading: _isBusyAction,
                leadingIcon: LucideIcons.rotateCcw,
                label: 'Restore task',
                onPressed: () => _restoreFromTrash(task),
              ),
              const SizedBox(height: 10),
              BoardButton(
                variant: 'danger',
                loading: _isBusyAction,
                leadingIcon: LucideIcons.trash2,
                label: 'Delete forever',
                onPressed: () => _deleteForever(task),
              ),
            ] else
              BoardButton(
                variant: 'danger',
                loading: _isBusyAction,
                leadingIcon: LucideIcons.trash2,
                label: 'Move to trash',
                onPressed: () => _moveToTrash(task),
              ),
          ],
        ),
      ),
    );
  }
}

class _AttachedImageRef {
  final String alt;
  final String url;
  const _AttachedImageRef({required this.alt, required this.url});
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
    final c = FinanceColors.of(context);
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
                style: FinanceTypography.body(
                  fontSize: 14,
                  color: c.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: FinanceTypography.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: valueColor,
                  ),
                ),
              ),
              if (onClear != null)
                IconButton(
                  onPressed: onClear,
                  icon: Icon(LucideIcons.x, size: 16, color: c.textTertiary),
                  tooltip: clearTooltip ?? 'Clear',
                  constraints: const BoxConstraints(
                    minWidth: 40,
                    minHeight: 40,
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: c.textTertiary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
