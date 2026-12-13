import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../_core/theme.dart';
import '../models/planner_enums.dart';
import '../models/task.dart';
import '../models/task_list.dart';
import '../providers/planner_providers.dart';
import '../services/planner_api_service.dart';
import '../widgets/planner_ui_helpers.dart';

/// Modal bottom sheet for quickly creating a Planner [Task].
class QuickAddTaskSheet extends ConsumerStatefulWidget {
  const QuickAddTaskSheet({
    super.key,
    this.initialPriority,
    this.initialDueDate,
    this.initialListId,
    this.initialColumnId,
  });

  final PriorityLevel? initialPriority;
  final String? initialDueDate;
  final String? initialListId;
  final String? initialColumnId;

  static Future<Task?> show(
    BuildContext context, {
    PriorityLevel? initialPriority,
    String? initialDueDate,
    String? initialListId,
    String? initialColumnId,
  }) {
    return showModalBottomSheet<Task>(
      context: context,
      isScrollControlled: true,
      backgroundColor: CyberNoirTheme.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => QuickAddTaskSheet(
        initialPriority: initialPriority,
        initialDueDate: initialDueDate,
        initialListId: initialListId,
        initialColumnId: initialColumnId,
      ),
    );
  }

  @override
  ConsumerState<QuickAddTaskSheet> createState() => _QuickAddTaskSheetState();
}

class _QuickAddTaskSheetState extends ConsumerState<QuickAddTaskSheet> {
  final _titleController = TextEditingController();
  late PriorityLevel _priority;
  String? _dueDate;
  String? _selectedListId;
  String? _selectedColumnId;
  bool _isSubmitting = false;
  String? _errorText;

  static const List<PriorityLevel> _selectablePriorities = [
    PriorityLevel.urgent,
    PriorityLevel.high,
    PriorityLevel.medium,
    PriorityLevel.low,
  ];

  @override
  void initState() {
    super.initState();
    _priority = widget.initialPriority ?? PriorityLevel.medium;
    _selectedColumnId = widget.initialColumnId;

    final activeListId = ref.read(selectedListIdProvider);
    final smartView = ref.read(selectedSmartViewProvider);
    final bundle = ref.read(plannerListsProvider).valueOrNull;

    _selectedListId = widget.initialListId ?? activeListId ?? bundle?.inboxId;

    if (widget.initialDueDate != null) {
      _dueDate = widget.initialDueDate;
    } else if (activeListId == null) {
      final now = DateTime.now();
      if (smartView == SmartView.today) {
        _dueDate = PlannerApiService.formatTodayIso(now);
      } else if (smartView == SmartView.tomorrow) {
        _dueDate = PlannerApiService.formatTodayIso(
          now.add(const Duration(days: 1)),
        );
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final initial = tryParseIsoDay(_dueDate) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 10),
      builder: (context, child) {
        return Theme(
          data: CyberNoirTheme.darkTheme,
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dueDate = PlannerApiService.formatTodayIso(picked);
    });
  }

  Future<void> _pickList(PlannerListsBundle? bundle) async {
    final lists = bundle?.lists ?? const <TaskList>[];
    final inboxId = bundle?.inboxId;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: CyberNoirTheme.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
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
                    'Select list',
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
                  trailing: (_selectedListId == null ||
                          _selectedListId == inboxId ||
                          _selectedListId == 'inbox')
                      ? const Icon(
                          LucideIcons.check,
                          size: 18,
                          color: CyberNoirTheme.primaryViolet,
                        )
                      : null,
                  onTap: () {
                    setState(() {
                      if (_selectedListId != inboxId) {
                        _selectedColumnId = null;
                      }
                      _selectedListId = inboxId;
                    });
                    Navigator.of(sheetContext).pop();
                  },
                ),
                ...lists.where((l) => !l.isInbox).map((list) {
                  final color = parseHexColor(list.color);
                  final selected = _selectedListId == list.id;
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
                      setState(() {
                        if (_selectedListId != list.id) {
                          _selectedColumnId = null;
                        }
                        _selectedListId = list.id;
                      });
                      Navigator.of(sheetContext).pop();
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

  Future<void> _submit() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _errorText = 'Enter a task title.');
      return;
    }
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
      _errorText = null;
    });

    try {
      final created = await ref.read(tasksProvider.notifier).createTask(
            CreateTaskInput(
              title: title,
              priority: _priority,
              dueDate: _dueDate,
              listId: _selectedListId,
              columnId: _selectedColumnId,
            ),
          );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorText = formatPlannerErrorMessage(
          err,
          fallback: 'Could not add task.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final bundle = ref.watch(plannerListsProvider).valueOrNull;
    final now = DateTime.now();
    final todayIso = PlannerApiService.formatTodayIso(now);
    final tomorrowIso = PlannerApiService.formatTodayIso(
      now.add(const Duration(days: 1)),
    );

    final isCustomDate =
        _dueDate != null && _dueDate != todayIso && _dueDate != tomorrowIso;

    TaskList? selectedList;
    if (bundle != null && _selectedListId != null) {
      for (final list in bundle.lists) {
        if (list.id == _selectedListId) {
          selectedList = list;
          break;
        }
      }
    }

    final listLabel = (selectedList != null && !selectedList.isInbox)
        ? selectedList.name
        : 'Inbox';
    final listDotColor = (selectedList != null && !selectedList.isInbox)
        ? parseHexColor(selectedList.color)
        : CyberNoirTheme.skyBlue;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: CyberNoirTheme.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'New task',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: CyberNoirTheme.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(
                      LucideIcons.x,
                      size: 20,
                      color: CyberNoirTheme.textSecondary,
                    ),
                    tooltip: 'Close',
                    constraints: const BoxConstraints(
                      minWidth: 44,
                      minHeight: 44,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _titleController,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_errorText != null) {
                    setState(() => _errorText = null);
                  }
                },
                onSubmitted: (_) => _submit(),
                style: const TextStyle(
                  fontSize: 16,
                  color: CyberNoirTheme.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'What needs to be done?',
                  hintStyle: const TextStyle(
                    fontSize: 16,
                    color: CyberNoirTheme.textMuted,
                  ),
                  filled: true,
                  fillColor: CyberNoirTheme.surfaceCardElevated,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: CyberNoirTheme.borderSubtle),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: CyberNoirTheme.borderSubtle),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: CyberNoirTheme.primaryViolet),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Due date',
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
                children: [
                  _SheetOptionChip(
                    label: 'Today',
                    icon: LucideIcons.sun,
                    selected: _dueDate == todayIso,
                    accent: CyberNoirTheme.amberOrange,
                    onTap: () => setState(() {
                      _dueDate = _dueDate == todayIso ? null : todayIso;
                    }),
                  ),
                  _SheetOptionChip(
                    label: 'Tomorrow',
                    icon: LucideIcons.sunrise,
                    selected: _dueDate == tomorrowIso,
                    accent: CyberNoirTheme.cyanAccent,
                    onTap: () => setState(() {
                      _dueDate = _dueDate == tomorrowIso ? null : tomorrowIso;
                    }),
                  ),
                  _SheetOptionChip(
                    label: isCustomDate
                        ? DateFormat('MMM d').format(
                            tryParseIsoDay(_dueDate) ?? now,
                          )
                        : 'Pick date',
                    icon: LucideIcons.calendar,
                    selected: isCustomDate,
                    accent: CyberNoirTheme.primaryViolet,
                    onTap: _pickCustomDate,
                  ),
                  if (_dueDate != null)
                    _SheetOptionChip(
                      label: 'No date',
                      icon: LucideIcons.x,
                      selected: false,
                      accent: CyberNoirTheme.textSecondary,
                      onTap: () => setState(() => _dueDate = null),
                    ),
                ],
              ),
              const SizedBox(height: 16),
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
                children: _selectablePriorities.map((level) {
                  final color = priorityColor(level);
                  final isSelected = _priority == level;
                  return _SheetOptionChip(
                    label: level.label,
                    dotColor: color,
                    selected: isSelected,
                    accent: color,
                    onTap: () => setState(() => _priority = level),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: _isSubmitting ? null : () => _pickList(bundle),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: CyberNoirTheme.surfaceCardElevated,
                    borderRadius: BorderRadius.circular(14),
                    border:
                        const BorderSide(color: CyberNoirTheme.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: listDotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'List',
                        style: TextStyle(
                          fontSize: 14,
                          color: CyberNoirTheme.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        listLabel,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: CyberNoirTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        LucideIcons.chevronRight,
                        size: 16,
                        color: CyberNoirTheme.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: CyberNoirTheme.roseRed.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: CyberNoirTheme.roseRed.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    _errorText!,
                    style: const TextStyle(
                      fontSize: 14,
                      color: CyberNoirTheme.textPrimary,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: CyberNoirTheme.primaryViolet,
                    foregroundColor: CyberNoirTheme.textPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: CyberNoirTheme.textPrimary,
                          ),
                        )
                      : const Text(
                          'Add task',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetOptionChip extends StatelessWidget {
  const _SheetOptionChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
    this.icon,
    this.dotColor,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: selected
                  ? accent.withValues(alpha: 0.16)
                  : CyberNoirTheme.surfaceCardElevated,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? accent : CyberNoirTheme.borderSubtle,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 15,
                    color: selected ? accent : CyberNoirTheme.textSecondary,
                  ),
                  const SizedBox(width: 6),
                ] else if (dotColor != null) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: CyberNoirTheme.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
