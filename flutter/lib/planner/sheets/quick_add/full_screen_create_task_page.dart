part of '../quick_add_task_sheet.dart';

class _FullScreenCreateTaskPage extends ConsumerStatefulWidget {
  const _FullScreenCreateTaskPage({
    required this.initialTitle,
    required this.initialNotes,
    required this.initialPriority,
    required this.initialDueDate,
    required this.initialDueTime,
    required this.initialListId,
    required this.initialColumnId,
    required this.initialKind,
    required this.initialRecurrence,
    required this.initialTags,
    required this.initialSubtasks,
  });

  final String initialTitle;
  final String initialNotes;
  final PriorityLevel initialPriority;
  final String? initialDueDate;
  final String? initialDueTime;
  final String? initialListId;
  final String? initialColumnId;
  final String initialKind;
  final String initialRecurrence;
  final List<String> initialTags;
  final List<String> initialSubtasks;

  @override
  ConsumerState<_FullScreenCreateTaskPage> createState() =>
      _FullScreenCreateTaskPageState();
}

class _FullScreenCreateTaskPageState
    extends ConsumerState<_FullScreenCreateTaskPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  final TextEditingController _subtaskController = TextEditingController();

  late PriorityLevel _priority;
  String? _dueDate;
  String? _dueTime;
  String? _listId;
  late String _kind;
  late String _recurrence;
  late List<String> _tags;
  late List<String> _subtasks;
  bool _saving = false;

  static const List<(String value, String label)> _recurrenceOptions = [
    ('none', 'None'),
    ('daily', 'Daily'),
    ('weekdays', 'Weekdays'),
    ('weekly', 'Weekly'),
    ('monthly', 'Monthly'),
    ('yearly', 'Yearly'),
  ];

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
    _notesController = TextEditingController(text: widget.initialNotes);
    _priority = widget.initialPriority;
    _dueDate = widget.initialDueDate;
    _dueTime = widget.initialDueTime;
    _listId = widget.initialListId;
    _kind = widget.initialKind;
    _recurrence = widget.initialRecurrence;
    _tags = [...widget.initialTags];
    _subtasks = [...widget.initialSubtasks];
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    _subtaskController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = tryParseIsoDay(_dueDate) ?? now;
    final c = FinanceColors.of(context);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 10),
      builder: (context, child) => Theme(
        data: FinanceTheme.build(c.brightness),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _dueDate = PlannerApiService.formatTodayIso(picked));
  }

  Future<void> _pickTime() async {
    final parts = (_dueTime ?? '').split(':');
    final initial = parts.length == 2
        ? TimeOfDay(
            hour: int.tryParse(parts[0]) ?? 9,
            minute: int.tryParse(parts[1]) ?? 0,
          )
        : const TimeOfDay(hour: 9, minute: 0);
    final c = FinanceColors.of(context);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) => Theme(
        data: FinanceTheme.build(c.brightness),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    setState(() => _dueTime = '$hh:$mm');
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      showPlannerInfoSnackBar(context, 'Enter a title first.');
      return;
    }
    if (_saving) return;
    setState(() => _saving = true);

    try {
      final created = await ref.read(tasksProvider.notifier).createTask(
            CreateTaskInput(
              title: title,
              notes: _notesController.text.trim(),
              priority: _priority,
              kind: _kind,
              dueDate: _dueDate,
              dueTime: _dueTime,
              listId: _listId,
              columnId: widget.initialColumnId,
              tags: _tags,
              recurrence: _recurrence,
              subtasks: _subtasks,
            ),
          );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } catch (err) {
      if (!mounted) return;
      setState(() => _saving = false);
      showPlannerErrorSnackBar(context, err, fallback: 'Could not save task.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(financeThemeModeProvider);
    final financeTheme = FinanceTheme.build(
      themeMode == ThemeMode.dark ? Brightness.dark : Brightness.light,
    );
    final bundle = ref.watch(plannerListsProvider).valueOrNull;

    return Theme(
      data: financeTheme,
      child: Builder(
        builder: (themedCtx) {
          final c = FinanceColors.of(themedCtx);
          return Scaffold(
            backgroundColor: c.canvasBg,
            appBar: AppBar(
              backgroundColor: c.canvasBg,
              surfaceTintColor: Colors.transparent,
              leading: IconButton(
                onPressed: () => Navigator.of(themedCtx).pop(),
                icon: Icon(LucideIcons.x, size: 20, color: c.textPrimary),
                tooltip: 'Close',
                constraints:
                    const BoxConstraints(minWidth: 48, minHeight: 48),
              ),
              title: Text(
                _kind == 'NOTE' ? 'New Note' : 'New Task',
                style: FinanceTypography.display(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: BoardButton(
                    label: 'Save',
                    height: 38,
                    loading: _saving,
                    onPressed: _saving ? null : _save,
                  ),
                ),
              ],
            ),
            body: SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  FinanceGlassCard(
                    borderRadius: 18,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _titleController,
                          autofocus: true,
                          style: FinanceTypography.display(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: c.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'What would you like to do?',
                            hintStyle: TextStyle(color: c.textTertiary),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                        Divider(color: c.separator, height: 16),
                        TextField(
                          controller: _notesController,
                          maxLines: 5,
                          minLines: 3,
                          style: TextStyle(fontSize: 14, color: c.textPrimary),
                          decoration: InputDecoration(
                            hintText: 'Notes or description...',
                            hintStyle: TextStyle(color: c.textTertiary),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FinanceGlassCard(
                    borderRadius: 18,
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        ListTile(
                          minTileHeight: 48,
                          leading: Icon(
                            LucideIcons.calendar,
                            size: 18,
                            color: c.accent,
                          ),
                          title: Text(
                            'Due Date',
                            style: TextStyle(fontSize: 14, color: c.textPrimary),
                          ),
                          trailing: Text(
                            _dueDate != null
                                ? DateFormat('EEE, MMM d').format(
                                    tryParseIsoDay(_dueDate) ?? DateTime.now(),
                                  )
                                : 'None',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _dueDate != null ? c.accent : c.textTertiary,
                            ),
                          ),
                          onTap: _pickDate,
                        ),
                        Divider(height: 1, indent: 52, color: c.separator),
                        ListTile(
                          minTileHeight: 48,
                          leading: Icon(
                            LucideIcons.clock,
                            size: 18,
                            color: c.textSecondary,
                          ),
                          title: Text(
                            'Due Time',
                            style: TextStyle(fontSize: 14, color: c.textPrimary),
                          ),
                          trailing: Text(
                            _dueTime ?? 'None',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _dueTime != null ? c.accent : c.textTertiary,
                            ),
                          ),
                          onTap: _pickTime,
                        ),
                        Divider(height: 1, indent: 52, color: c.separator),
                        ListTile(
                          minTileHeight: 48,
                          leading: Icon(
                            LucideIcons.repeat,
                            size: 18,
                            color: c.textSecondary,
                          ),
                          title: Text(
                            'Repeat',
                            style: TextStyle(fontSize: 14, color: c.textPrimary),
                          ),
                          trailing: DropdownButton<String>(
                            value: _recurrence,
                            underline: const SizedBox.shrink(),
                            dropdownColor: c.bgPrimary,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: c.textPrimary,
                            ),
                            items: _recurrenceOptions
                                .map(
                                  (opt) => DropdownMenuItem(
                                    value: opt.$1,
                                    child: Text(opt.$2),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              if (val != null) setState(() => _recurrence = val);
                            },
                          ),
                        ),
                        if (bundle != null) ...[
                          Divider(height: 1, indent: 52, color: c.separator),
                          ListTile(
                            minTileHeight: 48,
                            leading: Icon(
                              LucideIcons.inbox,
                              size: 18,
                              color: c.textSecondary,
                            ),
                            title: Text(
                              'List',
                              style: TextStyle(
                                fontSize: 14,
                                color: c.textPrimary,
                              ),
                            ),
                            trailing: DropdownButton<String?>(
                              value: _listId ?? bundle.inboxId,
                              underline: const SizedBox.shrink(),
                              dropdownColor: c.bgPrimary,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                              items: bundle.lists
                                  .map(
                                    (l) => DropdownMenuItem<String?>(
                                      value: l.id,
                                      child: Text(l.name),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) => setState(() => _listId = val),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FinanceGlassCard(
                    borderRadius: 18,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Priority',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final entry in [
                              (PriorityLevel.urgent, 'High'),
                              (PriorityLevel.high, 'Medium'),
                              (PriorityLevel.low, 'Low'),
                              (PriorityLevel.none, 'None'),
                            ])
                              ChoiceChip(
                                selected: _priority == entry.$1,
                                label: Text(entry.$2),
                                avatar: Icon(
                                  LucideIcons.flag,
                                  size: 14,
                                  color: tickTickPriorityColor(entry.$1),
                                ),
                                selectedColor: tickTickPriorityColor(entry.$1)
                                    .withValues(alpha: 0.18),
                                backgroundColor: c.bgTertiary,
                                labelStyle: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: c.textPrimary,
                                ),
                                onSelected: (_) =>
                                    setState(() => _priority = entry.$1),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  FinanceGlassCard(
                    borderRadius: 18,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Subtasks',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (var i = 0; i < _subtasks.length; i++)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              LucideIcons.square,
                              size: 16,
                              color: c.textTertiary,
                            ),
                            title: Text(
                              _subtasks[i],
                              style: TextStyle(
                                fontSize: 14,
                                color: c.textPrimary,
                              ),
                            ),
                            trailing: IconButton(
                              icon: Icon(
                                LucideIcons.x,
                                size: 16,
                                color: c.textTertiary,
                              ),
                              onPressed: () =>
                                  setState(() => _subtasks.removeAt(i)),
                            ),
                          ),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _subtaskController,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: c.textPrimary,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Add a subtask...',
                                  hintStyle: TextStyle(color: c.textTertiary),
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                ),
                                onSubmitted: (val) {
                                  final trimmed = val.trim();
                                  if (trimmed.isEmpty) return;
                                  setState(() {
                                    _subtasks.add(trimmed);
                                    _subtaskController.clear();
                                  });
                                },
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                LucideIcons.plus,
                                size: 18,
                                color: c.accent,
                              ),
                              onPressed: () {
                                final trimmed = _subtaskController.text.trim();
                                if (trimmed.isEmpty) return;
                                setState(() {
                                  _subtasks.add(trimmed);
                                  _subtaskController.clear();
                                });
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

