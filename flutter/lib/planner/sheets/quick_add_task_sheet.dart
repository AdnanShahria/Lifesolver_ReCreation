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

class _PopoverRevealBox extends StatefulWidget {
  const _PopoverRevealBox({
    required this.width,
    required this.maxHeight,
    required this.c,
    required this.child,
  });

  final double width;
  final double maxHeight;
  final FinanceColors c;
  final Widget child;

  @override
  State<_PopoverRevealBox> createState() => _PopoverRevealBoxState();
}

class _PopoverRevealBoxState extends State<_PopoverRevealBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 170),
    );
    final curved = CurvedAnimation(
      parent: _ctrl,
      curve: const Cubic(0.16, 1, 0.3, 1),
    );
    _fade = curved;
    _scale = Tween<double>(begin: 0.94, end: 1.0).animate(curved);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return FadeTransition(
      opacity: _fade,
      child: ScaleTransition(
        scale: _scale,
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: widget.width,
            minWidth: widget.width,
            maxHeight: widget.maxHeight,
          ),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.bgPrimary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.borderButton),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.55 : 0.14),
                  blurRadius: 22,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    super.key,
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Icon(icon, size: 20, color: color),
            ),
          ),
        ),
      ),
    );
  }
}

class _PopoverMenuRow extends StatelessWidget {
  const _PopoverMenuRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.selected,
    required this.c,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final bool selected;
  final FinanceColors c;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 38),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? c.bgSecondary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: c.textPrimary,
                  ),
                ),
              ),
              if (selected)
                Icon(
                  LucideIcons.check,
                  size: 14,
                  color: c.accent,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SheetBadge extends StatelessWidget {
  const _SheetBadge({
    required this.label,
    required this.color,
    this.icon,
    this.onRemove,
    this.onTap,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            if (onRemove != null) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onRemove,
                child: Icon(LucideIcons.x, size: 12, color: color),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TagPickerSheet extends StatefulWidget {
  const _TagPickerSheet({
    required this.c,
    required this.initialKnownTags,
    required this.selectedTags,
    required this.onToggleTag,
  });

  final FinanceColors c;
  final List<String> initialKnownTags;
  final List<String> selectedTags;
  final void Function(String tag, bool selected) onToggleTag;

  @override
  State<_TagPickerSheet> createState() => _TagPickerSheetState();
}

class _TagPickerSheetState extends State<_TagPickerSheet> {
  final TextEditingController _controller = TextEditingController();
  late final List<String> _knownTags;
  late final Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _knownTags = List<String>.from(widget.initialKnownTags);
    _selected = Set<String>.from(widget.selectedTags);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _addTag(String raw) {
    final normalized = raw.trim().replaceFirst('#', '');
    if (normalized.isEmpty) return;
    setState(() {
      if (_selected.add(normalized)) {
        widget.onToggleTag(normalized, true);
      }
      if (!_knownTags.contains(normalized)) {
        _knownTags.add(normalized);
        _knownTags.sort();
      }
      _controller.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Tags',
              style: FinanceTypography.display(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: _addTag,
                    style: TextStyle(fontSize: 15, color: c.textPrimary),
                    decoration: const InputDecoration(
                      hintText: 'Add tag (e.g. deep-work)',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                BoardButton(
                  label: 'Add',
                  height: 44,
                  onPressed: () => _addTag(_controller.text),
                ),
              ],
            ),
            if (_knownTags.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _knownTags.map((tag) {
                  final active = _selected.contains(tag);
                  return FilterChip(
                    selected: active,
                    label: Text('#$tag'),
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                      color: active ? Colors.white : c.textPrimary,
                    ),
                    selectedColor: c.accent,
                    backgroundColor: c.bgTertiary,
                    side: BorderSide(
                      color: active ? c.accent : c.separator,
                    ),
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selected.add(tag);
                        } else {
                          _selected.remove(tag);
                        }
                      });
                      widget.onToggleTag(tag, selected);
                    },
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SubtasksQuickSheet extends StatefulWidget {
  const _SubtasksQuickSheet({
    required this.c,
    required this.subtasks,
    required this.onChanged,
  });

  final FinanceColors c;
  final List<String> subtasks;
  final ValueChanged<List<String>> onChanged;

  @override
  State<_SubtasksQuickSheet> createState() => _SubtasksQuickSheetState();
}

class _SubtasksQuickSheetState extends State<_SubtasksQuickSheet> {
  final _ctrl = TextEditingController();
  late final List<String> _items;

  @override
  void initState() {
    super.initState();
    _items = List<String>.from(widget.subtasks);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _add() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _items.add(text);
      _ctrl.clear();
    });
    widget.onChanged(_items);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Subtasks',
              style: FinanceTypography.display(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _add(),
                    decoration: const InputDecoration(
                      hintText: 'Add a checklist step...',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                BoardButton(
                  label: 'Add',
                  height: 44,
                  onPressed: _add,
                ),
              ],
            ),
            if (_items.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (var i = 0; i < _items.length; i++)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    LucideIcons.square,
                    size: 16,
                    color: c.textTertiary,
                  ),
                  title: Text(
                    _items[i],
                    style: TextStyle(fontSize: 14, color: c.textPrimary),
                  ),
                  trailing: IconButton(
                    icon: Icon(LucideIcons.x, size: 15, color: c.textTertiary),
                    onPressed: () {
                      setState(() => _items.removeAt(i));
                      widget.onChanged(_items);
                    },
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ImageAttachmentDialog extends StatefulWidget {
  const _ImageAttachmentDialog({
    required this.c,
    required this.initialUrl,
    required this.initialCaption,
    required this.onUploadBytes,
    required this.onRemove,
    required this.onAttach,
  });

  final FinanceColors c;
  final String? initialUrl;
  final String? initialCaption;
  final Future<String> Function(
    Uint8List bytes,
    String filename,
    String mimeType,
  ) onUploadBytes;
  final VoidCallback onRemove;
  final void Function(String url, String? caption) onAttach;

  @override
  State<_ImageAttachmentDialog> createState() => _ImageAttachmentDialogState();
}

class _ImageAttachmentDialogState extends State<_ImageAttachmentDialog> {
  late final TextEditingController _urlController;
  late final TextEditingController _captionController;
  final ImagePicker _picker = ImagePicker();
  bool _uploading = false;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(text: widget.initialUrl ?? '');
    _captionController =
        TextEditingController(text: widget.initialCaption ?? '');
  }

  @override
  void dispose() {
    _urlController.dispose();
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUpload(ImageSource source) async {
    setState(() {
      _validationError = null;
      _uploading = true;
    });

    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null) {
        if (mounted) setState(() => _uploading = false);
        return;
      }

      final bytes = await picked.readAsBytes();
      final name = picked.name.isNotEmpty ? picked.name : 'photo.jpg';
      final lower = name.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : lower.endsWith('.webp')
              ? 'image/webp'
              : 'image/jpeg';

      final url = await widget.onUploadBytes(bytes, name, mime);
      if (!mounted) return;
      _urlController.text = url;
      setState(() => _uploading = false);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _validationError = formatPlannerErrorMessage(
          err,
          fallback: 'Could not upload image.',
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return AlertDialog(
      backgroundColor: c.bgPrimary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.glassCardBorder),
      ),
      title: Text(
        'Attach Image',
        style: FinanceTypography.display(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: c.textPrimary,
        ),
      ),
      content: SizedBox(
        width: 320,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Gallery & Camera Upload Buttons
              Row(
                children: [
                  Expanded(
                    child: BoardButton(
                      label: _uploading ? 'Uploading...' : 'Gallery',
                      leadingIcon: LucideIcons.image,
                      variant: 'secondary',
                      height: 40,
                      onPressed: _uploading
                          ? null
                          : () => _pickAndUpload(ImageSource.gallery),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: BoardButton(
                      label: 'Camera',
                      leadingIcon: LucideIcons.camera,
                      variant: 'secondary',
                      height: 40,
                      onPressed: _uploading
                          ? null
                          : () => _pickAndUpload(ImageSource.camera),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _urlController,
                keyboardType: TextInputType.url,
                style: TextStyle(fontSize: 14, color: c.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Image URL (https://...)',
                  labelStyle: TextStyle(color: c.textSecondary),
                  errorText: _validationError,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _captionController,
                style: TextStyle(fontSize: 14, color: c.textPrimary),
                decoration: InputDecoration(
                  labelText: 'Caption (optional)',
                  labelStyle: TextStyle(color: c.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        if (widget.initialUrl != null)
          TextButton(
            onPressed: () {
              widget.onRemove();
              Navigator.of(context).pop();
            },
            child: Text(
              'Remove',
              style: TextStyle(color: c.rose),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
        ),
        FilledButton(
          onPressed: _uploading
              ? null
              : () {
                  final raw = _urlController.text.trim();
                  final uri = Uri.tryParse(raw);
                  final isValid = uri != null &&
                      (uri.scheme == 'https' || uri.scheme == 'http') &&
                      uri.host.isNotEmpty;
                  if (!isValid) {
                    setState(() {
                      _validationError =
                          'Enter a valid http:// or https:// image URL.';
                    });
                    return;
                  }
                  final caption = _captionController.text.trim();
                  widget.onAttach(
                    uri.toString(),
                    caption.isEmpty ? null : caption,
                  );
                  Navigator.of(context).pop();
                },
          style: FilledButton.styleFrom(
            backgroundColor: c.accent,
            foregroundColor: Colors.white,
          ),
          child: const Text('Attach'),
        ),
      ],
    );
  }
}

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
