import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../models/planner_enums.dart';
import '../models/quick_add_option.dart';
import '../models/task.dart';
import '../models/task_list.dart';
import '../providers/planner_providers.dart';
import '../providers/quick_add_options_provider.dart';
import '../screens/quick_add_settings_screen.dart';
import '../services/planner_api_service.dart';
import '../widgets/planner_ui_helpers.dart';

/// Modal bottom sheet for quickly creating a Planner [Task] or [Note],
/// styled with the Finance Design System, non-focus-stealing anchored popovers,
/// live speech-to-text voice notes, gallery/camera/URL image upload, and templates.
part 'quick_add/quick_add_primitives.dart';
part 'quick_add/tag_picker_sheet.dart';
part 'quick_add/subtasks_quick_sheet.dart';
part 'quick_add/image_attachment_dialog.dart';
part 'quick_add/full_screen_create_task_page.dart';

class QuickAddTaskSheet extends ConsumerStatefulWidget {
  const QuickAddTaskSheet({
    super.key,
    this.initialPriority,
    this.initialDueDate,
    this.initialListId,
    this.initialColumnId,
    this.startVoiceImmediately = false,
  });

  final PriorityLevel? initialPriority;
  final String? initialDueDate;
  final String? initialListId;
  final String? initialColumnId;
  final bool startVoiceImmediately;

  static Future<Task?> show(
    BuildContext context, {
    PriorityLevel? initialPriority,
    String? initialDueDate,
    String? initialListId,
    String? initialColumnId,
    bool startVoiceImmediately = false,
  }) {
    return showModalBottomSheet<Task>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.48),
      builder: (ctx) => Theme(
        data: Theme.of(context),
        child: QuickAddTaskSheet(
          initialPriority: initialPriority,
          initialDueDate: initialDueDate,
          initialListId: initialListId,
          initialColumnId: initialColumnId,
          startVoiceImmediately: startVoiceImmediately,
        ),
      ),
    );
  }

  @override
  ConsumerState<QuickAddTaskSheet> createState() => _QuickAddTaskSheetState();
}

class _QuickAddTaskSheetState extends ConsumerState<QuickAddTaskSheet> {
  final _titleController = TextEditingController();
  final _titleFocusNode = FocusNode();

  final Map<QuickAddOptionId, GlobalKey> _optionKeys = {
    for (final opt in QuickAddOptionId.values) opt: GlobalKey(),
  };
  final Map<QuickAddOptionId, LayerLink> _optionLinks = {
    for (final opt in QuickAddOptionId.values) opt: LayerLink(),
  };
  final GlobalKey _moreButtonKey = GlobalKey();
  final LayerLink _moreButtonLink = LayerLink();

  OverlayEntry? _activePopover;

  // Voice Note (speech_to_text)
  final SpeechToText _speech = SpeechToText();
  bool _speechInitialized = false;
  bool _isListening = false;
  String _voicePrefix = '';
  String _voiceError = '';
  int _voiceSeconds = 0;
  Timer? _voiceTimer;

  late PriorityLevel _priority;
  String? _dueDate;
  String? _dueTime;
  String? _selectedListId;
  String? _selectedColumnId;
  String _kind = 'TEXT';
  String _notes = '';
  String _recurrence = 'none';
  final List<String> _tags = [];
  final List<String> _subtasks = [];
  String? _attachedImageUrl;
  String? _attachedImageCaption;

  bool _isSubmitting = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _priority = widget.initialPriority ?? PriorityLevel.none;
    _selectedColumnId = widget.initialColumnId;

    final activeListId = ref.read(selectedListIdProvider);
    final smartView = ref.read(selectedSmartViewProvider);
    final selectedDate = ref.read(selectedPlannerDateProvider);
    final bundle = ref.read(plannerListsProvider).valueOrNull;

    _selectedListId = widget.initialListId ?? activeListId ?? bundle?.inboxId;

    if (widget.initialDueDate != null) {
      _dueDate = widget.initialDueDate;
    } else if (selectedDate != null) {
      _dueDate = selectedDate;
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

    _titleController.addListener(_onTitleChanged);

    if (widget.startVoiceImmediately) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _toggleVoiceInput();
      });
    }
  }

  void _onTitleChanged() {
    if (!mounted) return;
    if (_errorText != null && _titleController.text.trim().isNotEmpty) {
      setState(() => _errorText = null);
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _dismissPopover();
    _voiceTimer?.cancel();
    try {
      if (_isListening) {
        _speech.stop();
      }
    } catch (_) {}
    _titleController.removeListener(_onTitleChanged);
    _titleController.dispose();
    _titleFocusNode.dispose();
    super.dispose();
  }

  void _dismissPopover() {
    _activePopover?.remove();
    _activePopover = null;
  }

  void _restoreTitleFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _titleFocusNode.requestFocus();
      }
    });
  }

  // ── Voice Note Dictation ────────────────────────────────────────────

  Future<void> _toggleVoiceInput() async {
    _dismissPopover();
    HapticFeedback.selectionClick();
    if (_isListening) {
      await _stopVoiceInput();
    } else {
      await _startVoiceInput();
    }
  }

  Future<void> _startVoiceInput() async {
    setState(() {
      _voiceError = '';
    });

    try {
      if (!_speechInitialized) {
        _speechInitialized = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            if (status == 'done' || status == 'notListening') {
              _stopVoiceTimerAndState();
            }
          },
          onError: (err) {
            if (!mounted) return;
            _stopVoiceTimerAndState();
            setState(() {
              _voiceError = err.errorMsg.isNotEmpty
                  ? 'Voice error: ${err.errorMsg}'
                  : 'Could not capture voice input.';
            });
          },
        );
      }

      if (!_speechInitialized) {
        if (!mounted) return;
        setState(() {
          _voiceError =
              'Microphone permission or speech service unavailable on this device.';
        });
        return;
      }

      _voicePrefix = _titleController.text.trimRight();
      _voiceSeconds = 0;
      _voiceTimer?.cancel();
      _voiceTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted && _isListening) {
          setState(() => _voiceSeconds++);
        }
      });

      setState(() => _isListening = true);

      await _speech.listen(
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
        ),
        onResult: (result) {
          if (!mounted) return;
          final spoken = result.recognizedWords.trim();
          if (spoken.isNotEmpty) {
            final combined =
                _voicePrefix.isEmpty ? spoken : '$_voicePrefix $spoken';
            _titleController.value = TextEditingValue(
              text: combined,
              selection: TextSelection.collapsed(offset: combined.length),
            );
          }
          if (result.finalResult) {
            _stopVoiceTimerAndState();
          }
        },
      );
    } on MissingPluginException {
      if (!mounted) return;
      _stopVoiceTimerAndState();
      setState(() {
        _voiceError = 'Voice dictation requires a physical device or emulator.';
      });
    } catch (e) {
      if (!mounted) return;
      _stopVoiceTimerAndState();
      setState(() {
        _voiceError = 'Could not start voice note. Check microphone access.';
      });
    }
  }

  Future<void> _stopVoiceInput({bool cancel = false}) async {
    try {
      if (cancel) {
        await _speech.cancel();
        if (mounted) {
          _titleController.value = TextEditingValue(
            text: _voicePrefix,
            selection: TextSelection.collapsed(offset: _voicePrefix.length),
          );
        }
      } else {
        await _speech.stop();
      }
    } catch (_) {}
    _stopVoiceTimerAndState();
    _restoreTitleFocus();
  }

  void _stopVoiceTimerAndState() {
    _voiceTimer?.cancel();
    _voiceTimer = null;
    if (mounted && _isListening) {
      setState(() => _isListening = false);
    }
  }

  String _composeNotes() {
    final buffer = StringBuffer();
    if (_notes.trim().isNotEmpty) {
      buffer.write(_notes.trim());
    }
    if (_attachedImageUrl != null && _attachedImageUrl!.isNotEmpty) {
      if (buffer.isNotEmpty) buffer.write('\n\n');
      final safeAlt = (_attachedImageCaption ?? 'Image')
          .replaceAll('[', '')
          .replaceAll(']', '')
          .trim();
      buffer.write(
        '![${safeAlt.isEmpty ? 'Image' : safeAlt}]($_attachedImageUrl)',
      );
    }
    return buffer.toString();
  }

  Future<void> _submit() async {
    _dismissPopover();
    if (_isListening) {
      await _stopVoiceInput();
    }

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
      final composedNotes = _composeNotes();
      final created = await ref.read(tasksProvider.notifier).createTask(
            CreateTaskInput(
              title: title,
              priority: _priority,
              kind: _kind,
              dueDate: _dueDate,
              dueTime: _dueTime,
              listId: _selectedListId,
              columnId: _selectedColumnId,
              tags: List<String>.from(_tags),
              notes: composedNotes.isNotEmpty ? composedNotes : null,
              recurrence: _recurrence,
              subtasks: List<String>.from(_subtasks),
            ),
          );
      if (!mounted) return;
      HapticFeedback.lightImpact();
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

  /// Non-focus-stealing anchored popover using `OverlayEntry` + `CompositedTransformFollower`.
  /// Keeps `_titleFocusNode` focused so the soft keyboard NEVER disappears!
  Future<void> _showAnchoredMenu({
    required GlobalKey anchorKey,
    required LayerLink link,
    required double width,
    required WidgetBuilder contentBuilder,
  }) async {
    _dismissPopover();

    final overlay = Overlay.of(context, rootOverlay: true);
    final c = FinanceColors.of(context);
    final media = MediaQuery.of(context);
    final renderBox = anchorKey.currentContext?.findRenderObject() as RenderBox?;

    double dxOffset = 0;
    bool openAbove = true;
    double maxHeight = (media.size.height * 0.65).clamp(180.0, 440.0);

    if (renderBox != null && renderBox.attached) {
      final pos = renderBox.localToGlobal(Offset.zero);
      final size = renderBox.size;
      final anchorCenterX = pos.dx + size.width / 2;
      final desiredLeft = anchorCenterX - width / 2;
      final clampedLeft =
          desiredLeft.clamp(12.0, media.size.width - width - 12.0);
      dxOffset = clampedLeft - desiredLeft;

      final availableAbove = pos.dy - media.padding.top - 12.0;
      final availableBelow = media.size.height -
          (pos.dy + size.height) -
          media.viewInsets.bottom -
          12.0;
      openAbove = availableAbove >= 220.0 || availableAbove >= availableBelow;
      final availableSpace = openAbove ? availableAbove : availableBelow;
      if (availableSpace > 120) {
        maxHeight = availableSpace.clamp(120.0, 440.0);
      }
    }

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayCtx) {
        return Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              // Dismiss barrier without stealing FocusNode from TextField
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _dismissPopover,
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                child: CompositedTransformFollower(
                  link: link,
                  showWhenUnlinked: false,
                  targetAnchor:
                      openAbove ? Alignment.topCenter : Alignment.bottomCenter,
                  followerAnchor:
                      openAbove ? Alignment.bottomCenter : Alignment.topCenter,
                  offset: Offset(dxOffset, openAbove ? -8 : 8),
                  child: _PopoverRevealBox(
                    width: width,
                    maxHeight: maxHeight,
                    c: c,
                    child: SingleChildScrollView(
                      child: contentBuilder(overlayCtx),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    _activePopover = entry;
    overlay.insert(entry);
  }

  Future<void> _openDateMenu() async {
    final anchorKey = _optionKeys[QuickAddOptionId.date] ?? _moreButtonKey;
    final link = _optionLinks[QuickAddOptionId.date] ?? _moreButtonLink;
    final c = FinanceColors.of(context);
    final now = DateTime.now();
    final todayIso = PlannerApiService.formatTodayIso(now);
    final tomorrowIso =
        PlannerApiService.formatTodayIso(now.add(const Duration(days: 1)));
    final nextWeekIso =
        PlannerApiService.formatTodayIso(now.add(const Duration(days: 7)));

    await _showAnchoredMenu(
      anchorKey: anchorKey,
      link: link,
      width: 215,
      contentBuilder: (_) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PopoverMenuRow(
              icon: LucideIcons.sun,
              iconColor: c.accent,
              label: 'Today',
              selected: _dueDate == todayIso,
              c: c,
              onTap: () {
                setState(() => _dueDate = todayIso);
                _dismissPopover();
              },
            ),
            _PopoverMenuRow(
              icon: LucideIcons.sunrise,
              iconColor: c.amber,
              label: 'Tomorrow',
              selected: _dueDate == tomorrowIso,
              c: c,
              onTap: () {
                setState(() => _dueDate = tomorrowIso);
                _dismissPopover();
              },
            ),
            _PopoverMenuRow(
              icon: LucideIcons.calendarDays,
              iconColor: c.indigo,
              label: 'Next Week',
              selected: _dueDate == nextWeekIso,
              c: c,
              onTap: () {
                setState(() => _dueDate = nextWeekIso);
                _dismissPopover();
              },
            ),
            _PopoverMenuRow(
              icon: LucideIcons.calendar,
              iconColor: c.textSecondary,
              label: 'Pick Date',
              selected: false,
              c: c,
              onTap: () {
                _dismissPopover();
                _pickCustomDate();
              },
            ),
            if (_dueDate != null) ...[
              Divider(height: 1, color: c.separator),
              _PopoverMenuRow(
                icon: LucideIcons.x,
                iconColor: c.textTertiary,
                label: 'Clear Date',
                selected: false,
                c: c,
                onTap: () {
                  setState(() => _dueDate = null);
                  _dismissPopover();
                },
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final initial = tryParseIsoDay(_dueDate) ?? now;
    final c = FinanceColors.of(context);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 10),
      builder: (context, child) {
        return Theme(
          data: FinanceTheme.build(c.brightness),
          child: child!,
        );
      },
    );
    _restoreTitleFocus();
    if (picked == null || !mounted) return;
    setState(() {
      _dueDate = PlannerApiService.formatTodayIso(picked);
    });
  }

  Future<void> _pickDueTime() async {
    _dismissPopover();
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
    _restoreTitleFocus();
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    setState(() => _dueTime = '$hh:$mm');
  }

  /// Anchored 4-row Priority Popover Menu right above the Flag icon without hiding keyboard.
  Future<void> _openPriorityMenu() async {
    final anchorKey = _optionKeys[QuickAddOptionId.priority] ?? _moreButtonKey;
    final link = _optionLinks[QuickAddOptionId.priority] ?? _moreButtonLink;
    final c = FinanceColors.of(context);

    const rows = [
      (
        level: PriorityLevel.urgent,
        label: 'High Priority',
        color: PlannerPalette.priorityHigh,
      ),
      (
        level: PriorityLevel.high,
        label: 'Medium Priority',
        color: PlannerPalette.priorityMedium,
      ),
      (
        level: PriorityLevel.low,
        label: 'Low Priority',
        color: PlannerPalette.priorityLow,
      ),
      (
        level: PriorityLevel.none,
        label: 'No Priority',
        color: PlannerPalette.priorityNone,
      ),
    ];

    await _showAnchoredMenu(
      anchorKey: anchorKey,
      link: link,
      width: 210,
      contentBuilder: (_) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final row in rows)
              _PopoverMenuRow(
                icon: LucideIcons.flag,
                iconColor: row.color,
                label: row.label,
                selected: _priority == row.level,
                c: c,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _priority = row.level);
                  _dismissPopover();
                },
              ),
          ],
        );
      },
    );
  }

  Future<void> _openRepeatMenu() async {
    final anchorKey = _optionKeys[QuickAddOptionId.repeat] ?? _moreButtonKey;
    final link = _optionLinks[QuickAddOptionId.repeat] ?? _moreButtonLink;
    final c = FinanceColors.of(context);

    const rules = [
      ('none', 'No Repeat'),
      ('daily', 'Daily'),
      ('weekdays', 'Weekdays'),
      ('weekly', 'Weekly'),
      ('monthly', 'Monthly'),
      ('yearly', 'Yearly'),
    ];

    await _showAnchoredMenu(
      anchorKey: anchorKey,
      link: link,
      width: 195,
      contentBuilder: (_) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final r in rules)
              _PopoverMenuRow(
                icon: LucideIcons.repeat,
                iconColor: _recurrence == r.$1 ? c.accent : c.textSecondary,
                label: r.$2,
                selected: _recurrence == r.$1,
                c: c,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _recurrence = r.$1);
                  _dismissPopover();
                },
              ),
          ],
        );
      },
    );
  }

  Future<void> _openTagPicker() async {
    _dismissPopover();
    final c = FinanceColors.of(context);
    final existingTasks = ref.read(tasksProvider).valueOrNull ?? const <Task>[];
    final knownTags = <String>{
      ..._tags,
      for (final task in existingTasks) ...task.tags,
    }.toList()
      ..sort();

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: c.bgFull,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _TagPickerSheet(
        c: c,
        initialKnownTags: knownTags,
        selectedTags: _tags,
        onToggleTag: (tag, selected) {
          if (!mounted) return;
          setState(() {
            if (selected) {
              if (!_tags.contains(tag)) _tags.add(tag);
            } else {
              _tags.remove(tag);
            }
          });
        },
      ),
    );
    _restoreTitleFocus();
  }

  Future<void> _openSubtaskAdder() async {
    _dismissPopover();
    final c = FinanceColors.of(context);
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: c.bgFull,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SubtasksQuickSheet(
        c: c,
        subtasks: _subtasks,
        onChanged: (next) {
          if (!mounted) return;
          setState(() {
            _subtasks
              ..clear()
              ..addAll(next);
          });
        },
      ),
    );
    _restoreTitleFocus();
  }

  Future<void> _openListPicker() async {
    final anchorKey = _optionKeys[QuickAddOptionId.list] ?? _moreButtonKey;
    final link = _optionLinks[QuickAddOptionId.list] ?? _moreButtonLink;
    final c = FinanceColors.of(context);
    final bundle = ref.read(plannerListsProvider).valueOrNull;
    final lists = bundle?.lists ?? const <TaskList>[];
    final inboxId = bundle?.inboxId;

    // Open as anchored non-focus-stealing menu so keyboard stays open!
    await _showAnchoredMenu(
      anchorKey: anchorKey,
      link: link,
      width: 230,
      contentBuilder: (_) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _PopoverMenuRow(
              icon: LucideIcons.inbox,
              iconColor: c.sky,
              label: 'Inbox',
              selected: _selectedListId == null ||
                  _selectedListId == inboxId ||
                  _selectedListId == 'inbox',
              c: c,
              onTap: () {
                setState(() {
                  if (_selectedListId != inboxId) _selectedColumnId = null;
                  _selectedListId = inboxId;
                });
                _dismissPopover();
              },
            ),
            for (final list in lists.where((l) => !l.isInbox))
              _PopoverMenuRow(
                icon: LucideIcons.circleDot,
                iconColor: parseHexColor(list.color),
                label: list.name,
                selected: _selectedListId == list.id,
                c: c,
                onTap: () {
                  setState(() {
                    if (_selectedListId != list.id) _selectedColumnId = null;
                    _selectedListId = list.id;
                  });
                  _dismissPopover();
                },
              ),
          ],
        );
      },
    );
  }

  /// Functional Image attachment dialog: Gallery upload, Camera capture, or Image URL.
  Future<void> _openImageAttachmentDialog() async {
    _dismissPopover();
    final c = FinanceColors.of(context);
    await showDialog<void>(
      context: context,
      builder: (_) => _ImageAttachmentDialog(
        c: c,
        initialUrl: _attachedImageUrl,
        initialCaption: _attachedImageCaption,
        onUploadBytes: (bytes, filename, mimeType) => ref
            .read(plannerApiServiceProvider)
            .uploadPlannerImage(
              bytes: bytes,
              filename: filename,
              mimeType: mimeType,
            ),
        onRemove: () {
          if (!mounted) return;
          setState(() {
            _attachedImageUrl = null;
            _attachedImageCaption = null;
          });
        },
        onAttach: (url, caption) {
          if (!mounted) return;
          setState(() {
            _attachedImageUrl = url;
            _attachedImageCaption = caption;
          });
        },
      ),
    );
    _restoreTitleFocus();
  }

  Future<void> _openTemplatePicker() async {
    _dismissPopover();
    final c = FinanceColors.of(context);
    final templates = ref.read(quickAddOptionsProvider).allTemplates;

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: c.bgFull,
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
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Templates',
                          style: FinanceTypography.display(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _openSettingsScreen();
                        },
                        icon: Icon(LucideIcons.plus, size: 15, color: c.accent),
                        label: Text(
                          'Manage',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: c.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final tpl in templates)
                        ListTile(
                          minTileHeight: 54,
                          leading: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: tickTickPriorityColor(tpl.priority)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              LucideIcons.layoutTemplate,
                              size: 17,
                              color: tickTickPriorityColor(tpl.priority),
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  tpl.name,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                              if (tpl.isCustom)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.accentSoft,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Custom',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: c.accent,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          subtitle: Text(
                            '${tpl.subtasks.length} subtasks · ${tpl.tags.map((t) => '#$t').join(' ')}',
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                            ),
                          ),
                          onTap: () {
                            setState(() {
                              if (_titleController.text.trim().isEmpty &&
                                  tpl.title.isNotEmpty) {
                                _titleController.text = tpl.title;
                                _titleController.selection =
                                    TextSelection.fromPosition(
                                  TextPosition(
                                    offset: _titleController.text.length,
                                  ),
                                );
                              }
                              _priority = tpl.priority;
                              for (final tag in tpl.tags) {
                                if (!_tags.contains(tag)) _tags.add(tag);
                              }
                              if (_notes.trim().isEmpty) {
                                _notes = tpl.notes;
                              }
                              if (tpl.subtasks.isNotEmpty) {
                                _subtasks
                                  ..clear()
                                  ..addAll(tpl.subtasks);
                              }
                            });
                            Navigator.of(sheetContext).pop();
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    _restoreTitleFocus();
  }

  void _toggleConvertToNote() {
    HapticFeedback.selectionClick();
    setState(() {
      _kind = _kind == 'NOTE' ? 'TEXT' : 'NOTE';
    });
  }

  Future<void> _openFullScreenEditor() async {
    _dismissPopover();
    final created = await Navigator.of(context).push<Task>(
      MaterialPageRoute<Task>(
        fullscreenDialog: true,
        builder: (_) => _FullScreenCreateTaskPage(
          initialTitle: _titleController.text,
          initialNotes: _composeNotes(),
          initialPriority: _priority,
          initialDueDate: _dueDate,
          initialDueTime: _dueTime,
          initialListId: _selectedListId,
          initialColumnId: _selectedColumnId,
          initialKind: _kind,
          initialRecurrence: _recurrence,
          initialTags: List<String>.from(_tags),
          initialSubtasks: List<String>.from(_subtasks),
        ),
      ),
    );
    if (created != null && mounted) {
      Navigator.of(context).pop(created);
    } else {
      _restoreTitleFocus();
    }
  }

  Future<void> _openSettingsScreen() async {
    _dismissPopover();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const QuickAddSettingsScreen(),
      ),
    );
    _restoreTitleFocus();
  }

  /// Anchored More (`•••`) Popover Menu opened directly above `...` without hiding keyboard.
  Future<void> _openMoreMenu() async {
    final c = FinanceColors.of(context);
    final isNote = _kind == 'NOTE';
    final moreOptions = ref.read(quickAddOptionsProvider).moreOptions;

    await _showAnchoredMenu(
      anchorKey: _moreButtonKey,
      link: _moreButtonLink,
      width: 220,
      contentBuilder: (_) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final opt in moreOptions)
              _PopoverMenuRow(
                icon: opt.icon,
                iconColor: switch (opt) {
                  QuickAddOptionId.image =>
                    _attachedImageUrl != null ? c.accent : c.textSecondary,
                  QuickAddOptionId.convertNote =>
                    isNote ? c.accent : c.textSecondary,
                  QuickAddOptionId.voice =>
                    _isListening ? c.rose : c.textSecondary,
                  QuickAddOptionId.time =>
                    _dueTime != null ? c.accent : c.textSecondary,
                  QuickAddOptionId.repeat =>
                    _recurrence != 'none' ? c.accent : c.textSecondary,
                  QuickAddOptionId.subtask =>
                    _subtasks.isNotEmpty ? c.accent : c.textSecondary,
                  _ => c.textSecondary,
                },
                label: opt == QuickAddOptionId.convertNote
                    ? (isNote ? 'Convert to Task' : 'Convert to Note')
                    : opt.label,
                selected: switch (opt) {
                  QuickAddOptionId.image => _attachedImageUrl != null,
                  QuickAddOptionId.convertNote => isNote,
                  QuickAddOptionId.time => _dueTime != null,
                  QuickAddOptionId.repeat => _recurrence != 'none',
                  QuickAddOptionId.subtask => _subtasks.isNotEmpty,
                  QuickAddOptionId.voice => _isListening,
                  _ => false,
                },
                c: c,
                onTap: () {
                  _dismissPopover();
                  _handleOptionTap(opt);
                },
              ),
            Divider(height: 1, color: c.separator),
            _PopoverMenuRow(
              icon: LucideIcons.settings,
              iconColor: c.accent,
              label: 'Settings',
              selected: false,
              c: c,
              onTap: () {
                _dismissPopover();
                _openSettingsScreen();
              },
            ),
          ],
        );
      },
    );
  }

  void _handleOptionTap(QuickAddOptionId option) {
    switch (option) {
      case QuickAddOptionId.date:
        _openDateMenu();
      case QuickAddOptionId.priority:
        _openPriorityMenu();
      case QuickAddOptionId.tag:
        _openTagPicker();
      case QuickAddOptionId.list:
        _openListPicker();
      case QuickAddOptionId.image:
        _openImageAttachmentDialog();
      case QuickAddOptionId.template:
        _openTemplatePicker();
      case QuickAddOptionId.convertNote:
        _toggleConvertToNote();
      case QuickAddOptionId.fullScreen:
        _openFullScreenEditor();
      case QuickAddOptionId.time:
        _pickDueTime();
      case QuickAddOptionId.repeat:
        _openRepeatMenu();
      case QuickAddOptionId.subtask:
        _openSubtaskAdder();
      case QuickAddOptionId.voice:
        _toggleVoiceInput();
    }
  }

  Widget _buildToolbarOption(
    QuickAddOptionId option,
    FinanceColors c,
    PlannerListsBundle? bundle,
  ) {
    final key = _optionKeys[option]!;
    final link = _optionLinks[option]!;

    Widget wrapTarget(Widget child) {
      return CompositedTransformTarget(
        link: link,
        child: KeyedSubtree(key: key, child: child),
      );
    }

    if (option == QuickAddOptionId.date) {
      final dateLabel = _dueDate != null
          ? formatDueDateDisplay(_dueDate, dueTime: _dueTime)
          : (_dueTime != null ? _dueTime : null);
      return wrapTarget(
        (dateLabel != null && dateLabel.isNotEmpty)
            ? Semantics(
                button: true,
                label: 'Due date: $dateLabel',
                child: InkWell(
                  onTap: _openDateMenu,
                  borderRadius: BorderRadius.circular(10),
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(minWidth: 44, minHeight: 44),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: c.accent.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              LucideIcons.calendar,
                              size: 14,
                              color: c.accent,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              dateLabel,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: c.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : _ToolbarIconButton(
                icon: LucideIcons.calendar,
                color: c.textSecondary,
                tooltip: 'Set due date',
                onTap: _openDateMenu,
              ),
      );
    }

    if (option == QuickAddOptionId.priority) {
      final flagColor = _priority == PriorityLevel.none
          ? c.textSecondary
          : tickTickPriorityColor(_priority);
      return wrapTarget(
        _ToolbarIconButton(
          icon: LucideIcons.flag,
          color: flagColor,
          tooltip: 'Priority: ${_priority.label}',
          onTap: _openPriorityMenu,
        ),
      );
    }

    if (option == QuickAddOptionId.tag) {
      return wrapTarget(
        _ToolbarIconButton(
          icon: LucideIcons.tag,
          color: _tags.isNotEmpty ? c.accent : c.textSecondary,
          tooltip: _tags.isEmpty ? 'Add tags' : 'Tags (${_tags.length})',
          onTap: _openTagPicker,
        ),
      );
    }

    if (option == QuickAddOptionId.list) {
      TaskList? selectedList;
      if (bundle != null && _selectedListId != null) {
        for (final l in bundle.lists) {
          if (l.id == _selectedListId) {
            selectedList = l;
            break;
          }
        }
      }
      final isCustomList = selectedList != null && !selectedList.isInbox;
      return wrapTarget(
        _ToolbarIconButton(
          icon: LucideIcons.inbox,
          color:
              isCustomList ? parseHexColor(selectedList.color) : c.textSecondary,
          tooltip:
              isCustomList ? 'List: ${selectedList.name}' : 'List: Inbox',
          onTap: _openListPicker,
        ),
      );
    }

    final isActive = switch (option) {
      QuickAddOptionId.image => _attachedImageUrl != null,
      QuickAddOptionId.convertNote => _kind == 'NOTE',
      QuickAddOptionId.time => _dueTime != null,
      QuickAddOptionId.repeat => _recurrence != 'none',
      QuickAddOptionId.subtask => _subtasks.isNotEmpty,
      QuickAddOptionId.voice => _isListening,
      _ => false,
    };

    return wrapTarget(
      _ToolbarIconButton(
        icon: option.icon,
        color: option == QuickAddOptionId.voice && _isListening
            ? c.rose
            : isActive
                ? c.accent
                : c.textSecondary,
        tooltip: option.label,
        onTap: () => _handleOptionTap(option),
      ),
    );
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
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final optionsState = ref.watch(quickAddOptionsProvider);
    final bundle = ref.watch(plannerListsProvider).valueOrNull;
    final hasTitle = _titleController.text.trim().isNotEmpty;

    return Theme(
      data: financeTheme,
      child: Builder(
        builder: (themedCtx) {
          final c = FinanceColors.of(themedCtx);
          return Container(
            decoration: BoxDecoration(
              color: c.isDark ? c.bgSecondary : c.bgFull,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(26)),
              border: Border(
                top: BorderSide(
                  color: c.isDark
                      ? Colors.white.withValues(alpha: 0.18)
                      : c.separator,
                  width: 1.2,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.72 : 0.16),
                  blurRadius: 32,
                  offset: const Offset(0, -10),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 10, 14, bottomInset + 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4.5,
                        decoration: BoxDecoration(
                          color: c.isDark
                              ? Colors.white.withValues(alpha: 0.34)
                              : c.separator,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Active metadata chips (Note, Image, Recurrence, Subtasks, Tags)
                    if (_kind == 'NOTE' ||
                        _tags.isNotEmpty ||
                        _subtasks.isNotEmpty ||
                        _recurrence != 'none' ||
                        _attachedImageUrl != null) ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            if (_kind == 'NOTE')
                              _SheetBadge(
                                label: 'Note',
                                icon: LucideIcons.fileText,
                                color: c.accent,
                                onRemove: _toggleConvertToNote,
                              ),
                            if (_recurrence != 'none')
                              _SheetBadge(
                                label: _recurrence,
                                icon: LucideIcons.repeat,
                                color: c.teal,
                                onRemove: () =>
                                    setState(() => _recurrence = 'none'),
                              ),
                            if (_attachedImageUrl != null)
                              _SheetBadge(
                                label:
                                    _attachedImageCaption ?? 'Image attached',
                                icon: LucideIcons.image,
                                color: c.cyan,
                                onRemove: () => setState(() {
                                  _attachedImageUrl = null;
                                  _attachedImageCaption = null;
                                }),
                              ),
                            if (_subtasks.isNotEmpty)
                              _SheetBadge(
                                label: '${_subtasks.length} subtasks',
                                icon: LucideIcons.checkSquare,
                                color: c.emerald,
                                onTap: _openSubtaskAdder,
                              ),
                            for (final tag in _tags)
                              _SheetBadge(
                                label: '#$tag',
                                color: c.accent,
                                onRemove: () =>
                                    setState(() => _tags.remove(tag)),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],

                    // Live Voice Dictation Banner
                    if (_isListening) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: c.roseSoft,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: c.rose.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.mic, size: 16, color: c.rose),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Listening... ${_voiceSeconds ~/ 60}:${(_voiceSeconds % 60).toString().padLeft(2, '0')}',
                                style: FinanceTypography.mono(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: c.rose,
                                ),
                              ),
                            ),
                            TdPressable(
                              onTap: () => _stopVoiceInput(cancel: true),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                child: Text(
                                  'Cancel',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                            TdPressable(
                              onTap: () => _stopVoiceInput(),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: c.rose,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'Done',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (_voiceError.isNotEmpty) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: c.amberSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: c.amber.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              LucideIcons.alertCircle,
                              size: 15,
                              color: c.amber,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _voiceError,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => setState(() => _voiceError = ''),
                              child: Icon(
                                LucideIcons.x,
                                size: 14,
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Title Input
                    TextField(
                      controller: _titleController,
                      focusNode: _titleFocusNode,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _submit(),
                      style: FinanceTypography.body(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w500,
                        color: c.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'What would you like to do?',
                        hintStyle: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w400,
                          color: c.textTertiary,
                        ),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 8,
                        ),
                      ),
                    ),

                    if (_errorText != null) ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 6),
                        child: Text(
                          _errorText!,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: c.rose,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),

                    // Toolbar + Mic / Send
                    Row(
                      children: [
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final option in optionsState.activeOptions)
                                  _buildToolbarOption(option, c, bundle),
                                CompositedTransformTarget(
                                  link: _moreButtonLink,
                                  child: _ToolbarIconButton(
                                    key: _moreButtonKey,
                                    icon: LucideIcons.ellipsis,
                                    color: c.textSecondary,
                                    tooltip: 'More options',
                                    onTap: _openMoreMenu,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Voice button always available next to Send, or standalone when empty
                        if (hasTitle || _isSubmitting) ...[
                          _ToolbarIconButton(
                            icon: _isListening
                                ? LucideIcons.micOff
                                : LucideIcons.mic,
                            color: _isListening ? c.rose : c.textSecondary,
                            tooltip:
                                _isListening ? 'Stop voice note' : 'Voice note',
                            onTap: _toggleVoiceInput,
                          ),
                          Semantics(
                            button: true,
                            label: 'Send task',
                            child: InkWell(
                              onTap: _isSubmitting ? null : _submit,
                              borderRadius: BorderRadius.circular(22),
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: Center(
                                  child: Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [c.accent, c.accentHover],
                                      ),
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: _isSubmitting
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(
                                            LucideIcons.sendHorizontal,
                                            size: 16,
                                            color: Colors.white,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ] else
                          _ToolbarIconButton(
                            icon: _isListening
                                ? LucideIcons.micOff
                                : LucideIcons.mic,
                            color: _isListening ? c.rose : c.accent,
                            tooltip: 'Voice note',
                            onTap: _toggleVoiceInput,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

