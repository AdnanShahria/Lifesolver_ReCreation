import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../_core/offline/session_state_store.dart';
import '../../_core/responsive.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../../focus/widgets/study_focus_corner_prompt.dart';
import '../models/mind_enums.dart';
import '../models/note_item.dart';
import '../providers/mind_providers.dart';
import '../widgets/mind_tool_icons.dart';
import '../widgets/mind_ui_library.dart';
import '../widgets/multi_canvas_markers.dart';
import 'study_canvas_screen.dart';

/// Google Keep-inspired Quick Note & Checklist Editor styled in LifeSolver's
/// Finance Design System, with voice dictation, image upload, tags, color
/// accents, SM-2 flashcard creation, and one-tap upgrade to Saber Study Canvas.
class KeepNoteEditorScreen extends ConsumerStatefulWidget {
  const KeepNoteEditorScreen({super.key, required this.initialNote});

  final NoteItem initialNote;

  @override
  ConsumerState<KeepNoteEditorScreen> createState() =>
      _KeepNoteEditorScreenState();
}

class _KeepNoteEditorScreenState extends ConsumerState<KeepNoteEditorScreen>
    with WidgetsBindingObserver {
  static final _imageMdRegex = RegExp(r'!\[([^\]]*)\]\(([^)]+)\)');

  late NoteItem _note;
  late TextEditingController _titleCtrl;
  late TextEditingController _contentCtrl;
  late TextEditingController _subjectCtrl;
  final TextEditingController _newCheckItemCtrl = TextEditingController();
  final FocusNode _newCheckItemFocusNode = FocusNode();
  final TextEditingController _newTagCtrl = TextEditingController();

  final SpeechToText _speech = SpeechToText();
  final ImagePicker _imagePicker = ImagePicker();

  late List<ChecklistItem> _checklist;
  late List<String> _tags;
  late NoteType _noteType;
  late MindNoteColor _color;
  late bool _isPinned;
  late bool _isFavorite;
  late bool _isImportant;
  late bool _isArchived;
  String? _folderId;
  String? _aiSummary;
  String? _markedSnippet;

  bool _isListeningVoice = false;
  bool _isUploadingImage = false;
  bool _isSummarizing = false;
  bool _isSaving = false;
  bool _isDirty = false;
  double _noteZoom = 1.0;
  Timer? _autoSaveTimer;
  String _voicePrefix = '';
  ThemeMode? _previousThemeMode;

  Brightness? _cachedBrightness;
  ThemeData? _cachedTheme;

  ThemeData _resolveTheme(Brightness brightness) {
    if (_cachedTheme != null && _cachedBrightness == brightness) {
      return _cachedTheme!;
    }
    _cachedBrightness = brightness;
    _cachedTheme = FinanceTheme.build(brightness);
    return _cachedTheme!;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _note = widget.initialNote;
    if (_note.id.isNotEmpty) {
      SessionStateStore.update(
        openNoteId: _note.id,
        openNoteType: _note.noteType.apiValue,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _previousThemeMode ??= ref.read(financeThemeModeProvider);
      if (ref.read(financeThemeModeProvider) != ThemeMode.dark) {
        unawaited(
          ref.read(financeThemeModeProvider.notifier).setMode(ThemeMode.dark),
        );
      }
    });
    _titleCtrl = TextEditingController(text: _note.title)
      ..addListener(_markDirty);
    _contentCtrl = TextEditingController(text: _note.content)
      ..addListener(_markDirty);
    _subjectCtrl = TextEditingController(text: _note.studySubject ?? '')
      ..addListener(_markDirty);
    _checklist = List.of(_note.checklist);
    _tags = List.of(_note.tags);
    _noteType = _note.noteType;
    _color = _note.color;
    _isPinned = _note.isPinned;
    _isFavorite = _note.isFavorite;
    _isImportant = _note.isImportant;
    _isArchived = _note.isArchived;
    _folderId = _note.folderId;
    _aiSummary = _note.aiSummary;
    _markedSnippet = _note.markedSnippet;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (_note.id.isNotEmpty) {
        SessionStateStore.update(
          openNoteId: _note.id,
          openNoteType: _note.noteType.apiValue,
          immediate: true,
        );
      }
      if (_isDirty && (_note.id.isNotEmpty || _hasDraftContent)) {
        unawaited(_save(silent: true));
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoSaveTimer?.cancel();
    final prevTheme = _previousThemeMode;
    if (prevTheme != null) {
      final themeNotifier = ref.read(financeThemeModeProvider.notifier);
      Future.microtask(() => unawaited(themeNotifier.setMode(prevTheme)));
    }
    _speech.stop();
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _subjectCtrl.dispose();
    _newCheckItemCtrl.dispose();
    _newCheckItemFocusNode.dispose();
    _newTagCtrl.dispose();
    super.dispose();
  }

  bool get _hasDraftContent =>
      _titleCtrl.text.trim().isNotEmpty ||
      _contentCtrl.text.trim().isNotEmpty ||
      _checklist.any((e) => e.text.trim().isNotEmpty) ||
      _tags.isNotEmpty;

  void _markDirty() {
    _autoSaveTimer?.cancel();
    // Don't auto-create empty notes in DB before the user types anything
    if (_note.id.isEmpty && !_hasDraftContent) {
      _isDirty = false;
      return;
    }
    _isDirty = true;
    _autoSaveTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) _save(silent: true);
    });
  }

  Future<void> _save({bool silent = false}) async {
    if (_isSaving) return;
    if (_note.id.isEmpty && !_hasDraftContent) {
      _isDirty = false;
      return;
    }
    _autoSaveTimer?.cancel();
    if (mounted) setState(() => _isSaving = true);
    try {
      final resolvedTitle = _titleCtrl.text.trim().isEmpty
          ? 'Quick Note'
          : _titleCtrl.text.trim();
      final NoteItem saved;
      if (_note.id.isEmpty) {
        saved = await ref.read(mindNotesProvider.notifier).createNote(
              title: resolvedTitle,
              content: _contentCtrl.text,
              noteType: _noteType,
              folderId: _folderId,
              checklist: _noteType == NoteType.checklist ? _checklist : null,
              studySubject: _subjectCtrl.text.trim().isEmpty
                  ? null
                  : _subjectCtrl.text.trim(),
              aiSummary: _aiSummary,
              markedSnippet: _markedSnippet,
              tags: _tags,
              color: _color,
              isPinned: _isPinned,
              isImportant: _isImportant,
            );
      } else {
        saved = await ref.read(mindNotesProvider.notifier).updateNote(
              _note.id,
              title: resolvedTitle,
              content: _contentCtrl.text,
              noteType: _noteType,
              folderId: _folderId,
              clearFolder: _folderId == null,
              checklist: _checklist,
              studySubject: _subjectCtrl.text.trim(),
              aiSummary: _aiSummary,
              markedSnippet: _markedSnippet,
              tags: _tags,
              color: _color,
              isPinned: _isPinned,
              isFavorite: _isFavorite,
              isImportant: _isImportant,
              isArchived: _isArchived,
              refreshList: !silent,
            );
      }
      _note = saved;
      _aiSummary = saved.aiSummary;
      _markedSnippet = saved.markedSnippet;
      _isDirty = false;
    } catch (err) {
      if (!silent && mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('Could not save note to cloud: $err')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _summarizeNote() async {
    if (_isSummarizing) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (_note.id.isEmpty && !_hasDraftContent) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('Write some note content before summarizing.')),
      );
      return;
    }
    setState(() => _isSummarizing = true);
    try {
      if (_note.id.isEmpty || _isDirty) {
        await _save(silent: true);
      }
      if (!mounted || _note.id.isEmpty) return;
      final updated = await ref
          .read(mindNotesProvider.notifier)
          .summarizeNote(_note.id);
      if (!mounted) return;
      setState(() {
        _note = updated;
        _aiSummary = updated.aiSummary;
      });
      messenger?.showSnackBar(
        const SnackBar(content: Text('AI Summary ready')),
      );
    } catch (err) {
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(content: Text('Could not summarize note: $err')),
      );
    } finally {
      if (mounted) setState(() => _isSummarizing = false);
    }
  }

  Future<void> _toggleVoice() async {
    if (_isListeningVoice) {
      await _speech.stop();
      if (mounted) setState(() => _isListeningVoice = false);
      return;
    }
    try {
      final ok = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListeningVoice = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListeningVoice = false);
        },
      );
      if (!ok || !mounted) return;
      _voicePrefix = _contentCtrl.text.trim();
      setState(() => _isListeningVoice = true);
      await _speech.listen(
        listenOptions: SpeechListenOptions(listenMode: ListenMode.dictation),
        onResult: (res) {
          if (!mounted) return;
          final words = res.recognizedWords.trim();
          if (words.isEmpty) return;
          _contentCtrl.text =
              _voicePrefix.isEmpty ? words : '$_voicePrefix\n$words';
          if (res.finalResult) {
            setState(() => _isListeningVoice = false);
          }
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListeningVoice = false);
    }
  }

  Future<void> _attachImage() async {
    if (_isUploadingImage) return;
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 84,
        maxWidth: 1400,
      );
      if (picked == null || !mounted) return;
      setState(() => _isUploadingImage = true);
      final bytes = await picked.readAsBytes();
      String url;
      try {
        url = await ref.read(mindApiServiceProvider).uploadImage(
              bytes: bytes,
              filename: picked.name.isNotEmpty ? picked.name : 'note_image.jpg',
            );
      } catch (_) {
        url = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      }
      if (!mounted) return;
      final cur = _contentCtrl.text.trim();
      _contentCtrl.text = cur.isEmpty ? '![image]($url)' : '$cur\n![image]($url)';
      setState(() => _isUploadingImage = false);
      _markDirty();
    } catch (_) {
      if (mounted) setState(() => _isUploadingImage = false);
    }
  }

  void _addChecklistItem() {
    final text = _newCheckItemCtrl.text.trim();
    if (text.isEmpty) {
      _newCheckItemFocusNode.requestFocus();
      return;
    }
    HapticFeedback.lightImpact();
    setState(() {
      _noteType = NoteType.checklist;
      _checklist.add(
        ChecklistItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          text: text,
        ),
      );
      _newCheckItemCtrl.clear();
    });
    _markDirty();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _newCheckItemFocusNode.requestFocus();
    });
  }

  void _addTag() {
    final raw = _newTagCtrl.text.trim().replaceFirst('#', '');
    if (raw.isEmpty || _tags.contains(raw)) {
      _newTagCtrl.clear();
      return;
    }
    setState(() {
      _tags.add(raw);
      _newTagCtrl.clear();
    });
    _markDirty();
  }

  Future<void> _createFlashcardFromNote() async {
    final capturedTheme = _resolveTheme(
      switch (ref.read(financeThemeModeProvider)) {
        ThemeMode.dark => Brightness.dark,
        ThemeMode.light => Brightness.light,
        ThemeMode.system => MediaQuery.platformBrightnessOf(context),
      },
    );
    final c = capturedTheme.extension<FinanceColors>()!;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final frontCtrl = TextEditingController(text: _titleCtrl.text.trim());
    final backCtrl = TextEditingController(text: _contentCtrl.text.trim());
    final deckCtrl = TextEditingController(
      text: _subjectCtrl.text.trim().isNotEmpty
          ? _subjectCtrl.text.trim()
          : 'General',
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => Theme(
        data: capturedTheme,
        child: AlertDialog(
          backgroundColor: c.bgPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            'Create SM-2 Flashcard',
            style: FinanceTypography.display(fontSize: 16, color: c.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: deckCtrl,
                decoration: const InputDecoration(labelText: 'Deck'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: frontCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Question / Front'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: backCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Answer / Back'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(false),
              child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dlgCtx).pop(true),
              child: const Text('Save Card'),
            ),
          ],
        ),
      ),
    );

    final front = frontCtrl.text.trim();
    final back = backCtrl.text.trim();
    final deck = deckCtrl.text.trim().isEmpty ? 'General' : deckCtrl.text.trim();
    frontCtrl.dispose();
    backCtrl.dispose();
    deckCtrl.dispose();

    if (ok != true || front.isEmpty || back.isEmpty) return;

    await ref.read(mindFlashcardsProvider.notifier).createCard(
          front: front,
          back: back,
          deckName: deck,
          noteId: _note.id,
        );
    if (!mounted) return;
    messenger?.showSnackBar(
      SnackBar(content: Text('Flashcard saved to "$deck"')),
    );
  }

  Future<void> _openInStudyCanvas() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await _save(silent: true);
    if (!mounted) return;
    final NoteItem upgraded;
    if (_note.id.isEmpty) {
      upgraded = await ref.read(mindNotesProvider.notifier).createNote(
            title: _titleCtrl.text.trim().isEmpty
                ? 'Study Notebook'
                : _titleCtrl.text.trim(),
            content: _contentCtrl.text,
            noteType: NoteType.studyCanvas,
            folderId: _folderId,
            paperPattern: PaperPattern.cornell,
            studySubject: _subjectCtrl.text.trim().isEmpty
                ? null
                : _subjectCtrl.text.trim(),
            tags: _tags,
            color: _color == MindNoteColor.defaultColor
                ? MindNoteColor.violet
                : _color,
            isPinned: _isPinned,
            isImportant: _isImportant,
          );
    } else {
      upgraded = await ref.read(mindNotesProvider.notifier).updateNote(
            _note.id,
            noteType: NoteType.studyCanvas,
            paperPattern: _note.paperPattern == PaperPattern.none
                ? PaperPattern.cornell
                : _note.paperPattern,
          );
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => StudyCanvasScreen(initialNote: upgraded),
      ),
    );
  }

  Future<void> _handleBackExit() async {
    FocusManager.instance.primaryFocus?.unfocus();
    SessionStateStore.update(clearOpenNote: true, immediate: true);
    if (_isDirty && (_note.id.isNotEmpty || _hasDraftContent)) {
      await _save();
    }
    if (mounted) {
      Navigator.of(context).pop(_note);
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
    final financeTheme = _resolveTheme(effectiveBrightness);
    final c = financeTheme.extension<FinanceColors>()!;

    final accent = _color.accentFor(c.isDark) ?? c.accent;
    final checklistAccent =
        _color == MindNoteColor.defaultColor ? c.emerald : accent;
    final isChecklistMode =
        _noteType == NoteType.checklist || _checklist.isNotEmpty;
    final totalCheckItems = _checklist.length;
    final doneCheckItems = _checklist.where((e) => e.checked).length;
    final checkPct = totalCheckItems == 0
        ? 0
        : ((doneCheckItems / totalCheckItems) * 100).round();
    final checkRatio =
        totalCheckItems == 0 ? 0.0 : doneCheckItems / totalCheckItems;

    final activeCheckEntries = <({int index, ChecklistItem item})>[];
    final completedCheckEntries = <({int index, ChecklistItem item})>[];
    for (int i = 0; i < _checklist.length; i++) {
      final item = _checklist[i];
      if (item.checked) {
        completedCheckEntries.add((index: i, item: item));
      } else {
        activeCheckEntries.add((index: i, item: item));
      }
    }

    final imageUrls = _imageMdRegex
        .allMatches(_contentCtrl.text)
        .map((m) => (m.group(2) ?? '').trim())
        .where((u) => u.isNotEmpty)
        .toList();

    return Theme(
      data: financeTheme,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          await _handleBackExit();
        },
        child: Scaffold(
          backgroundColor: c.isDark ? const Color(0xFF0D111A) : c.canvasBg,
          body: Container(
            decoration: BoxDecoration(
              gradient: c.isDark
                  ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        const Color(0xFF0D111A),
                        const Color(0xFF131826),
                        Color.lerp(
                          const Color(0xFF0B0F18),
                          accent,
                          0.05,
                        )!,
                      ],
                    )
                  : LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        c.canvasBg,
                        const Color(0xFFF8FAFC),
                      ],
                    ),
            ),
            child: SafeArea(
              child: Builder(
                builder: (safeCtx) {
                  final mq = MediaQuery.of(safeCtx);
                  final useCardModal = isTabletOrDesktop(safeCtx);
                  final editorContent = Stack(
                children: [
                  Column(
                    children: [
                // ── Top Bar ──────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                  child: FinanceGlassPill(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            LucideIcons.arrowLeft,
                            size: 18,
                            color: c.textPrimary,
                          ),
                          onPressed: _handleBackExit,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (_isSaving)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: Text(
                                        'Saving...',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: c.cyan,
                                        ),
                                      ),
                                    ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: _isImportant
                                        ? 'Unmark Important'
                                        : 'Mark Important',
                                    icon: Icon(
                                      LucideIcons.star,
                                      size: 17,
                                      color: _isImportant
                                          ? c.amber
                                          : c.textSecondary,
                                    ),
                                    onPressed: () {
                                      HapticFeedback.selectionClick();
                                      setState(
                                        () => _isImportant = !_isImportant,
                                      );
                                      _markDirty();
                                    },
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: 'AI Summarize',
                                    icon: _isSummarizing
                                        ? SizedBox(
                                            width: 15,
                                            height: 15,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: c.accent,
                                            ),
                                          )
                                        : Icon(
                                            LucideIcons.sparkles,
                                            size: 17,
                                            color: (_aiSummary != null &&
                                                    _aiSummary!.isNotEmpty)
                                                ? c.accent
                                                : c.textSecondary,
                                          ),
                                    onPressed: _summarizeNote,
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: _isPinned ? 'Unpin' : 'Pin note',
                                    icon: Icon(
                                      LucideIcons.pin,
                                      size: 17,
                                      color: _isPinned
                                          ? accent
                                          : c.textSecondary,
                                    ),
                                    onPressed: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _isPinned = !_isPinned);
                                      _markDirty();
                                    },
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip:
                                        _isArchived ? 'Unarchive' : 'Archive',
                                    icon: Icon(
                                      LucideIcons.archive,
                                      size: 17,
                                      color: _isArchived
                                          ? c.cyan
                                          : c.textSecondary,
                                    ),
                                    onPressed: () {
                                      setState(
                                        () => _isArchived = !_isArchived,
                                      );
                                      _markDirty();
                                    },
                                  ),
                                  const SizedBox(width: 4),
                                  TdPressable(
                                    onTap: _openInStudyCanvas,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.accentSoft,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border: Border.all(
                                          color:
                                              c.accent.withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            LucideIcons.penTool,
                                            size: 13,
                                            color: c.accent,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            'Study Canvas',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: c.accent,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Editor Body (Clean Google Keep-style layout, zero Subject/Folder clutter) ──
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Collapsible AI Summary Card (if present)
                        if (_aiSummary != null &&
                            _aiSummary!.trim().isNotEmpty) ...[
                          BoardAccordion(
                            title: 'AI Study Summary',
                            badgeText: 'AI',
                            badgeColor: c.accent,
                            icon: LucideIcons.sparkles,
                            initiallyExpanded: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _aiSummary!.trim(),
                                  style: FinanceTypography.body(
                                    fontSize: 13,
                                    color: c.textPrimary,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    ObsidianInteractiveButton(
                                      label: 'Regenerate',
                                      icon: LucideIcons.refreshCw,
                                      compact: true,
                                      isPrimary: false,
                                      isLoading: _isSummarizing,
                                      onPressed: _summarizeNote,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        if (_markedSnippet != null &&
                            _markedSnippet!.trim().isNotEmpty) ...[
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: c.amberSoft,
                              borderRadius: BorderRadius.circular(12),
                              border: Border(
                                left: BorderSide(color: c.amber, width: 3),
                              ),
                            ),
                            child: Text(
                              _markedSnippet!.trim(),
                              style: FinanceTypography.body(
                                fontSize: 12.5,
                                color: c.textPrimary,
                              ),
                            ),
                          ),
                        ],

                        // Title
                        TextField(
                          controller: _titleCtrl,
                          textCapitalization: TextCapitalization.sentences,
                          style: FinanceTypography.display(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: c.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Title',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                            hintStyle: TextStyle(color: c.textTertiary),
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Mastery Progress Header + Animated Linear Progress Bar (Checklist mode)
                        if (isChecklistMode) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: c.isDark
                                  ? const Color(0xFF131826).withValues(alpha: 0.92)
                                  : Colors.white.withValues(alpha: 0.88),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: checklistAccent.withValues(
                                  alpha: c.isDark ? 0.30 : 0.24,
                                ),
                              ),
                              boxShadow: c.isDark
                                  ? [
                                      BoxShadow(
                                        color: checklistAccent.withValues(
                                          alpha: 0.08,
                                        ),
                                        blurRadius: 14,
                                        offset: const Offset(0, 4),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: checklistAccent.withValues(
                                          alpha: c.isDark ? 0.16 : 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(
                                          color: checklistAccent.withValues(
                                            alpha: 0.35,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            doneCheckItems == totalCheckItems &&
                                                    totalCheckItems > 0
                                                ? LucideIcons.checkCircle2
                                                : LucideIcons.listChecks,
                                            size: 12.5,
                                            color: checklistAccent,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Done $doneCheckItems / $totalCheckItems • $checkPct%',
                                            style: FinanceTypography.mono(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: checklistAccent,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      totalCheckItems == 0
                                          ? 'Add items below'
                                          : '${activeCheckEntries.length} remaining',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: c.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 9),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: Container(
                                    height: 6,
                                    width: double.infinity,
                                    color: c.isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : c.bgTertiary,
                                    child: TweenAnimationBuilder<double>(
                                      tween: Tween<double>(end: checkRatio),
                                      duration: const Duration(milliseconds: 280),
                                      curve: Curves.easeOutCubic,
                                      builder: (context, value, _) {
                                        return Align(
                                          alignment: Alignment.centerLeft,
                                          child: FractionallySizedBox(
                                            widthFactor: value.clamp(0.0, 1.0),
                                            child: Container(
                                              decoration: BoxDecoration(
                                                gradient: LinearGradient(
                                                  colors: [
                                                    checklistAccent,
                                                    c.cyan,
                                                  ],
                                                ),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // Inline images preview if markdown images exist
                        if (imageUrls.isNotEmpty) ...[
                          SizedBox(
                            height: 130,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: imageUrls.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 8),
                              itemBuilder: (_, i) {
                                final src = imageUrls[i];
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: src.startsWith('data:image/')
                                      ? Image.memory(
                                          base64Decode(
                                            src.substring(src.indexOf('base64,') + 7),
                                          ),
                                          height: 130,
                                          fit: BoxFit.cover,
                                        )
                                      : Image.network(
                                          src,
                                          height: 130,
                                          fit: BoxFit.cover,
                                        ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Checklist items (CyberNoir Obsidian Glass Checklist)
                        if (isChecklistMode) ...[
                          for (final entry in activeCheckEntries)
                            _buildChecklistRow(
                              c: c,
                              accent: checklistAccent,
                              index: entry.index,
                              item: entry.item,
                              isCompleted: false,
                            ),

                          // Polished "+ Add list item" pill bar (keeps focus on submit)
                          Container(
                            margin: const EdgeInsets.only(top: 2, bottom: 12),
                            padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                            decoration: BoxDecoration(
                              color: c.isDark
                                  ? Colors.white.withValues(alpha: 0.04)
                                  : Colors.white.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: checklistAccent.withValues(
                                  alpha: c.isDark ? 0.34 : 0.28,
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 24,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: checklistAccent.withValues(
                                      alpha: 0.16,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    LucideIcons.plus,
                                    size: 14,
                                    color: checklistAccent,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: _newCheckItemCtrl,
                                    focusNode: _newCheckItemFocusNode,
                                    textInputAction: TextInputAction.done,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: c.textPrimary,
                                    ),
                                    onSubmitted: (_) => _addChecklistItem(),
                                    decoration: InputDecoration(
                                      hintText: 'Add list item...',
                                      hintStyle: TextStyle(
                                        color: c.textTertiary,
                                      ),
                                      isDense: true,
                                      filled: false,
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                    ),
                                  ),
                                ),
                                TdPressable(
                                  onTap: _addChecklistItem,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: checklistAccent,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Text(
                                      'Add',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Visually separated Completed (N) section
                          if (completedCheckEntries.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    height: 1,
                                    color: c.isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : c.separator,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Text(
                                    'Completed (${completedCheckEntries.length})',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.4,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Container(
                                    height: 1,
                                    color: c.isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : c.separator,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            for (final entry in completedCheckEntries)
                              _buildChecklistRow(
                                c: c,
                                accent: checklistAccent,
                                index: entry.index,
                                item: entry.item,
                                isCompleted: true,
                              ),
                          ],
                          const SizedBox(height: 10),
                        ],

                        // Note Content
                        TextField(
                          controller: _contentCtrl,
                          maxLines: null,
                          minLines: 8,
                          keyboardType: TextInputType.multiline,
                          style: FinanceTypography.body(
                            fontSize: 15 * _noteZoom,
                            color: c.textPrimary,
                            height: 1.55,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Write notes, formulas, or ideas...',
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.zero,
                            hintStyle: TextStyle(color: c.textTertiary),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // Tags
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (final tag in _tags)
                              Chip(
                                label: Text('#$tag', style: const TextStyle(fontSize: 12)),
                                onDeleted: () {
                                  setState(() => _tags.remove(tag));
                                  _markDirty();
                                },
                              ),
                            SizedBox(
                              width: 120,
                              child: TextField(
                                controller: _newTagCtrl,
                                onSubmitted: (_) => _addTag(),
                                style: const TextStyle(fontSize: 12),
                                decoration: const InputDecoration(
                                  hintText: '+ #tag',
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Bottom Keep Action Toolbar ───────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  child: FinanceGlassPill(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Checklist mode',
                            icon: Icon(
                              LucideIcons.listChecks,
                              size: 18,
                              color: _noteType == NoteType.checklist
                                  ? accent
                                  : c.textSecondary,
                            ),
                            onPressed: () {
                              setState(() {
                                _noteType = _noteType == NoteType.checklist
                                    ? NoteType.note
                                    : NoteType.checklist;
                              });
                              _markDirty();
                            },
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Voice dictation',
                            icon: Icon(
                              _isListeningVoice
                                  ? LucideIcons.micOff
                                  : LucideIcons.mic,
                              size: 18,
                              color:
                                  _isListeningVoice ? c.rose : c.textSecondary,
                            ),
                            onPressed: _toggleVoice,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Attach image',
                            icon: Icon(
                              LucideIcons.image,
                              size: 18,
                              color: c.textSecondary,
                            ),
                            onPressed: _attachImage,
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: 'Make Flashcard',
                            icon: Icon(
                              LucideIcons.sparkles,
                              size: 18,
                              color: c.amber,
                            ),
                            onPressed: _createFlashcardFromNote,
                          ),
                          const SizedBox(width: 6),
                          MultiCanvasMarkersBar(
                            scopeKey: 'note_${_note.id}',
                            label: 'Marks',
                            dark: c.isDark,
                          ),
                          const SizedBox(width: 6),
                          CornerZoomPill(
                            zoom: _noteZoom,
                            min: 0.75,
                            max: 2.0,
                            step: 0.15,
                            dark: c.isDark,
                            onChanged: (z) => setState(() => _noteZoom = z),
                            onReset: () => setState(() => _noteZoom = 1.0),
                          ),
                          const SizedBox(width: 6),
                          Container(width: 1, height: 20, color: c.separator),
                          const SizedBox(width: 8),
                          for (final nc in MindNoteColor.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: GestureDetector(
                                onTap: () {
                                  setState(() => _color = nc);
                                  _markDirty();
                                },
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: nc.accentFor(c.isDark) ?? c.bgTertiary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: _color == nc
                                          ? c.textPrimary
                                          : c.borderButton,
                                      width: _color == nc ? 2 : 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                ],
              ),
                  DraggableFloatingFocusHost(
                    initialRight: 14,
                    initialBottom: 72,
                    child: StudyFocusCornerPrompt(
                      studyTitle: _titleCtrl.text.trim().isNotEmpty
                          ? _titleCtrl.text.trim()
                          : 'Study Note',
                      mindNoteId: _note.id,
                      studyKind: 'note',
                    ),
                  ),
                ],
              );
                  if (!useCardModal) return editorContent;
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 20,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: 780,
                          maxHeight: (mq.size.height - 48).clamp(420.0, 960.0),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: c.isDark
                                ? const Color(0xFF101522).withValues(alpha: 0.96)
                                : Colors.white.withValues(alpha: 0.97),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: c.isDark
                                  ? accent.withValues(alpha: 0.28)
                                  : c.glassCardBorder,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: c.isDark ? 0.55 : 0.14,
                                ),
                                blurRadius: 36,
                                offset: const Offset(0, 14),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: editorContent,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChecklistRow({
    required FinanceColors c,
    required Color accent,
    required int index,
    required ChecklistItem item,
    required bool isCompleted,
  }) {
    final bgColor = c.isDark
        ? Colors.white.withValues(alpha: isCompleted ? 0.025 : 0.045)
        : (isCompleted
            ? Colors.white.withValues(alpha: 0.62)
            : Colors.white.withValues(alpha: 0.94));
    final borderColor = c.isDark
        ? Colors.white.withValues(alpha: isCompleted ? 0.05 : 0.09)
        : (isCompleted ? c.separator : c.borderButton);

    return Container(
      key: ValueKey('row_${item.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                _checklist[index] =
                    _checklist[index].copyWith(checked: !item.checked);
              });
              _markDirty();
            },
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: item.checked
                      ? accent
                      : (c.isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : Colors.transparent),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: item.checked
                        ? accent
                        : c.textTertiary.withValues(alpha: 0.65),
                    width: 1.5,
                  ),
                ),
                child: item.checked
                    ? const Icon(
                        LucideIcons.check,
                        size: 13.5,
                        color: Colors.white,
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextFormField(
              key: ValueKey('chk_txt_${item.id}'),
              initialValue: item.text,
              maxLines: null,
              textCapitalization: TextCapitalization.sentences,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isCompleted ? FontWeight.w400 : FontWeight.w500,
                decoration: item.checked ? TextDecoration.lineThrough : null,
                decorationColor: c.textTertiary,
                color: item.checked ? c.textTertiary : c.textPrimary,
              ),
              decoration: const InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 2),
              ),
              onChanged: (val) {
                _checklist[index] = _checklist[index].copyWith(text: val);
                _markDirty();
              },
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Remove item',
            icon: Icon(
              LucideIcons.x,
              size: 15,
              color: c.textTertiary,
            ),
            onPressed: () {
              HapticFeedback.lightImpact();
              setState(() => _checklist.removeAt(index));
              _markDirty();
            },
          ),
        ],
      ),
    );
  }
}
