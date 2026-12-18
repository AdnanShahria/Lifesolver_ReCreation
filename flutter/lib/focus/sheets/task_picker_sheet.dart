import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../../mind/models/note_item.dart';
import '../../planner/models/planner_enums.dart';
import '../../planner/models/task.dart';
import '../models/focus_enums.dart';
import '../models/focus_timer.dart';
import '../providers/focus_providers.dart';
import '../services/focus_sfx.dart';
import '../widgets/focus_micro_motion.dart';

/// Task, Timer & Mind Note Linker modal sheet matching Web `TaskMindLinkerModal`.
class TaskPickerSheet extends ConsumerStatefulWidget {
  const TaskPickerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return FinanceModalSheet.show<void>(
      context,
      builder: (_) => const TaskPickerSheet(),
    );
  }

  @override
  ConsumerState<TaskPickerSheet> createState() => _TaskPickerSheetState();
}

class _TaskPickerSheetState extends ConsumerState<TaskPickerSheet> {
  String _tab = 'task'; // 'task' | 'timer' | 'mind'
  final TextEditingController _searchCtrl = TextEditingController();

  List<Task> _tasks = const [];
  List<NoteItem> _notes = const [];
  bool _loadingTasks = true;
  bool _loadingNotes = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final api = ref.read(focusApiServiceProvider);
    try {
      final tasks = await api.getLinkerTasks();
      if (mounted) {
        setState(() {
          _tasks = tasks;
          _loadingTasks = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingTasks = false);
    }

    try {
      final notes = await api.getLinkerMindNotes();
      if (mounted) {
        setState(() {
          _notes = notes;
          _loadingNotes = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingNotes = false);
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final engineState = ref.watch(focusEngineProvider);
    final engine = ref.read(focusEngineProvider.notifier);
    final timers = ref.watch(focusTimersProvider).valueOrNull ?? const <FocusTimer>[];

    final todayIso = formatTodayIsoDate();
    final q = _searchCtrl.text.trim().toLowerCase();

    final filteredTasks = _tasks
        .where((t) =>
            t.status != TaskStatus.trashed &&
            t.title.toLowerCase().contains(q))
        .toList();
    final overdueTasks = filteredTasks
        .where((t) =>
            t.status != TaskStatus.done &&
            !t.completed &&
            t.dueDate != null &&
            t.dueDate!.compareTo(todayIso) < 0)
        .toList();
    final activeTasks = filteredTasks
        .where((t) =>
            t.status != TaskStatus.done &&
            !t.completed &&
            (t.dueDate == null || t.dueDate!.compareTo(todayIso) >= 0))
        .toList();
    final completedTasks = filteredTasks
        .where((t) => t.status == TaskStatus.done || t.completed)
        .take(8)
        .toList();

    final filteredTimers = timers
        .where((t) => t.name.toLowerCase().contains(q))
        .toList();

    final filteredNotes = _notes
        .where((n) =>
            !n.isTrashed &&
            (n.title.isEmpty ? 'Untitled' : n.title)
                .toLowerCase()
                .contains(q))
        .toList();

    final hasSelection = engineState.linkedTask != null ||
        engineState.linkedMindNote != null ||
        engineState.selectedTimerId != null;

    return FinanceModalSheet(
      title: 'Select Focus Target',
      titleLeading: Icon(LucideIcons.target, size: 18, color: c.accent),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (hasSelection) ...[
            Expanded(
              child: BoardButton(
                label: 'Clear Target',
                variant: 'secondary',
                onPressed: () {
                  engine.clearLinkedTarget();
                  Navigator.of(context).pop();
                },
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: BoardButton(
              label: 'Close',
              variant: 'secondary',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Link a Planner Task, Custom Timer, or Mind Study Note to this session.',
            style: TextStyle(fontSize: 12.5, color: c.textSecondary),
          ),
          const SizedBox(height: 12),
          BoardSegmentedControl<String>(
            value: _tab,
            items: const [
              (value: 'task', label: 'Task', icon: LucideIcons.listTodo, activeColor: null),
              (value: 'timer', label: 'Timer', icon: LucideIcons.flame, activeColor: null),
              (value: 'mind', label: 'Mind Note', icon: LucideIcons.brain, activeColor: null),
            ],
            onChanged: (next) {
              FocusSfx.instance.playTick();
              setState(() => _tab = next);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: Icon(LucideIcons.search, size: 16, color: c.textTertiary),
              hintText: _tab == 'task'
                  ? 'Search Planner tasks...'
                  : _tab == 'timer'
                      ? 'Search timers...'
                      : 'Search study notes...',
            ),
          ),
          const SizedBox(height: 12),
          if (_tab == 'task')
            _buildTasksList(
              c,
              overdueTasks: overdueTasks,
              activeTasks: activeTasks,
              completedTasks: completedTasks,
              selectedTaskId: engineState.linkedTask?.id,
              onSelect: (t) {
                engine.setLinkedTask((id: t.id, title: t.title));
                Navigator.of(context).pop();
              },
            )
          else if (_tab == 'timer')
            _buildTimersList(
              c,
              timers: filteredTimers,
              selectedTimerId: engineState.selectedTimerId,
              onSelect: (t) {
                engine.selectTimer(t);
                engine.setLinkedTask(null);
                engine.setLinkedMindNote(null);
                Navigator.of(context).pop();
              },
            )
          else
            _buildNotesList(
              c,
              notes: filteredNotes,
              selectedNoteId: engineState.linkedMindNote?.id,
              onSelect: (n) {
                engine.setLinkedMindNote((
                  id: n.id,
                  title: n.title.isEmpty ? 'Study Note' : n.title,
                ));
                Navigator.of(context).pop();
              },
            ),
        ],
      ),
    );
  }

  Widget _buildTasksList(
    FinanceColors c, {
    required List<Task> overdueTasks,
    required List<Task> activeTasks,
    required List<Task> completedTasks,
    required String? selectedTaskId,
    required ValueChanged<Task> onSelect,
  }) {
    if (_loadingTasks) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (overdueTasks.isNotEmpty) ...[
          _TaskGroupBox(
            title: 'OVERDUE',
            titleColor: c.rose,
            tasks: overdueTasks,
            selectedTaskId: selectedTaskId,
            dateColor: c.rose,
            onSelect: onSelect,
          ),
          const SizedBox(height: 10),
        ],
        _TaskGroupBox(
          title: 'ACTIVE & TODAY',
          titleColor: c.textTertiary,
          tasks: activeTasks,
          selectedTaskId: selectedTaskId,
          dateColor: c.sky,
          emptyLabel: 'No matching active tasks',
          onSelect: onSelect,
        ),
        if (completedTasks.isNotEmpty) ...[
          const SizedBox(height: 10),
          _TaskGroupBox(
            title: 'COMPLETED',
            titleColor: c.textTertiary,
            tasks: completedTasks,
            selectedTaskId: selectedTaskId,
            strikeThrough: true,
            onSelect: onSelect,
          ),
        ],
      ],
    );
  }

  Widget _buildTimersList(
    FinanceColors c, {
    required List<FocusTimer> timers,
    required String? selectedTimerId,
    required ValueChanged<FocusTimer> onSelect,
  }) {
    if (timers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'No matching custom timers',
            style: TextStyle(fontSize: 12.5, color: c.textTertiary),
          ),
        ),
      );
    }
    return Column(
      children: timers.map((t) {
        final selected = selectedTimerId == t.id;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: FocusTactileButton(
            onTap: () => onSelect(t),
            child: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: selected ? c.accentSoft : c.bgSecondary,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? c.accent : c.separator,
                ),
              ),
              child: Row(
                children: [
                  FocusTimerAvatar(
                    icon: t.icon,
                    monogram: t.monogram,
                    colorHex: t.color,
                    size: 36,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                        ),
                        Text(
                          t.mode == FocusMode.stopwatch
                              ? 'Stopwatch'
                              : '${t.mode.shortLabel} · ${t.defaultMinutes}m',
                          style: TextStyle(fontSize: 11, color: c.textTertiary),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    Icon(LucideIcons.checkCircle2, size: 18, color: c.accent),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildNotesList(
    FinanceColors c, {
    required List<NoteItem> notes,
    required String? selectedNoteId,
    required ValueChanged<NoteItem> onSelect,
  }) {
    if (_loadingNotes) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (notes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'No study notes found in Mind OS',
            style: TextStyle(fontSize: 12.5, color: c.textTertiary),
          ),
        ),
      );
    }
    return Column(
      children: notes.map((n) {
        final selected = selectedNoteId == n.id;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: FocusTactileButton(
            onTap: () => onSelect(n),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: selected ? c.indigoSoft : c.bgSecondary,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? c.indigo : c.separator,
                ),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.brain, size: 17, color: c.indigo),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      n.title.isEmpty ? 'Untitled Note' : n.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(LucideIcons.checkCircle2, size: 17, color: c.indigo),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _TaskGroupBox extends StatelessWidget {
  const _TaskGroupBox({
    required this.title,
    required this.titleColor,
    required this.tasks,
    required this.selectedTaskId,
    required this.onSelect,
    this.dateColor,
    this.emptyLabel,
    this.strikeThrough = false,
  });

  final String title;
  final Color titleColor;
  final List<Task> tasks;
  final String? selectedTaskId;
  final ValueChanged<Task> onSelect;
  final Color? dateColor;
  final String? emptyLabel;
  final bool strikeThrough;

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.bgSecondary,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.separator),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: titleColor,
            ),
          ),
          const SizedBox(height: 6),
          if (tasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: Text(
                  emptyLabel ?? 'None',
                  style: TextStyle(fontSize: 12, color: c.textTertiary),
                ),
              ),
            )
          else
            ...tasks.map((t) {
              final selected = selectedTaskId == t.id;
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: FocusTactileButton(
                  onTap: () => onSelect(t),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? c.accentSoft : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            t.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: strikeThrough
                                  ? c.textTertiary
                                  : c.textPrimary,
                              decoration: strikeThrough
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ),
                        if (t.dueDate != null && !strikeThrough) ...[
                          const SizedBox(width: 8),
                          Text(
                            t.dueDate!.length >= 10
                                ? t.dueDate!.substring(5, 10)
                                : t.dueDate!,
                            style: FinanceTypography.mono(
                              fontSize: 11,
                              color: dateColor ?? c.textTertiary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
