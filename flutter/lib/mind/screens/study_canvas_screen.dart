import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';

import '../../_core/offline/session_state_store.dart';
import '../../_core/offline/sync_engine.dart';
import '../../_core/responsive.dart';
import '../../auth/providers/auth_provider.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../../focus/models/focus_enums.dart';
import '../../focus/providers/focus_providers.dart';
import '../../focus/widgets/study_focus_corner_prompt.dart';
import '../canvas/handwriting_beautify.dart';
import '../canvas/paper_pattern_painter.dart';
import '../canvas/saber_color_utils.dart';
import '../canvas/scribble_erase_detector.dart';
import '../canvas/shape_detector.dart';
import '../canvas/study_canvas_history.dart';
import '../canvas/study_canvas_painter.dart';
import '../canvas/study_canvas_thumbnail.dart';
import '../canvas/stylus_shortcuts.dart';
import '../models/mind_enums.dart';
import '../models/note_item.dart';
import '../models/study_canvas_models.dart';
import '../providers/mind_providers.dart';
import '../services/mind_local_cache.dart';
import '../services/mind_media_sync.dart';
import '../widgets/floating_canvas_sheet.dart';
import '../widgets/floating_study_note_panel.dart';
import '../widgets/mind_tool_icons.dart';
import '../widgets/mind_ui_library.dart';
import '../widgets/study_floating_toolbars.dart';

part 'study_canvas/toolbar_hold_info.dart';
part 'study_canvas/comment_pin_editor_sheet.dart';
part 'study_canvas/page_outline_sheet.dart';
part 'study_canvas/text_box_editor_sheet.dart';
part 'study_canvas/flashcard_from_canvas_sheet.dart';
part 'study_canvas/mark_important_sheet.dart';
part 'study_canvas/study_summary_sheet.dart';

const double _kPageVerticalSpacing = 18.0;

const List<Color> _kCommentPinColors = [
  Color(0xFFF59E0B), // Glowing Amber
  Color(0xFF06B6D4), // Cyber Cyan
  Color(0xFF8B5CF6), // Violet
  Color(0xFF10B981), // Emerald
  Color(0xFFF43F5E), // Rose
];

/// GoodNotes + Saber-inspired continuous vertical multi-page Study Canvas Editor
/// with PDF raster import & annotation, two-finger pinch zoom, sticky comment pins,
/// Page Outline & Bookmarks navigator, and independent 2-way Paper/Surround themes.
class StudyCanvasScreen extends ConsumerStatefulWidget {
  const StudyCanvasScreen({
    super.key,
    required this.initialNote,
    this.initialPageIndex,
  });

  final NoteItem initialNote;
  final int? initialPageIndex;

  @override
  ConsumerState<StudyCanvasScreen> createState() => _StudyCanvasScreenState();
}

class _StudyCanvasScreenState extends ConsumerState<StudyCanvasScreen>
    with WidgetsBindingObserver {
  late NoteItem _note;
  late StudyDocument _doc;
  late TextEditingController _titleController;
  final TransformationController _transformCtrl = TransformationController();
  final ScrollController _scrollCtrl = ScrollController();
  final GlobalKey _viewportKey = GlobalKey();
  final StudyCanvasHistory _history = StudyCanvasHistory();
  final ImagePicker _imagePicker = ImagePicker();

  StudyToolType _tool = StudyToolType.ballpointPen;
  StudyToolType _previousTool = StudyToolType.ballpointPen;
  bool _toolbarsHidden = false;
  bool _showRadialWheel = false;
  StylusShortcutPrefs _stylusPrefs = const StylusShortcutPrefs();
  late final StylusClickDetector _stylusClickDetector;
  int _lastStylusButtons = 0;
  Offset? _lastStylusDownPos;
  int _lastStylusDownMs = 0;

  Color _inkColor = kStudyInkColors[0];
  Color _highlighterColor = kStudyHighlighterColors[0];
  double _penSize = 4.5;
  double _highlighterSize = 26.0;
  double _eraserSize = 18.0;

  int _activePageIndex = 0;
  StudyStroke? _currentStroke;
  DetectedStudyShape? _detectedShapePreview;
  Timer? _shapePreviewTimer;

  // Ephemeral fading laser strokes
  final List<StudyStroke> _laserStrokes = [];

  // Eraser session accumulation
  int _erasePageIndex = 0;
  final List<StudyStroke> _erasedInDrag = [];

  // Lasso selection
  Path? _lassoPath;
  int _lassoPageIndex = 0;
  final Set<String> _selectedStrokeIds = {};
  Offset? _selectionDragLast;
  Offset _selectionDragAccumulated = Offset.zero;

  // Multi-touch / palm rejection tracking (pointerId -> PointerDeviceKind)
  final Map<int, PointerDeviceKind> _activePointers = {};
  final Set<int> _palmRejectedPointers = {};
  final Map<int, double> _pointerStartRadius = {};
  int? _drawingPointerId;
  int _activeStrokeStartMs = 0;
  double _activeStrokeStartRadius = 0.0;

  // Mobile header auto-hide state (Tasks 09 & 11)
  bool _mobileHeaderVisible = true;
  double _lastScrollOffset = 0.0;

  // Distraction-free Focus Mode (matches website Fullscreen Focus Mode)
  bool _focusMode = false;
  ThemeMode? _previousThemeMode;

  // Auto-hide +Notes / +Canvas floating stack in Focus Mode
  bool _rightToolsCollapsed = false;
  Timer? _rightToolsCollapseTimer;
  Offset? _rightToolsFloatingPos;

  // Notebook title edit mode (read-only by default to prevent accidental taps)
  bool _isEditingTitle = false;
  final FocusNode _titleFocusNode = FocusNode();

  // Simple circular page pin placement: 'canvas' (C) | 'note' (N) | null
  String? _pendingPinKind;
  String? _activeCanvasPinKey;
  String? _activeNotePinKey;
  String? _activePinLabel;

  // Focus prompt trigger (single unified timer via StudyFocusCornerPrompt)
  final ValueNotifier<int> _focusPromptTrigger = ValueNotifier<int>(0);

  // Floating Study Note (MCQ/Cards JSON) & Floating White Canvas overlays
  bool _showFloatingNote = false;
  bool _showFloatingCanvas = false;

  // Toggleable Expandable / Infinite Canvas (Full-Width X + Auto-Expand Y) for blank pages
  bool _fullWidthInfiniteY = false;
  bool _expandingPage = false;

  // Separate writing layer control: when viewing PDF/image pages, turning this OFF
  // lets users scroll & zoom safely without accidentally drawing on top of the PDF.
  bool _pdfAnnotateEnabled = true;

  // Save & UI state
  Timer? _autoSaveTimer;
  Timer? _cloudSyncTimer;
  bool _isDirty = false;
  bool _pendingCloudSync = false;
  bool _isSaving = false;
  String? _ownerId;
  bool _isSummarizing = false;
  bool _isImportingPdf = false;
  bool _showToolOptions = false;
  double _currentScale = 1.0;

  // Cached layout metrics for smooth scroll-to-page & active page tracking
  double _lastDisplayW = 720.0;
  double _lastTopPadding = 10.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _note = widget.initialNote;
    _ownerId = ref.read(authProvider).valueOrNull?.user?.id;
    _doc = _note.parseStudyDocument();
    _activePageIndex = (widget.initialPageIndex ?? _doc.activePageIndex)
        .clamp(0, _doc.pages.length - 1);
    _doc.activePageIndex = _activePageIndex;
    SessionStateStore.update(
      openNoteId: _note.id,
      openNoteType: 'study_canvas',
      openNotePageIndex: _activePageIndex,
    );
    _titleController = TextEditingController(text: _note.title);
    _transformCtrl.addListener(_onTransformChanged);
    _scrollCtrl.addListener(_onCanvasScrolled);
    _stylusClickDetector = StylusClickDetector(onTrigger: _handleStylusClick);
    unawaited(_loadStylusShortcuts());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _previousThemeMode ??= ref.read(financeThemeModeProvider);
      if (ref.read(financeThemeModeProvider) != ThemeMode.dark) {
        unawaited(ref.read(financeThemeModeProvider.notifier).setMode(ThemeMode.dark));
      }
      if (_note.canvasData != null && _note.canvasData!.containsKey('darkPaper')) {
        ref.read(mindSmartInvertProvider.notifier).state = _doc.darkPaper;
      }
      if (ref.read(authProvider).valueOrNull?.user != null) {
        ref.read(mindNotesProvider.notifier).updateNote(
              _note.id,
              touchLastOpened: true,
              refreshList: false,
            );
      }
      if (_activePageIndex > 0) {
        _jumpToPage(_activePageIndex, animate: false);
      }
      unawaited(_restoreLocalDraftIfNewer());
      unawaited(_backfillPdfThumbnailIfMissing());
    });
  }

  Future<void> _backfillPdfThumbnailIfMissing() async {
    try {
      if (_doc.pages.isEmpty || _doc.pages.first.images.isEmpty) return;
      final existingThumb = _doc.thumbnailUrl?.trim();
      final localThumb = await MindLocalCache.loadThumbnailFile(_note.id);
      if (localThumb != null && existingThumb != null && existingThumb.isNotEmpty) {
        return;
      }
      final firstSrc = _doc.pages.first.images.first.urlOrBase64.trim();
      if (firstSrc.isEmpty) return;

      Uint8List? rawBytes;
      if (firstSrc.startsWith(MindLocalCache.localMediaPrefix)) {
        final mediaId = firstSrc.substring(MindLocalCache.localMediaPrefix.length);
        final resolved = await MindLocalCache.loadMedia(mediaId);
        if (resolved != null && resolved.startsWith('data:')) {
          final comma = resolved.indexOf(',');
          if (comma > 0) rawBytes = base64Decode(resolved.substring(comma + 1));
        }
      } else if (firstSrc.startsWith('data:')) {
        final comma = firstSrc.indexOf(',');
        if (comma > 0) rawBytes = base64Decode(firstSrc.substring(comma + 1));
      }

      if (rawBytes != null && rawBytes.isNotEmpty) {
        final thumbBytes = await MindLocalCache.generateThumbnail(rawBytes);
        final saved = thumbBytes.isNotEmpty ? thumbBytes : rawBytes;
        await MindLocalCache.saveThumbnail(_note.id, saved);
        MindThumbnailRegistry.notifyUpdated(noteId: _note.id, bytes: saved);
        if (existingThumb == null || existingThumb.isEmpty) {
          if (saved.length <= 28000) {
            final dataUri = 'data:image/jpeg;base64,${base64Encode(saved)}';
            _doc.thumbnailUrl = dataUri;
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _restoreLocalDraftIfNewer() async {
    try {
      final draft = await MindLocalCache.loadDraft(
        ownerId: _ownerId,
        noteId: _note.id,
      );
      if (!mounted) return;
      final serverUpdatedMs =
          DateTime.tryParse(_note.updatedAt ?? '')?.millisecondsSinceEpoch ?? 0;
      final draftSavedMs = (draft?['savedAtMs'] as num?)?.toInt() ?? 0;
      final draftPending = draft?['pendingCloudSync'] == true;

      if (draft != null &&
          draft['canvasData'] is Map &&
          (draftPending || draftSavedMs > serverUpdatedMs + 1000)) {
        final rawCanvas = Map<String, dynamic>.from(draft['canvasData'] as Map);
        final hydrated = await MindLocalCache.hydrateCanvas(rawCanvas);
        if (!mounted) return;
        final nextDoc = StudyDocument.fromDynamic(hydrated);
        setState(() {
          _doc = nextDoc;
          _activePageIndex = _doc.activePageIndex.clamp(0, _doc.pages.length - 1);
          final draftTitle = draft['title']?.toString();
          if (draftTitle != null && draftTitle.isNotEmpty) {
            _titleController.text = draftTitle;
          }
          _pendingCloudSync = draftPending;
          _isDirty = draftPending;
        });
        return;
      }

      if (_note.canvasData != null) {
        final hydrated = await MindLocalCache.hydrateCanvas(_note.canvasData!);
        if (!mounted) return;
        setState(() {
          _doc = StudyDocument.fromDynamic(hydrated);
          _activePageIndex = _doc.activePageIndex.clamp(0, _doc.pages.length - 1);
        });
      }
    } catch (_) {
      // Ignore draft hydration failures
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      SessionStateStore.update(
        openNoteId: _note.id,
        openNoteType: 'study_canvas',
        openNotePageIndex: _activePageIndex,
        immediate: true,
      );
      if (_isDirty) {
        unawaited(_saveLocalNow(pendingCloudSync: true));
      }
      if (_pendingCloudSync) {
        unawaited(_saveNow(silent: true));
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoSaveTimer?.cancel();
    _cloudSyncTimer?.cancel();
    _rightToolsCollapseTimer?.cancel();
    final prevTheme = _previousThemeMode;
    final focusNotifier = ref.read(mindFocusModeActiveProvider.notifier);
    final themeNotifier = ref.read(financeThemeModeProvider.notifier);
    final wasFocusMode = _focusMode;
    if (wasFocusMode || prevTheme != null) {
      Future.microtask(() {
        if (wasFocusMode) focusNotifier.state = false;
        if (prevTheme != null) {
          unawaited(themeNotifier.setMode(prevTheme));
        }
      });
    }
    if (_isDirty) {
      unawaited(_saveLocalNow(pendingCloudSync: true));
    }
    _shapePreviewTimer?.cancel();
    _stylusClickDetector.dispose();
    _focusPromptTrigger.dispose();
    _transformCtrl.removeListener(_onTransformChanged);
    _transformCtrl.dispose();
    _scrollCtrl.removeListener(_onCanvasScrolled);
    _scrollCtrl.dispose();
    _titleController.dispose();
    _titleFocusNode.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final s = _transformCtrl.value.getMaxScaleOnAxis();
    if ((s - _currentScale).abs() > 0.02 && mounted) {
      setState(() => _currentScale = s);
    }
  }

  double _displayHeightForPage(StudyPage page) {
    final scaleFactor = _lastDisplayW / page.width;
    return page.height * scaleFactor;
  }

  bool _isPdfOrImagePage(int pageIndex) {
    if (pageIndex < 0 || pageIndex >= _doc.pages.length) return false;
    final page = _doc.pages[pageIndex];
    return page.pdfPageNumber != null || page.images.isNotEmpty;
  }

  void _extendPageHeight(int pageIndex, {double delta = 600.0}) {
    if (_expandingPage || pageIndex < 0 || pageIndex >= _doc.pages.length) return;
    if (_isPdfOrImagePage(pageIndex)) return;
    final page = _doc.pages[pageIndex];
    if (page.height >= 12000) return;
    _expandingPage = true;
    setState(() {
      page.height += delta;
    });
    _scheduleAutoSave();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _expandingPage = false;
    });
  }

  void _onCanvasScrolled() {
    if (!_scrollCtrl.hasClients || _drawingPointerId != null || _doc.pages.isEmpty) {
      return;
    }
    final offset = _scrollCtrl.offset;
    final delta = offset - _lastScrollOffset;
    _lastScrollOffset = offset;

    // Auto-expand Y-axis when scrolling near the bottom in Infinite/Expandable Canvas mode
    if (_fullWidthInfiniteY &&
        _doc.pages.isNotEmpty &&
        !_isPdfOrImagePage(_doc.pages.length - 1)) {
      final maxExtent = _scrollCtrl.position.maxScrollExtent;
      if (maxExtent > 0 && maxExtent - offset < 220) {
        _extendPageHeight(_doc.pages.length - 1, delta: 600.0);
      }
    }

    // Auto-hide mobile header when scrolling down, restore on scrolling up or near top
    if (offset < 24 && !_mobileHeaderVisible && mounted) {
      setState(() => _mobileHeaderVisible = true);
    } else if (delta > 14 && offset > 48 && _mobileHeaderVisible && mounted) {
      setState(() => _mobileHeaderVisible = false);
    } else if (delta < -14 && !_mobileHeaderVisible && mounted) {
      setState(() => _mobileHeaderVisible = true);
    }

    final viewportHeight = _scrollCtrl.position.viewportDimension;
    final targetMid = offset + viewportHeight * 0.42;

    double cursor = _lastTopPadding;
    int detectedIndex = 0;
    for (int i = 0; i < _doc.pages.length; i++) {
      final h = _displayHeightForPage(_doc.pages[i]);
      if (targetMid <= cursor + h + _kPageVerticalSpacing * 0.5) {
        detectedIndex = i;
        break;
      }
      cursor += h + _kPageVerticalSpacing;
      detectedIndex = i;
    }

    if (detectedIndex != _activePageIndex && mounted) {
      setState(() {
        _activePageIndex = detectedIndex;
        _doc.activePageIndex = detectedIndex;
      });
      SessionStateStore.update(openNotePageIndex: detectedIndex);
    }
  }

  void _jumpToPage(int index, {bool animate = true}) {
    if (_doc.pages.isEmpty) return;
    final clamped = index.clamp(0, _doc.pages.length - 1);
    setState(() {
      _activePageIndex = clamped;
      _doc.activePageIndex = clamped;
    });
    if (!_scrollCtrl.hasClients) return;

    double offset = _lastTopPadding;
    for (int i = 0; i < clamped; i++) {
      offset += _displayHeightForPage(_doc.pages[i]) + _kPageVerticalSpacing;
    }
    final target = offset.clamp(0.0, _scrollCtrl.position.maxScrollExtent);
    if (animate) {
      _scrollCtrl.animateTo(
        target,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollCtrl.jumpTo(target);
    }
  }

  void _zoomBy(double delta) {
    _setZoomScale(_currentScale + delta);
  }

  void _resetZoom() {
    HapticFeedback.selectionClick();
    _transformCtrl.value = Matrix4.identity();
  }

  void _fitToWidth() {
    HapticFeedback.selectionClick();
    _transformCtrl.value = Matrix4.identity();
  }

  Future<void> _loadStylusShortcuts() async {
    final prefs = await StylusShortcutPrefs.load();
    if (mounted) {
      setState(() => _stylusPrefs = prefs);
    }
  }

  void _selectTool(StudyToolType next) {
    if (_tool != next) {
      _previousTool = _tool;
      _tool = next;
    }
  }

  void _handleStylusClick(StylusClickKind kind) {
    if (!mounted || !_stylusPrefs.enabled) return;
    final action = kind == StylusClickKind.tripleClick
        ? _stylusPrefs.tripleClickAction
        : _stylusPrefs.doubleClickAction;
    if (action == StylusShortcutAction.none) return;

    HapticFeedback.mediumImpact();
    String? feedback;
    switch (action) {
      case StylusShortcutAction.eraser:
        setState(() {
          _selectTool(StudyToolType.eraser);
          _showToolOptions = false;
        });
        feedback = 'Stylus: Eraser';
      case StylusShortcutAction.highlighter:
        setState(() {
          _selectTool(StudyToolType.highlighter);
          _showToolOptions = false;
        });
        feedback = 'Stylus: Highlighter';
      case StylusShortcutAction.lasso:
        setState(() {
          _selectTool(StudyToolType.lasso);
          _showToolOptions = false;
        });
        feedback = 'Stylus: Lasso Select';
      case StylusShortcutAction.undo:
        _undo();
        feedback = 'Stylus: Undo';
      case StylusShortcutAction.toggleToolbar:
        setState(() => _toolbarsHidden = !_toolbarsHidden);
        feedback = _toolbarsHidden ? 'Toolbar hidden' : 'Toolbar shown';
      case StylusShortcutAction.lastTool:
        setState(() {
          final target = _previousTool;
          _previousTool = _tool;
          _tool = target;
          _showToolOptions = false;
        });
        feedback = 'Stylus: ${_tool.label}';
      case StylusShortcutAction.none:
        return;
    }

    final prefix = kind == StylusClickKind.tripleClick ? '3×' : '2×';
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        duration: const Duration(milliseconds: 1100),
        behavior: SnackBarBehavior.floating,
        content: Text('$prefix $feedback'),
      ),
    );
  }

  void _resetRightToolsCollapseTimer() {
    _rightToolsCollapseTimer?.cancel();
    if (!_focusMode) return;
    _rightToolsCollapseTimer = Timer(const Duration(seconds: 7), () {
      if (!mounted || !_focusMode || _rightToolsCollapsed) return;
      setState(() => _rightToolsCollapsed = true);
    });
  }

  void _touchRightTools() {
    if (_rightToolsCollapsed) {
      setState(() => _rightToolsCollapsed = false);
    }
    _resetRightToolsCollapseTimer();
  }

  void _toggleFocusMode() {
    HapticFeedback.mediumImpact();
    final entering = !_focusMode;
    setState(() {
      _focusMode = entering;
      if (entering) {
        _showToolOptions = false;
        _showFloatingNote = false;
        _showFloatingCanvas = false;
        _rightToolsCollapsed = false;
      } else {
        _mobileHeaderVisible = true;
        _rightToolsCollapsed = false;
        _rightToolsFloatingPos = null;
      }
    });

    if (entering) {
      _previousThemeMode ??= ref.read(financeThemeModeProvider);
      ref.read(mindFocusModeActiveProvider.notifier).state = true;
      unawaited(ref.read(financeThemeModeProvider.notifier).setMode(ThemeMode.dark));
      final focusState = ref.read(focusEngineProvider);
      if (focusState.phase == EnginePhase.idle) {
        ref.read(focusEngineProvider.notifier).startStudyFocus(
              mindNoteId: _note.id,
              title: _titleController.text.trim().isNotEmpty
                  ? _titleController.text.trim()
                  : 'Study Notebook',
              minutes: 25,
              mode: FocusMode.stopwatch,
            );
      }
      _resetRightToolsCollapseTimer();
    } else {
      _rightToolsCollapseTimer?.cancel();
      ref.read(mindFocusModeActiveProvider.notifier).state = false;
      // Keep dark mode active while the note itself stays open;
      // _previousThemeMode is restored when the note is closed.
    }
    // Preserve current zoom scale when toggling Focus Mode unless out of valid bounds.
    final currentScale = _transformCtrl.value.getMaxScaleOnAxis();
    if (!currentScale.isFinite || currentScale < 0.25 || currentScale > 8.0) {
      _transformCtrl.value = Matrix4.identity();
    }
  }

  void _setZoomScale(double targetScale) {
    HapticFeedback.selectionClick();
    final next = targetScale.clamp(0.25, 8.0);
    if ((next - 1.0).abs() < 0.03) {
      _transformCtrl.value = Matrix4.identity();
      return;
    }
    final box = _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    final viewportSize = box?.size ?? MediaQuery.sizeOf(context);
    final center = Offset(viewportSize.width / 2, viewportSize.height / 2);
    final sceneCenter = _transformCtrl.toScene(center);
    final dx = center.dx - sceneCenter.dx * next;
    final dy = center.dy - sceneCenter.dy * next;

    _transformCtrl.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0.0, 1.0)
      ..scaleByDouble(next, next, 1.0, 1.0);
  }

  StudyPage get _activePage => _doc.pages[_activePageIndex];

  Color get _activeToolColor =>
      _tool == StudyToolType.highlighter ? _highlighterColor : _inkColor;

  double get _activeToolSize => switch (_tool) {
        StudyToolType.highlighter => _highlighterSize,
        StudyToolType.eraser => _eraserSize,
        _ => _penSize,
      };

  void _scheduleAutoSave() {
    _isDirty = true;
    _pendingCloudSync = true;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) {
        unawaited(_saveLocalNow(pendingCloudSync: true));
      }
    });
    _cloudSyncTimer ??= Timer(const Duration(seconds: 30), () {
      _cloudSyncTimer = null;
      if (mounted && _pendingCloudSync) {
        unawaited(_saveNow(silent: true));
      }
    });
  }

  Future<void> _saveLocalNow({bool pendingCloudSync = true}) async {
    _doc.activePageIndex = _activePageIndex;
    _doc.darkPaper = ref.read(mindSmartInvertProvider);
    final cleanTitle = _titleController.text.trim().isEmpty
        ? 'Untitled Study Notebook'
        : _titleController.text.trim();
    await MindLocalCache.saveDraft(
      ownerId: _ownerId,
      noteId: _note.id,
      title: cleanTitle,
      canvasData: _doc.toJson(),
      pendingCloudSync: pendingCloudSync,
    );
  }

  Future<void> _saveNow({bool silent = false}) async {
    if (_isSaving) return;
    _autoSaveTimer?.cancel();
    _cloudSyncTimer?.cancel();
    _cloudSyncTimer = null;
    if (mounted) setState(() => _isSaving = true);
    try {
      final resolvedId = SyncEngine.instance.resolveServerId(_note.id);
      if (resolvedId != _note.id) {
        _note = _note.copyWith(id: resolvedId);
      }
      await _saveLocalNow(pendingCloudSync: true);
      final prevThumb = _doc.thumbnailUrl;
      final prevPdfUrl = _doc.sourcePdfUrl;
      final rawCanvas = _doc.toJson();
      if ((rawCanvas['thumbnailUrl'] == null ||
              rawCanvas['thumbnailUrl'].toString().isEmpty) &&
          prevThumb != null &&
          prevThumb.isNotEmpty) {
        rawCanvas['thumbnailUrl'] = prevThumb;
      }
      if ((rawCanvas['sourcePdfUrl'] == null ||
              rawCanvas['sourcePdfUrl'].toString().isEmpty) &&
          prevPdfUrl != null &&
          prevPdfUrl.isNotEmpty) {
        rawCanvas['sourcePdfUrl'] = prevPdfUrl;
      }
      final dehydrated = await MindLocalCache.dehydrateCanvasForCloud(
        rawCanvas,
        uploadMedia: SyncEngine.instance.isOffline
            ? null
            : (bytes, filename, mimeType) async {
                final res = await ref.read(mindApiServiceProvider).uploadStudyFile(
                      bytes: bytes,
                      filename: filename,
                      mimeType: mimeType,
                      folderId: _note.folderId,
                      noteId: _note.id,
                    );
                return res.url.isNotEmpty ? res.url : null;
              },
      );
      if (dehydrated.uploadedUrls.isNotEmpty) {
        for (final page in _doc.pages) {
          for (final img in page.images) {
            final nextUrl = dehydrated.uploadedUrls[img.id];
            if (nextUrl != null && nextUrl.isNotEmpty) {
              img.urlOrBase64 = nextUrl;
            }
          }
        }
      }
      final updated = await ref.read(mindNotesProvider.notifier).updateNote(
            _note.id,
            title: _titleController.text.trim().isEmpty
                ? 'Untitled Study Notebook'
                : _titleController.text.trim(),
            noteType: NoteType.studyCanvas,
            canvasData: dehydrated.payload,
            paperPattern: _activePage.paperPattern,
            paperColor:
                '#${_activePage.paperColorValue.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
            refreshList: !silent,
          );
      if (mounted) {
        _note = updated;
        _isDirty = false;
        _pendingCloudSync = false;
      }
      await _saveLocalNow(pendingCloudSync: false);
    } catch (err) {
      // Keep local draft + pendingCloudSync so next 30s batch syncs automatically
      _pendingCloudSync = true;
      if (!silent && mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('Saved locally — cloud sync failed: $err')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // Single unified timer lives in StudyFocusCornerPrompt (focusEngineProvider).

  // ── Pointer Handling (Drawing, Erasing, Lasso, Shape Snap, Laser, Comment) ─

  /// Estimates contact radius in logical pixels for universal passive-stylus
  /// palm rejection (disc/mesh tips have a compact contact footprint compared
  /// to resting palms/knuckles).
  double _contactRadius(PointerEvent event) {
    final major = event.radiusMajor;
    final minor = event.radiusMinor;
    if (major > 0 || minor > 0) {
      return math.max(major, minor);
    }
    // Fallback to normalized `size` when digitizer doesn't report radius.
    if (event.size > 0 && event.size <= 1.0) {
      return event.size * 40.0;
    }
    return 0.0;
  }

  bool _isLikelyPalm(PointerEvent event) {
    if (event.kind != PointerDeviceKind.touch) return false;
    final radius = _contactRadius(event);
    // Resting palms / side of hand typically report radius >= 15–18 logical px.
    return radius >= 16.5;
  }

  bool _isStylusKind(PointerDeviceKind kind) =>
      kind == PointerDeviceKind.stylus ||
      kind == PointerDeviceKind.invertedStylus;

  /// Resolves the effective input behavior.
  /// When [StudyInputMode.smartAuto] is selected:
  /// - If an active stylus has been detected, behaves like [StudyInputMode.stylus]
  ///   (stylus automatically draws/highlights/lassos/erases, finger scrolls/pans).
  /// - Otherwise falls back to [StudyInputMode.universal] (passive stylus draws
  ///   with palm rejection).
  StudyInputMode _effectiveInputMode(StudyInputMode mode) {
    if (mode != StudyInputMode.smartAuto) return mode;
    final stylusDetected = ref.read(mindActiveStylusDetectedProvider);
    return stylusDetected ? StudyInputMode.stylus : StudyInputMode.universal;
  }

  bool _shouldHandleDraw(PointerEvent event, bool stylusOnly) {
    if (_tool == StudyToolType.pan) return false;
    final rawMode = ref.read(mindInputModeProvider);
    final effectiveMode = _effectiveInputMode(rawMode);
    // Even before smartAuto locks, an active stylus pointer always draws/edits.
    if (rawMode == StudyInputMode.smartAuto && _isStylusKind(event.kind)) {
      return true;
    }
    if (effectiveMode == StudyInputMode.stylus) {
      return event.kind != PointerDeviceKind.touch;
    }
    if (effectiveMode == StudyInputMode.universal) {
      if (event.kind != PointerDeviceKind.touch) return true;
      if (_palmRejectedPointers.contains(event.pointer)) return false;
      if (_isLikelyPalm(event)) {
        _palmRejectedPointers.add(event.pointer);
        return false;
      }
      return true;
    }
    // StudyInputMode.touch — hand draw mode
    return true;
  }

  void _onGlobalPointerDown(PointerDownEvent event) {
    if (_isStylusKind(event.kind)) {
      if (!ref.read(mindActiveStylusDetectedProvider)) {
        ref.read(mindActiveStylusDetectedProvider.notifier).state = true;
        final rawMode = ref.read(mindInputModeProvider);
        if (rawMode == StudyInputMode.smartAuto && mounted) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(
              duration: Duration(milliseconds: 1800),
              content: Text(
                'Active stylus detected — Smart Auto: Pen draws/edits · Finger scrolls',
              ),
            ),
          );
        }
      }
      // Active stylus barrel / side-button double- or triple-press detection.
      final pressedButtons = event.buttons &
          (kPrimaryStylusButton | kSecondaryStylusButton | kSecondaryMouseButton);
      if (_stylusPrefs.enabled &&
          pressedButtons != 0 &&
          pressedButtons != _lastStylusButtons) {
        _stylusClickDetector.registerPress();
      }
      _lastStylusButtons = pressedButtons;
      _lastStylusDownPos = event.position;
      _lastStylusDownMs = DateTime.now().millisecondsSinceEpoch;
    }
    if (_activePointers[event.pointer] == event.kind &&
        _activePointers.containsKey(event.pointer)) {
      return;
    }
    final radius = _contactRadius(event);
    _pointerStartRadius[event.pointer] = radius;
    final effectiveMode = _effectiveInputMode(ref.read(mindInputModeProvider));
    if (effectiveMode == StudyInputMode.universal && _isLikelyPalm(event)) {
      _palmRejectedPointers.add(event.pointer);
    }
    setState(() {
      _activePointers[event.pointer] = event.kind;
      if (_activePointers.length > 1) {
        if (_currentStroke != null && _currentStroke!.points.length < 12) {
          _currentStroke = null;
          _detectedShapePreview = null;
          _drawingPointerId = null;
        }
      }
    });
  }

  void _onGlobalPointerUpOrCancel(PointerEvent event) {
    if (_isStylusKind(event.kind)) {
      _lastStylusButtons = event.buttons &
          (kPrimaryStylusButton | kSecondaryStylusButton | kSecondaryMouseButton);
      // Quick, stationary active-stylus tip tap detection for double/triple tap.
      if (_stylusPrefs.enabled &&
          event is PointerUpEvent &&
          _lastStylusDownPos != null) {
        final elapsed = DateTime.now().millisecondsSinceEpoch - _lastStylusDownMs;
        final dist = (event.position - _lastStylusDownPos!).distance;
        if (elapsed <= 170 && dist <= 12.0) {
          _stylusClickDetector.registerPress();
        }
      }
      _lastStylusDownPos = null;
    }
    _palmRejectedPointers.remove(event.pointer);
    _pointerStartRadius.remove(event.pointer);
    if (_activePointers.containsKey(event.pointer)) {
      setState(() {
        _activePointers.remove(event.pointer);
        if (_drawingPointerId == event.pointer) {
          _drawingPointerId = null;
        }
      });
    }
  }

  void _onPagePointerDown(
    BuildContext themedCtx,
    PointerDownEvent event,
    int pageIndex,
    bool stylusOnly,
  ) {
    _activePointers[event.pointer] = event.kind;
    if (_activePointers.length > 1) {
      if (_currentStroke != null && _currentStroke!.points.length < 12) {
        setState(() {
          _currentStroke = null;
          _detectedShapePreview = null;
          _drawingPointerId = null;
        });
      }
      return;
    }

    final pos = event.localPosition;
    // Simple circular C (Canvas) / N (Note) pin placement mode:
    // MUST run before _shouldHandleDraw so finger OR stylus can always drop pins
    // in both normal mode and focus mode regardless of Smart Auto / Pan tool.
    if (_pendingPinKind != null) {
      _drawingPointerId = null;
      final kind = _pendingPinKind!;
      final isCanvas = kind == 'canvas';
      final pin = StudyCommentPin(
        id: 'pin_${DateTime.now().microsecondsSinceEpoch}',
        x: pos.dx.clamp(24.0, _doc.pages[pageIndex].width - 24.0),
        y: pos.dy.clamp(24.0, _doc.pages[pageIndex].height - 24.0),
        text: isCanvas ? '[[PIN:canvas]]' : '[[PIN:note]]',
        colorValue: isCanvas ? 0xFF06B6D4 : 0xFFF59E0B,
        createdAt: DateTime.now().toIso8601String(),
      );
      HapticFeedback.mediumImpact();
      setState(() {
        _doc.pages[pageIndex].comments.add(pin);
        _pendingPinKind = null;
      });
      _scheduleAutoSave();
      ScaffoldMessenger.maybeOf(themedCtx)?.showSnackBar(
        SnackBar(
          duration: const Duration(milliseconds: 1400),
          content: Text(
            isCanvas
                ? 'Canvas (C) pin placed · drag to reposition'
                : 'Note (N) pin placed · drag to reposition',
          ),
        ),
      );
      return;
    }

    if (!_shouldHandleDraw(event, stylusOnly)) return;
    if (_isPdfOrImagePage(pageIndex) && !_pdfAnnotateEnabled) {
      _drawingPointerId = null;
      return;
    }

    _drawingPointerId = event.pointer;
    if (_activePageIndex != pageIndex) {
      setState(() {
        _activePageIndex = pageIndex;
        _doc.activePageIndex = pageIndex;
      });
    }

    final pressure =
        event.pressureMin < event.pressureMax && event.pressure > 0
            ? event.pressure
            : null;

    if (_tool == StudyToolType.comment) {
      _drawingPointerId = null;
      _promptCommentPinSheet(themedCtx, pageIndex, pos);
      return;
    }

    if (_tool == StudyToolType.textBox) {
      _drawingPointerId = null;
      _promptCreateTextBox(themedCtx, pageIndex, pos);
      return;
    }

    if (_tool == StudyToolType.eraser) {
      _erasePageIndex = pageIndex;
      _erasedInDrag.clear();
      _eraseAt(pageIndex, pos);
      return;
    }

    if (_tool == StudyToolType.lasso) {
      if (_selectedStrokeIds.isNotEmpty &&
          _lassoPageIndex == pageIndex &&
          _isPointInsideSelectionBounds(pageIndex, pos)) {
        _selectionDragLast = pos;
        _selectionDragAccumulated = Offset.zero;
        return;
      }
      setState(() {
        _selectedStrokeIds.clear();
        _lassoPageIndex = pageIndex;
        _lassoPath = Path()..moveTo(pos.dx, pos.dy);
      });
      return;
    }

    final pressureEnabled = ref.read(mindPressureEnabledProvider);
    final isInkWithPressure = pressureEnabled &&
        (_tool == StudyToolType.ballpointPen ||
            _tool == StudyToolType.pencil);

    _activeStrokeStartMs = DateTime.now().millisecondsSinceEpoch;
    _activeStrokeStartRadius = _contactRadius(event);

    final newStroke = StudyStroke(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      toolId: _tool,
      colorValue: _activeToolColor.toARGB32(),
      size: _activeToolSize,
      points: [StudyPoint(pos.dx, pos.dy, pressure)],
      pressureEnabled: isInkWithPressure,
      smoothing: _tool == StudyToolType.shapePen ? 0.0 : 0.58,
      streamline: _tool == StudyToolType.shapePen ? 0.0 : 0.58,
      thinning: isInkWithPressure
          ? (_tool == StudyToolType.ballpointPen ? 0.42 : 0.34)
          : 0.0,
      layer: _isPdfOrImagePage(pageIndex) ? 'pdf' : 'canvas',
    );

    setState(() {
      _currentStroke = newStroke;
      _detectedShapePreview = null;
    });
  }

  void _onPagePointerMove(
    PointerMoveEvent event,
    int pageIndex,
    bool stylusOnly,
  ) {
    final effectiveMode = _effectiveInputMode(ref.read(mindInputModeProvider));
    if (effectiveMode == StudyInputMode.stylus &&
        event.kind == PointerDeviceKind.touch) {
      return;
    }
    if (_activePointers.length > 1 || _drawingPointerId != event.pointer) {
      return;
    }

    // Blooming-stroke abort for resting palm in Universal Guard mode
    if (effectiveMode == StudyInputMode.universal &&
        event.kind == PointerDeviceKind.touch &&
        _currentStroke != null) {
      final elapsedMs =
          DateTime.now().millisecondsSinceEpoch - _activeStrokeStartMs;
      final radius = _contactRadius(event);
      if (elapsedMs <= 140 &&
          (radius >= 17.5 ||
              (_activeStrokeStartRadius > 2.0 &&
                  radius >= _activeStrokeStartRadius * 1.85))) {
        _palmRejectedPointers.add(event.pointer);
        _drawingPointerId = null;
        setState(() {
          _currentStroke = null;
          _detectedShapePreview = null;
        });
        return;
      }
    }

    final pos = event.localPosition;
    final pressure =
        event.pressureMin < event.pressureMax && event.pressure > 0
            ? event.pressure
            : null;

    if (_tool == StudyToolType.eraser) {
      _eraseAt(pageIndex, pos);
      return;
    }

    if (_tool == StudyToolType.lasso) {
      if (_selectionDragLast != null) {
        final delta = pos - _selectionDragLast!;
        _selectionDragLast = pos;
        _selectionDragAccumulated += delta;
        _shiftSelectedStrokes(pageIndex, delta);
        return;
      }
      if (_lassoPath != null) {
        setState(() => _lassoPath!.lineTo(pos.dx, pos.dy));
      }
      return;
    }

    if (_currentStroke != null) {
      if (_fullWidthInfiniteY &&
          !_isPdfOrImagePage(pageIndex) &&
          pos.dy > _doc.pages[pageIndex].height - 140) {
        _extendPageHeight(pageIndex, delta: 600.0);
      }
      setState(() {
        _currentStroke!.addPoint(StudyPoint(pos.dx, pos.dy, pressure));
      });
      if (_tool == StudyToolType.shapePen &&
          !(_shapePreviewTimer?.isActive ?? false)) {
        _shapePreviewTimer = Timer(const Duration(milliseconds: 220), () {
          if (mounted && _currentStroke != null) {
            final detected = StudyShapeDetector.detect(_currentStroke!.points);
            setState(() => _detectedShapePreview = detected);
          }
        });
      }
    }
  }

  /// Auto-straightens roughly linear strokes (pens & highlighters) and snaps
  /// nearly horizontal/vertical/45° strokes cleanly.
  StudyStroke _maybeAutoStraightenStroke(StudyStroke stroke) {
    if (stroke.points.length < 4) return stroke;
    final p0 = stroke.points.first.toOffset();
    final p1 = stroke.points.last.toOffset();
    final dx = p1.dx - p0.dx;
    final dy = p1.dy - p0.dy;
    final chordLen = math.sqrt(dx * dx + dy * dy);
    if (chordLen < 42) return stroke;

    // Measure max perpendicular distance from chord line
    double maxDist = 0.0;
    for (final pt in stroke.points) {
      final px = pt.x - p0.dx;
      final py = pt.y - p0.dy;
      final dist = (px * dy - py * dx).abs() / chordLen;
      if (dist > maxDist) maxDist = dist;
    }
    final tolerance =
        stroke.toolId == StudyToolType.highlighter ? chordLen * 0.11 : chordLen * 0.065;
    if (maxDist > tolerance.clamp(4.0, 26.0)) return stroke;

    // Snap angle to nearest 45°/90°/0° when within 9°
    final angle = math.atan2(dy, dx);
    final deg = angle * 180.0 / math.pi;
    final snappedDeg = (deg / 45.0).round() * 45.0;
    final endPt = (deg - snappedDeg).abs() <= 9.0
        ? Offset(
            p0.dx + chordLen * math.cos(snappedDeg * math.pi / 180.0),
            p0.dy + chordLen * math.sin(snappedDeg * math.pi / 180.0),
          )
        : p1;

    final steps = math.max(12, (chordLen / 10).round());
    final avgPressure = stroke.points.first.pressure;
    final linePoints = <StudyPoint>[
      for (int i = 0; i <= steps; i++)
        StudyPoint(
          p0.dx + (endPt.dx - p0.dx) * (i / steps),
          p0.dy + (endPt.dy - p0.dy) * (i / steps),
          avgPressure,
        ),
    ];

    return StudyStroke(
      id: stroke.id,
      toolId: stroke.toolId,
      colorValue: stroke.colorValue,
      size: stroke.size,
      points: linePoints,
      pressureEnabled: false,
      smoothing: 0.0,
      streamline: 0.0,
      thinning: 0.0,
      layer: stroke.layer,
    );
  }

  void _onPagePointerUpOrCancel(
    PointerEvent event,
    int pageIndex,
    bool stylusOnly,
  ) {
    _activePointers.remove(event.pointer);
    _palmRejectedPointers.remove(event.pointer);
    final effectiveMode = _effectiveInputMode(ref.read(mindInputModeProvider));
    if (effectiveMode == StudyInputMode.stylus &&
        event.kind == PointerDeviceKind.touch) {
      return;
    }
    if (_drawingPointerId != event.pointer) return;
    _drawingPointerId = null;

    if (_tool == StudyToolType.eraser) {
      if (_erasedInDrag.isNotEmpty) {
        _history.record(
          EraseStrokesHistory(_erasePageIndex, List.of(_erasedInDrag)),
        );
        _erasedInDrag.clear();
        _scheduleAutoSave();
      }
      return;
    }

    if (_tool == StudyToolType.lasso) {
      if (_selectionDragLast != null) {
        _selectionDragLast = null;
        if (_selectionDragAccumulated != Offset.zero) {
          _history.record(
            MoveStrokesHistory(
              pageIndex,
              _selectedStrokeIds.toList(),
              _selectionDragAccumulated,
            ),
          );
          _scheduleAutoSave();
        }
        return;
      }
      if (_lassoPath != null) {
        _finishLassoSelection(pageIndex);
      }
      return;
    }

    final finished = _currentStroke;
    _shapePreviewTimer?.cancel();
    _currentStroke = null;
    _detectedShapePreview = null;
    if (finished == null) return;

    if (_tool == StudyToolType.laserPointer) {
      setState(() => _laserStrokes.add(finished));
      _scheduleLaserFade(finished);
      return;
    }

    // Katakati / GoodNotes scribble-to-erase: rapid back-and-forth or looping
    // pen stroke over existing ink removes the intersected strokes + scribble
    // itself as a single undoable history step.
    if (_tool == StudyToolType.ballpointPen || _tool == StudyToolType.pencil) {
      final scribbleResult = ScribbleEraseDetector.detect(
        finished,
        _doc.pages[pageIndex].strokes,
      );
      if (scribbleResult.isScribble && scribbleResult.erasedStrokes.isNotEmpty) {
        final eraseIds = scribbleResult.erasedStrokes.map((s) => s.id).toSet();
        HapticFeedback.lightImpact();
        setState(() {
          _doc.pages[pageIndex].strokes
              .removeWhere((s) => eraseIds.contains(s.id));
        });
        _history.record(
          EraseStrokesHistory(pageIndex, scribbleResult.erasedStrokes),
        );
        _scheduleAutoSave();
        return;
      }
    }

    StudyStroke finalStroke = finished;
    if (_tool == StudyToolType.shapePen) {
      final detected = StudyShapeDetector.detect(finished.points);
      if (detected != null) {
        finalStroke = StudyStroke(
          id: finished.id,
          toolId: StudyToolType.shapePen,
          colorValue: finished.colorValue,
          size: finished.size,
          points: detected.points,
          pressureEnabled: false,
          shapeType: detected.shapeType,
          shapeRect: detected.rect,
          shapeCenter: detected.center,
          shapeRadius: detected.radius,
          layer: finished.layer,
        );
      }
    } else if (_tool == StudyToolType.highlighter) {
      finalStroke = HandwritingBeautifier.straightenHighlighter(finished);
      if (ref.read(mindAutoStraightenProvider)) {
        finalStroke = _maybeAutoStraightenStroke(finalStroke);
      }
    } else if (ref.read(mindAutoStraightenProvider) &&
        (_tool == StudyToolType.ballpointPen || _tool == StudyToolType.pencil)) {
      finalStroke = HandwritingBeautifier.beautify(
        _maybeAutoStraightenStroke(finished),
      );
    } else if (_tool == StudyToolType.ballpointPen || _tool == StudyToolType.pencil) {
      finalStroke = HandwritingBeautifier.beautify(finished);
    }

    setState(() {
      _doc.pages[pageIndex].strokes.add(finalStroke);
    });
    _history.record(AddStrokesHistory(pageIndex, [finalStroke]));
    _scheduleAutoSave();
  }

  void _scheduleLaserFade(StudyStroke laser) {
    Future.delayed(const Duration(milliseconds: 1800), () async {
      while (mounted && _laserStrokes.contains(laser) && laser.points.length > 2) {
        await Future<void>.delayed(const Duration(milliseconds: 28));
        if (!mounted) return;
        setState(() {
          laser.points.removeAt(0);
          laser.invalidateCache();
        });
      }
      if (mounted) {
        setState(() => _laserStrokes.remove(laser));
      }
    });
  }

  void _eraseAt(int pageIndex, Offset pos) {
    final page = _doc.pages[pageIndex];
    final sqrRadius = _eraserSize * _eraserSize;
    final toRemove = <StudyStroke>[];

    for (final stroke in page.strokes) {
      if (stroke.shapeType != null) {
        if (stroke.getBounds().inflate(_eraserSize).contains(pos)) {
          toRemove.add(stroke);
          continue;
        }
      }
      final poly = stroke.getPolygon();
      for (int i = 0; i < poly.length; i += 2) {
        final dx = poly[i].dx - pos.dx;
        final dy = poly[i].dy - pos.dy;
        if (dx * dx + dy * dy <= sqrRadius) {
          toRemove.add(stroke);
          break;
        }
      }
    }

    if (toRemove.isNotEmpty) {
      setState(() {
        page.strokes.removeWhere((s) => toRemove.contains(s));
        _erasedInDrag.addAll(toRemove);
      });
    }
  }

  void _finishLassoSelection(int pageIndex) {
    final path = _lassoPath!..close();
    final page = _doc.pages[pageIndex];
    final selected = <String>{};

    for (final stroke in page.strokes) {
      final poly = stroke.getPolygon();
      if (poly.isEmpty) continue;
      int inside = 0;
      for (final p in poly) {
        if (path.contains(p)) inside++;
      }
      if (inside / poly.length >= 0.65) {
        selected.add(stroke.id);
      }
    }

    setState(() {
      _selectedStrokeIds
        ..clear()
        ..addAll(selected);
      if (selected.isEmpty) {
        _lassoPath = null;
      }
    });
  }

  bool _isPointInsideSelectionBounds(int pageIndex, Offset pos) {
    if (_lassoPath != null && _lassoPath!.contains(pos)) return true;
    final page = _doc.pages[pageIndex];
    for (final s in page.strokes) {
      if (_selectedStrokeIds.contains(s.id) &&
          s.getBounds().inflate(18).contains(pos)) {
        return true;
      }
    }
    return false;
  }

  void _shiftSelectedStrokes(int pageIndex, Offset delta) {
    final page = _doc.pages[pageIndex];
    setState(() {
      for (final s in page.strokes) {
        if (_selectedStrokeIds.contains(s.id)) {
          s.shift(delta);
        }
      }
      _lassoPath = _lassoPath?.shift(delta);
    });
  }

  void _deleteSelection() {
    if (_selectedStrokeIds.isEmpty) return;
    final page = _doc.pages[_lassoPageIndex];
    final removed =
        page.strokes.where((s) => _selectedStrokeIds.contains(s.id)).toList();
    if (removed.isEmpty) return;
    setState(() {
      page.strokes.removeWhere((s) => _selectedStrokeIds.contains(s.id));
      _selectedStrokeIds.clear();
      _lassoPath = null;
    });
    _history.record(EraseStrokesHistory(_lassoPageIndex, removed));
    _scheduleAutoSave();
  }

  void _duplicateSelection() {
    if (_selectedStrokeIds.isEmpty) return;
    final page = _doc.pages[_lassoPageIndex];
    final clones = <StudyStroke>[];
    int seq = 0;
    for (final s in page.strokes) {
      if (_selectedStrokeIds.contains(s.id)) {
        seq++;
        clones.add(
          s.shiftedCopy(
            const Offset(28, 28),
            newId: '${DateTime.now().microsecondsSinceEpoch}-$seq',
          ),
        );
      }
    }
    if (clones.isEmpty) return;
    setState(() {
      page.strokes.addAll(clones);
      _selectedStrokeIds
        ..clear()
        ..addAll(clones.map((e) => e.id));
      _lassoPath = _lassoPath?.shift(const Offset(28, 28));
    });
    _history.record(AddStrokesHistory(_lassoPageIndex, clones));
    _scheduleAutoSave();
  }

  void _recolorSelection(Color color) {
    if (_selectedStrokeIds.isEmpty) return;
    final page = _doc.pages[_lassoPageIndex];
    final prev = <String, int>{};
    setState(() {
      for (final s in page.strokes) {
        if (_selectedStrokeIds.contains(s.id)) {
          prev[s.id] = s.colorValue;
          s.colorValue = color.toARGB32();
        }
      }
    });
    _history.record(
      RecolorStrokesHistory(_lassoPageIndex, prev, color.toARGB32()),
    );
    _scheduleAutoSave();
  }

  // ── Undo / Redo ──────────────────────────────────────────────────────

  void _undo() {
    final entry = _history.popUndo();
    if (entry == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      switch (entry) {
        case AddStrokesHistory():
          final ids = entry.strokes.map((e) => e.id).toSet();
          _doc.pages[entry.pageIndex].strokes
              .removeWhere((s) => ids.contains(s.id));
        case EraseStrokesHistory():
          _doc.pages[entry.pageIndex].strokes.addAll(entry.strokes);
        case MoveStrokesHistory():
          final ids = entry.strokeIds.toSet();
          for (final s in _doc.pages[entry.pageIndex].strokes) {
            if (ids.contains(s.id)) s.shift(-entry.delta);
          }
        case RecolorStrokesHistory():
          for (final s in _doc.pages[entry.pageIndex].strokes) {
            final oldColor = entry.previousColors[s.id];
            if (oldColor != null) s.colorValue = oldColor;
          }
        case AddTextBoxHistory():
          _doc.pages[entry.pageIndex].textBoxes
              .removeWhere((b) => b.id == entry.box.id);
        case DeleteTextBoxHistory():
          _doc.pages[entry.pageIndex].textBoxes.add(entry.box);
      }
    });
    _scheduleAutoSave();
  }

  void _redo() {
    final entry = _history.popRedo();
    if (entry == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      switch (entry) {
        case AddStrokesHistory():
          _doc.pages[entry.pageIndex].strokes.addAll(entry.strokes);
        case EraseStrokesHistory():
          final ids = entry.strokes.map((e) => e.id).toSet();
          _doc.pages[entry.pageIndex].strokes
              .removeWhere((s) => ids.contains(s.id));
        case MoveStrokesHistory():
          final ids = entry.strokeIds.toSet();
          for (final s in _doc.pages[entry.pageIndex].strokes) {
            if (ids.contains(s.id)) s.shift(entry.delta);
          }
        case RecolorStrokesHistory():
          for (final s in _doc.pages[entry.pageIndex].strokes) {
            if (entry.previousColors.containsKey(s.id)) {
              s.colorValue = entry.newColor;
            }
          }
        case AddTextBoxHistory():
          _doc.pages[entry.pageIndex].textBoxes.add(entry.box);
        case DeleteTextBoxHistory():
          _doc.pages[entry.pageIndex].textBoxes
              .removeWhere((b) => b.id == entry.box.id);
      }
    });
    _scheduleAutoSave();
  }

  // ── Sticky Comment Pins, Text Boxes, Images & PDF Import ─────────────

  Future<void> _promptCommentPinSheet(
    BuildContext themedCtx,
    int pageIndex,
    Offset pos, {
    StudyCommentPin? existing,
  }) async {
    final result = await showMindModalSheet<_CommentPinEditResult>(
      themedCtx,
      builder: (_) => _CommentPinEditorSheet(existing: existing),
    );
    if (!mounted || result == null) return;

    final comments = _doc.pages[pageIndex].comments;
    if (result.deleted && existing != null) {
      setState(() {
        comments.removeWhere((c) => c.id == existing.id);
      });
      _scheduleAutoSave();
      return;
    }

    final text = result.text.trim();
    if (text.isEmpty) return;

    setState(() {
      if (existing != null) {
        final idx = comments.indexWhere((c) => c.id == existing.id);
        final updatedPin = existing.copyWith(
          text: text,
          colorValue: result.colorValue,
          resolved: result.resolved,
        );
        if (idx >= 0) {
          comments[idx] = updatedPin;
        } else {
          comments.add(updatedPin);
        }
      } else {
        comments.add(
          StudyCommentPin(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            x: pos.dx.clamp(28.0, _doc.pages[pageIndex].width - 28.0),
            y: pos.dy.clamp(28.0, _doc.pages[pageIndex].height - 28.0),
            text: text,
            colorValue: result.colorValue,
            resolved: result.resolved,
          ),
        );
      }
    });
    _scheduleAutoSave();
  }

  Future<void> _promptCreateTextBox(
    BuildContext themedCtx,
    int pageIndex,
    Offset pos, {
    StudyTextBox? existing,
  }) async {
    final page = _doc.pages[pageIndex];
    final result = await showMindModalSheet<_TextBoxEditResult>(
      themedCtx,
      builder: (_) => _TextBoxEditorSheet(
        existing: existing,
        initialX: existing?.x ?? pos.dx,
        initialY: existing?.y ?? pos.dy,
        pageWidth: page.width,
        pageHeight: page.height,
      ),
    );
    if (!mounted || result == null) return;

    if (result.deleted && existing != null) {
      setState(() {
        _doc.pages[pageIndex].textBoxes
            .removeWhere((b) => b.id == existing.id);
      });
      _history.record(DeleteTextBoxHistory(pageIndex, existing));
      _scheduleAutoSave();
      return;
    }

    final text = result.text.trim();
    if (text.isEmpty) return;

    setState(() {
      if (existing != null) {
        existing.text = text;
        existing.isBold = result.isBold;
        existing.fontSize = result.fontSize;
        existing.x = result.x.clamp(0.0, page.width - 80);
        existing.y = result.y.clamp(0.0, page.height - 40);
      } else {
        final box = StudyTextBox(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          x: result.x.clamp(0.0, page.width - 80),
          y: result.y.clamp(0.0, page.height - 40),
          width: 320,
          text: text,
          fontSize: result.fontSize,
          colorValue: _inkColor.toARGB32(),
          isBold: result.isBold,
        );
        _doc.pages[pageIndex].textBoxes.add(box);
        _history.record(AddTextBoxHistory(pageIndex, box));
      }
    });
    _scheduleAutoSave();
  }

  Future<void> _insertImageToPage(BuildContext themedCtx) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 92,
        maxWidth: 1920,
      );
      if (picked == null || !mounted) return;
      final rawBytes = await picked.readAsBytes();
      final compressed = await MindLocalCache.compressRasterPage(rawBytes);
      final imgId = 'img_${DateTime.now().microsecondsSinceEpoch}';
      final ext = compressed.mimeType == 'image/webp' ? 'webp' : 'png';
      final src =
          'data:${compressed.mimeType};base64,${base64Encode(compressed.bytes)}';
      await MindLocalCache.saveMedia(imgId, src);
      await StudyImageCache.loadAndCache(src, predecodedBytes: compressed.bytes);
      await MindLocalCache.enqueueMediaUpload(
        PendingMediaUpload(
          id: 'img_$imgId',
          noteId: _note.id,
          ownerId: _ownerId,
          folderId: _note.folderId,
          kind: 'page_image',
          mediaId: imgId,
          filename: '$imgId.$ext',
          mimeType: compressed.mimeType,
        ),
      );
      unawaited(MindMediaSyncWorker.instance.drainQueue());
      if (!mounted) return;
      setState(() {
        _activePage.images.add(
          StudyImageBox(
            id: imgId,
            urlOrBase64: src,
            x: 100,
            y: 120,
            width: 380,
            height: 260,
          ),
        );
      });
      _scheduleAutoSave();
    } catch (err) {
      if (!themedCtx.mounted) return;
      ScaffoldMessenger.of(themedCtx).showSnackBar(
        SnackBar(content: Text('Could not insert image: $err')),
      );
    }
  }

  Future<void> _importPdfPages(BuildContext themedCtx) async {
    if (_isImportingPdf) return;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        withData: true,
      );
      if (result == null || result.files.isEmpty || !mounted) return;

      final picked = result.files.first;
      Uint8List? pdfBytes = picked.bytes;
      if (pdfBytes == null && picked.path != null && picked.path!.isNotEmpty) {
        pdfBytes = await File(picked.path!).readAsBytes();
      }
      if (pdfBytes == null || pdfBytes.isEmpty) {
        if (themedCtx.mounted) {
          ScaffoldMessenger.of(themedCtx).showSnackBar(
            const SnackBar(content: Text('Could not read selected PDF file.')),
          );
        }
        return;
      }
      if (pdfBytes.length > MindLocalCache.maxPdfUploadBytes) {
        if (themedCtx.mounted) {
          ScaffoldMessenger.of(themedCtx).showSnackBar(
            const SnackBar(content: Text('PDF must be 20MB or smaller.')),
          );
        }
        return;
      }

      setState(() => _isImportingPdf = true);

      final importedPages = <StudyPage>[];
      final queuedPageMedia = <({String imgId, String mimeType})>[];
      Uint8List? firstThumbBytes;
      int pdfIdx = 0;
      final baseTs = DateTime.now().microsecondsSinceEpoch;

      await for (final raster in Printing.raster(pdfBytes, dpi: 135)) {
        if (!mounted) return;
        pdfIdx++;
        final pngBytes = await raster.toPng();
        final compressed = await MindLocalCache.compressRasterPage(pngBytes);
        final imgId = '${baseTs}_pdf_img_$pdfIdx';
        final dataUri =
            'data:${compressed.mimeType};base64,${base64Encode(compressed.bytes)}';
        await MindLocalCache.saveMedia(imgId, dataUri);
        queuedPageMedia.add((imgId: imgId, mimeType: compressed.mimeType));
        if (pdfIdx == 1) {
          firstThumbBytes =
              await MindLocalCache.generateThumbnail(compressed.bytes);
        }
        await StudyImageCache.loadAndCache(
          dataUri,
          predecodedBytes: compressed.bytes,
        );

        const double pageW = 1000.0;
        final aspect = raster.width > 0 ? raster.height / raster.width : 1.414;
        final double pageH = (pageW * aspect).clamp(560.0, 2200.0);

        importedPages.add(
          StudyPage(
            id: '${baseTs}_pdf_$pdfIdx',
            width: pageW,
            height: pageH,
            paperPattern: PaperPattern.none,
            paperColorValue: 0xFFFFFFFF,
            pdfPageNumber: pdfIdx,
            outlineTitle: 'PDF Page $pdfIdx',
            images: [
              StudyImageBox(
                id: imgId,
                urlOrBase64: dataUri,
                x: 0,
                y: 0,
                width: pageW,
                height: pageH,
              ),
            ],
          ),
        );
      }

      if (!mounted) return;
      if (importedPages.isEmpty) {
        setState(() => _isImportingPdf = false);
        if (themedCtx.mounted) {
          ScaffoldMessenger.of(themedCtx).showSnackBar(
            const SnackBar(content: Text('No pages found in the selected PDF.')),
          );
        }
        return;
      }

      final replaceInitialBlank = _doc.pages.length == 1 &&
          _doc.pages.first.strokes.isEmpty &&
          _doc.pages.first.textBoxes.isEmpty &&
          _doc.pages.first.images.isEmpty &&
          _doc.pages.first.comments.isEmpty;

      int jumpTarget = 0;
      setState(() {
        _doc.sourcePdfName = picked.name;
        if (replaceInitialBlank) {
          _doc.pages
            ..clear()
            ..addAll(importedPages);
          jumpTarget = 0;
        } else {
          jumpTarget = _doc.pages.length;
          _doc.pages.addAll(importedPages);
        }
        _activePageIndex = jumpTarget;
        _doc.activePageIndex = jumpTarget;
        if (_titleController.text.trim().isEmpty ||
            _titleController.text.trim() == 'Untitled Study Notebook') {
          final cleanTitle = picked.name.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), '');
          if (cleanTitle.isNotEmpty) {
            _titleController.text = cleanTitle;
          }
        }
        _isImportingPdf = false;
      });

      _scheduleAutoSave();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _jumpToPage(jumpTarget);
      });

      // Queue original PDF, thumbnail, and page images offline-first for background R2 upload
      final fileNameForUpload =
          picked.name.isNotEmpty ? picked.name : 'study_document.pdf';
      final rawPdfPath =
          await MindLocalCache.saveRawFile(fileNameForUpload, pdfBytes);
      if (rawPdfPath != null) {
        await MindLocalCache.enqueueMediaUpload(
          PendingMediaUpload(
            id: 'pdf_${_note.id}_$baseTs',
            noteId: _note.id,
            ownerId: _ownerId,
            folderId: _note.folderId,
            kind: 'pdf',
            localFilePath: rawPdfPath,
            filename: fileNameForUpload,
            mimeType: 'application/pdf',
          ),
        );
      }
      if (firstThumbBytes != null && firstThumbBytes.isNotEmpty) {
        final savedThumb =
            await MindLocalCache.saveThumbnail(_note.id, firstThumbBytes);
        if (savedThumb != null) {
          await MindLocalCache.enqueueMediaUpload(
            PendingMediaUpload(
              id: 'thumb_${_note.id}_$baseTs',
              noteId: _note.id,
              ownerId: _ownerId,
              folderId: _note.folderId,
              kind: 'thumbnail',
              localFilePath: savedThumb.path,
              filename: '${_note.id}_thumb.webp',
              mimeType: 'image/webp',
            ),
          );
        }
      }
      for (final media in queuedPageMedia) {
        final ext = media.mimeType == 'image/webp' ? 'webp' : 'png';
        await MindLocalCache.enqueueMediaUpload(
          PendingMediaUpload(
            id: 'img_${media.imgId}',
            noteId: _note.id,
            ownerId: _ownerId,
            folderId: _note.folderId,
            kind: 'page_image',
            mediaId: media.imgId,
            filename: '${media.imgId}.$ext',
            mimeType: media.mimeType,
          ),
        );
      }
      if (mounted) {
        unawaited(_saveLocalNow(pendingCloudSync: true));
        unawaited(MindMediaSyncWorker.instance.drainQueue());
      }

      if (themedCtx.mounted) {
        ScaffoldMessenger.of(themedCtx).showSnackBar(
          SnackBar(
            content: Text(
              'Imported ${importedPages.length} PDF page${importedPages.length == 1 ? '' : 's'} ready for annotation',
            ),
          ),
        );
      }
    } catch (err) {
      if (mounted) setState(() => _isImportingPdf = false);
      if (themedCtx.mounted) {
        ScaffoldMessenger.of(themedCtx).showSnackBar(
          SnackBar(content: Text('PDF import failed: $err')),
        );
      }
    }
  }

  // ── Page Operations (Add, Duplicate, Delete, Bookmark) ───────────────

  void _addStudyPage({bool jumpToNew = true}) {
    HapticFeedback.selectionClick();
    final template = _activePage;
    setState(() {
      _doc.pages.add(
        StudyPage(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          paperPattern: template.paperPattern == PaperPattern.none &&
                  template.pdfPageNumber != null
              ? PaperPattern.lined
              : template.paperPattern,
          paperColorValue: template.paperColorValue,
          outlineTitle: 'Page ${_doc.pages.length + 1}',
        ),
      );
      _activePageIndex = _doc.pages.length - 1;
      _doc.activePageIndex = _activePageIndex;
    });
    _scheduleAutoSave();
    if (jumpToNew) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _jumpToPage(_activePageIndex);
      });
    }
  }

  void _duplicatePage(int index) {
    if (index < 0 || index >= _doc.pages.length) return;
    HapticFeedback.selectionClick();
    final src = _doc.pages[index];
    final ts = DateTime.now().microsecondsSinceEpoch;
    final cloned = StudyPage(
      id: '${ts}_dup',
      width: src.width,
      height: src.height,
      paperPattern: src.paperPattern,
      paperColorValue: src.paperColorValue,
      isBookmarked: src.isBookmarked,
      pdfPageNumber: src.pdfPageNumber,
      outlineTitle: src.outlineTitle != null
          ? '${src.outlineTitle} (Copy)'
          : 'Page ${index + 1} (Copy)',
      strokes: [
        for (int i = 0; i < src.strokes.length; i++)
          src.strokes[i].shiftedCopy(Offset.zero, newId: '${ts}_s_$i'),
      ],
      textBoxes: [
        for (int i = 0; i < src.textBoxes.length; i++)
          StudyTextBox(
            id: '${ts}_tb_$i',
            x: src.textBoxes[i].x,
            y: src.textBoxes[i].y,
            width: src.textBoxes[i].width,
            text: src.textBoxes[i].text,
            fontSize: src.textBoxes[i].fontSize,
            colorValue: src.textBoxes[i].colorValue,
            isBold: src.textBoxes[i].isBold,
          ),
      ],
      images: [
        for (int i = 0; i < src.images.length; i++)
          StudyImageBox(
            id: '${ts}_img_$i',
            urlOrBase64: src.images[i].urlOrBase64,
            x: src.images[i].x,
            y: src.images[i].y,
            width: src.images[i].width,
            height: src.images[i].height,
          ),
      ],
      comments: [
        for (int i = 0; i < src.comments.length; i++)
          src.comments[i].copyWith(id: '${ts}_cm_$i'),
      ],
    );

    setState(() {
      _doc.pages.insert(index + 1, cloned);
      _activePageIndex = index + 1;
      _doc.activePageIndex = _activePageIndex;
    });
    _scheduleAutoSave();
  }

  void _deletePage(int index) {
    if (_doc.pages.length <= 1 || index < 0 || index >= _doc.pages.length) {
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _doc.pages.removeAt(index);
      _activePageIndex = math.max(0, math.min(_activePageIndex, _doc.pages.length - 1));
      _doc.activePageIndex = _activePageIndex;
    });
    _scheduleAutoSave();
  }

  void _togglePageBookmark(int index) {
    if (index < 0 || index >= _doc.pages.length) return;
    HapticFeedback.selectionClick();
    setState(() {
      _doc.pages[index].isBookmarked = !_doc.pages[index].isBookmarked;
    });
    _scheduleAutoSave();
  }

  // ── Study Workflow: Mark Important & AI Summarize ────────────────────

  List<String> _collectCanvasTextSnippets() {
    final texts = <String>[];
    for (final page in _doc.pages) {
      for (final tb in page.textBoxes) {
        final t = tb.text.trim();
        if (t.isNotEmpty) texts.add(t);
      }
      for (final cm in page.comments) {
        final t = cm.text.trim();
        if (t.isNotEmpty) texts.add('Pin: $t');
      }
    }
    return texts;
  }

  Future<void> _openMarkImportantSheet(BuildContext themedCtx) async {
    final textCandidates = _collectCanvasTextSnippets();
    final updated = await showMindModalSheet<NoteItem>(
      themedCtx,
      builder: (_) => _MarkImportantSheet(
        note: _note,
        pageTextCandidates: textCandidates,
      ),
    );
    if (updated != null && mounted) {
      setState(() => _note = updated);
    }
    if (updated != null && themedCtx.mounted) {
      ScaffoldMessenger.of(themedCtx).showSnackBar(
        SnackBar(
          content: Text(
            updated.isImportant
                ? 'Saved to Important Hub'
                : 'Updated Important Hub pin',
          ),
        ),
      );
    }
  }

  Future<void> _runAiSummarize(BuildContext themedCtx) async {
    if (_isSummarizing) return;
    HapticFeedback.selectionClick();
    setState(() => _isSummarizing = true);

    try {
      if (_isDirty) {
        await _saveNow(silent: true);
      }
      final snippets = _collectCanvasTextSnippets();
      final extraText = [
        if (_doc.sourcePdfName != null && _doc.sourcePdfName!.isNotEmpty)
          'Source PDF: ${_doc.sourcePdfName}',
        if (snippets.isNotEmpty) snippets.join('\n'),
        if (_note.markedSnippet != null && _note.markedSnippet!.trim().isNotEmpty)
          'Marked Highlight: ${_note.markedSnippet!.trim()}',
      ].join('\n\n');

      await ref.read(mindNotesProvider.notifier).summarizeNote(
            _note.id,
            extraText: extraText.trim().isEmpty ? null : extraText.trim(),
          );

      final bundle = ref.read(mindNotesProvider).valueOrNull;
      NoteItem? refreshed;
      if (bundle != null) {
        for (final n in bundle.notes) {
          if (n.id == _note.id) {
            refreshed = n;
            break;
          }
        }
      }

      if (!themedCtx.mounted) return;
      if (refreshed != null) {
        _note = refreshed;
      }

      final summaryText = (_note.aiSummary ?? '').trim();
      final effectiveSummary = summaryText.isNotEmpty
          ? summaryText
          : _buildLocalFallbackSummary(snippets);

      await _openStudySummarySheet(themedCtx, effectiveSummary);
    } catch (err) {
      if (!themedCtx.mounted) return;
      final snippets = _collectCanvasTextSnippets();
      if ((_note.aiSummary ?? '').trim().isNotEmpty) {
        await _openStudySummarySheet(themedCtx, _note.aiSummary!.trim());
      } else {
        ScaffoldMessenger.of(themedCtx).showSnackBar(
          SnackBar(content: Text('Could not generate summary: $err')),
        );
        if (snippets.isNotEmpty) {
          await _openStudySummarySheet(
            themedCtx,
            _buildLocalFallbackSummary(snippets),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isSummarizing = false);
    }
  }

  String _buildLocalFallbackSummary(List<String> snippets) {
    final title = _titleController.text.trim().isEmpty
        ? 'Study Notebook'
        : _titleController.text.trim();
    final lines = <String>[
      'Core Idea: $title${_note.studySubject != null ? ' (${_note.studySubject})' : ''}.',
      if (_note.markedSnippet != null && _note.markedSnippet!.trim().isNotEmpty)
        '• Key Cue: ${_note.markedSnippet!.trim()}',
      for (final s in snippets.take(5)) '• $s',
      if (snippets.isEmpty)
        '• Your notes and highlights are saved across ${_doc.pages.length} page(s). Add a bit more text for a fuller summary.',
    ];
    return lines.join('\n');
  }

  Future<void> _openStudySummarySheet(
    BuildContext themedCtx,
    String summaryText,
  ) async {
    final deckDefault = _note.studySubject?.trim().isNotEmpty == true
        ? _note.studySubject!.trim()
        : (_titleController.text.trim().isEmpty
            ? 'General'
            : _titleController.text.trim());

    await showMindModalSheet<void>(
      themedCtx,
      builder: (_) => _StudySummarySheet(
        noteTitle: _titleController.text.trim().isEmpty
            ? 'Study Notebook'
            : _titleController.text.trim(),
        summaryText: summaryText,
        defaultDeck: deckDefault,
        noteId: _note.id,
        onOpenCustomFlashcard: () => _promptCreateFlashcardFromNote(themedCtx),
      ),
    );
  }

  Future<void> _promptCreateFlashcardFromNote(BuildContext themedCtx) async {
    final deckDefault = _note.studySubject?.isNotEmpty == true
        ? _note.studySubject!
        : _titleController.text.trim();
    final createdDeck = await showMindModalSheet<String>(
      themedCtx,
      builder: (_) => _CreateFlashcardFromCanvasSheet(
        initialDeck: deckDefault.isEmpty ? 'General' : deckDefault,
        noteId: _note.id,
      ),
    );
    if (createdDeck != null && themedCtx.mounted) {
      ScaffoldMessenger.of(themedCtx).showSnackBar(
        SnackBar(content: Text('Added flashcard to "$createdDeck" deck')),
      );
    }
  }

  // ── Page Outline & Bookmarks Drawer Sheet ────────────────────────────

  void _reorderPage(int oldIndex, int newIndex) {
    if (oldIndex == newIndex || _doc.pages.length <= 1) return;
    final pages = _doc.pages;
    if (oldIndex < 0 || oldIndex >= pages.length) return;
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    target = target.clamp(0, pages.length - 1);
    if (target == oldIndex) return;

    final activePageId = pages[_activePageIndex].id;
    setState(() {
      final moved = pages.removeAt(oldIndex);
      pages.insert(target, moved);
      final newActive = pages.indexWhere((p) => p.id == activePageId);
      if (newActive >= 0) {
        _activePageIndex = newActive;
        _doc.activePageIndex = newActive;
      }
      _lassoPath = null;
      _selectedStrokeIds.clear();
    });
    _scheduleAutoSave();
  }

  void _openPageOutlineSheet(BuildContext themedCtx) {
    showMindModalSheet<void>(
      themedCtx,
      builder: (sheetCtx) => _PageOutlineSheet(
        doc: _doc,
        activePageIndex: _activePageIndex,
        smartInvert: ref.read(mindSmartInvertProvider),
        onSelectPage: (idx) {
          Navigator.of(sheetCtx).pop();
          _jumpToPage(idx);
        },
        onToggleBookmark: (idx) => _togglePageBookmark(idx),
        onDuplicatePage: (idx) => _duplicatePage(idx),
        onDeletePage: (idx) => _deletePage(idx),
        onReorderPage: _reorderPage,
        onAddPage: () {
          _addStudyPage(jumpToNew: false);
        },
        onImportPdf: () {
          Navigator.of(sheetCtx).pop();
          _importPdfPages(themedCtx);
        },
        onOpenPaperSettings: () {
          Navigator.of(sheetCtx).pop();
          _showPaperAndPageSheet(themedCtx);
        },
      ),
    );
  }

  // ── Page Manager & Paper Settings ────────────────────────────────────

  void _showPaperAndPageSheet(BuildContext themedCtx) {
    final c = FinanceColors.of(themedCtx);
    showMindModalSheet<void>(
      themedCtx,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setSheetState) => FinanceModalSheet(
          title: 'Pages & Study Paper',
          titleLeading: Icon(LucideIcons.layers, size: 18, color: c.accent),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PAPER TEMPLATE (PAGE ${_activePageIndex + 1})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: c.textTertiary,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: PaperPattern.values.map((pattern) {
                  final selected = _activePage.paperPattern == pattern;
                  return TdPressable(
                    onTap: () {
                      setState(() => _activePage.paperPattern = pattern);
                      setSheetState(() {});
                      _scheduleAutoSave();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selected ? c.accentSoft : c.bgSecondary,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected ? c.accent : c.borderButton,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            pattern.icon,
                            size: 14,
                            color: selected ? c.accent : c.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            pattern.label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: selected ? c.accent : c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(
                'PAPER TINT',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: c.textTertiary,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: kStudyPaperColors.map((preset) {
                  final selected =
                      _activePage.paperColorValue == preset.colorValue;
                  final presetColor = Color(preset.colorValue);
                  final checkColor = isDarkPaperColor(presetColor)
                      ? Colors.white
                      : c.accent;
                  return Tooltip(
                    message: preset.name,
                    child: TdPressable(
                      onTap: () {
                        setState(
                          () => _activePage.paperColorValue = preset.colorValue,
                        );
                        setSheetState(() {});
                        _scheduleAutoSave();
                      },
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: presetColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected ? c.accent : c.borderButtonHover,
                            width: selected ? 2.5 : 1,
                          ),
                        ),
                        child: selected
                            ? Icon(LucideIcons.check, size: 15, color: checkColor)
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (!_isPdfOrImagePage(_activePageIndex)) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(LucideIcons.expand, size: 15, color: c.cyan),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Continuous Vertical Page',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                          Text(
                            'Auto-extend page length as you scroll or write',
                            style: TextStyle(fontSize: 11, color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: _fullWidthInfiniteY,
                      onChanged: (v) {
                        setState(() => _fullWidthInfiniteY = v);
                        setSheetState(() {});
                      },
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              Divider(height: 1, color: c.separator),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text(
                    'NOTEBOOK PAGES (${_doc.pages.length})',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: c.textTertiary,
                    ),
                  ),
                  const Spacer(),
                  TdPressable(
                    onTap: () {
                      _addStudyPage(jumpToNew: false);
                      setSheetState(() {});
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: c.accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(LucideIcons.plus, size: 13, color: c.accent),
                          const SizedBox(width: 4),
                          Text(
                            'Add Page',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: c.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 68,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _doc.pages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final page = _doc.pages[idx];
                    final isCurrent = idx == _activePageIndex;
                    return TdPressable(
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
                        _jumpToPage(idx);
                      },
                      child: Container(
                        width: 78,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isCurrent ? c.accentSoft : c.bgSecondary,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isCurrent ? c.accent : c.borderButton,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (page.isBookmarked) ...[
                                  Icon(LucideIcons.star, size: 11, color: c.amber),
                                  const SizedBox(width: 3),
                                ],
                                Flexible(
                                  child: Text(
                                    page.pdfPageNumber != null
                                        ? 'PDF ${page.pdfPageNumber}'
                                        : 'Page ${idx + 1}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: isCurrent ? c.accent : c.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              page.paperPattern.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                color: c.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _doc.pages.length > 1
                          ? () {
                              _deletePage(_activePageIndex);
                              setSheetState(() {});
                            }
                          : null,
                      icon: Icon(LucideIcons.trash2, size: 15, color: c.rose),
                      label: Text('Delete Page', style: TextStyle(color: c.rose)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        _exportActivePagePng(themedCtx);
                      },
                      icon: const Icon(LucideIcons.download, size: 15),
                      label: const Text('Export PNG'),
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

  Future<void> _exportActivePagePng(BuildContext themedCtx) async {
    try {
      final page = _activePage;
      final smartInvert = ref.read(mindSmartInvertProvider);
      final c = FinanceColors.of(themedCtx);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final size = page.size;

      PaperPatternPainter(
        invert: smartInvert,
        backgroundColor: page.paperColor,
        pattern: page.paperPattern,
      ).paint(canvas, size);

      for (final imgBox in page.images) {
        final decoded =
            await StudyImageCache.loadAndCache(imgBox.urlOrBase64);
        if (decoded != null) {
          final imgSize = Size(decoded.width.toDouble(), decoded.height.toDouble());
          final fitted = applyBoxFit(BoxFit.contain, imgSize, imgBox.rect.size);
          final srcRect = Alignment.center.inscribe(fitted.source, Offset.zero & imgSize);
          final dstRect = Alignment.center.inscribe(fitted.destination, imgBox.rect);
          final p = Paint()..filterQuality = FilterQuality.medium;
          if (smartInvert) {
            p.colorFilter = const ColorFilter.matrix(<double>[
              -1, 0, 0, 0, 255,
              0, -1, 0, 0, 255,
              0, 0, -1, 0, 255,
              0, 0, 0, 1, 0,
            ]);
          }
          canvas.drawImageRect(decoded, srcRect, dstRect, p);
        }
      }

      StudyCanvasPainter(
        invert: smartInvert,
        strokes: page.strokes,
        laserStrokes: const [],
        currentStroke: null,
        detectedShapePreview: null,
        lassoPath: null,
        selectedStrokeIds: const {},
        accentColor: c.accent,
        pageIndex: _activePageIndex,
        totalPages: _doc.pages.length,
        showPageIndicator: true,
        pdfPageNumber: page.pdfPageNumber,
        isBookmarked: page.isBookmarked,
        outlineTitle: page.outlineTitle,
      ).paint(canvas, size);

      for (final box in page.textBoxes) {
        final tp = TextPainter(
          text: TextSpan(
            text: box.text,
            style: TextStyle(
              fontSize: box.fontSize,
              fontWeight: box.isBold ? FontWeight.w700 : FontWeight.w500,
              color: Color(box.colorValue).withSaberInversion(smartInvert),
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: box.width);
        tp.paint(canvas, Offset(box.x, box.y));
      }

      final picture = recorder.endRecording();
      final img = await picture.toImage(size.width.toInt(), size.height.toInt());
      final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final dir = await getApplicationDocumentsDirectory();
      final safeName = (_titleController.text.trim().isEmpty
              ? 'study_page'
              : _titleController.text.trim())
          .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
      final file = File(
        '${dir.path}/${safeName}_p${_activePageIndex + 1}.png',
      );
      await file.writeAsBytes(byteData.buffer.asUint8List());

      if (!themedCtx.mounted) return;
      ScaffoldMessenger.of(themedCtx).showSnackBar(
        SnackBar(content: Text('Exported page PNG to ${file.path}')),
      );
    } catch (err) {
      if (!themedCtx.mounted) return;
      ScaffoldMessenger.of(themedCtx).showSnackBar(
        SnackBar(content: Text('Export failed: $err')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final studioSurroundDark = ref.watch(mindCanvasBackdropDarkProvider);
    final smartInvert = ref.watch(mindSmartInvertProvider);
    final stylusOnly = ref.watch(mindStylusOnlyProvider);

    final studioTheme = FinanceTheme.build(
      studioSurroundDark ? Brightness.dark : Brightness.light,
    );
    final c = studioTheme.extension<FinanceColors>()!;
    final isWide = isTabletOrDesktop(context);
    final isActivePdfOrImage = _isPdfOrImagePage(_activePageIndex);

    final surroundColor =
        studioSurroundDark ? const Color(0xFF06070B) : const Color(0xFFE5ECF5);

    final inputMode = ref.watch(mindInputModeProvider);
    final stylusDetected = ref.watch(mindActiveStylusDetectedProvider);
    final effectiveMode = (inputMode == StudyInputMode.smartAuto)
        ? (stylusDetected ? StudyInputMode.stylus : StudyInputMode.universal)
        : inputMode;
    final hasTouchPointer =
        _activePointers.values.any((k) => k == PointerDeviceKind.touch);
    final isStylusDrawing = _drawingPointerId != null &&
        _activePointers[_drawingPointerId] != PointerDeviceKind.touch;
    final allowPanOrScroll = _tool == StudyToolType.pan ||
        (isActivePdfOrImage && !_pdfAnnotateEnabled) ||
        _activePointers.length >= 2 ||
        (effectiveMode == StudyInputMode.stylus &&
            !isStylusDrawing &&
            (_activePointers.isEmpty || hasTouchPointer));

    final bookmarkedCount =
        _doc.pages.where((p) => p.isBookmarked).length;

    return Theme(
      data: studioTheme,
      child: Builder(
        builder: (themedCtx) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            SessionStateStore.update(clearOpenNote: true, immediate: true);
            if (_isDirty) await _saveNow();
            if (themedCtx.mounted) Navigator.of(themedCtx).pop(_note);
          },
          child: Scaffold(
            backgroundColor: surroundColor,
            body: SafeArea(
              child: Stack(
                children: [
                  Column(
                    children: [
                      // ── Minimal GoodNotes-Style Top Header (Auto-hides on mobile scroll or Focus Mode) ──
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        height: (!_focusMode && (isWide || _mobileHeaderVisible)) ? null : 0,
                        clipBehavior: Clip.hardEdge,
                        decoration: const BoxDecoration(),
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 180),
                          opacity: (!_focusMode && (isWide || _mobileHeaderVisible)) ? 1.0 : 0.0,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(10, 6, 10, 4),
                            child: FinanceGlassPill(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              child: Row(
                            children: [
                              TdPressable(
                                onTap: () async {
                                  SessionStateStore.update(
                                    clearOpenNote: true,
                                    immediate: true,
                                  );
                                  if (_isDirty) await _saveNow();
                                  if (themedCtx.mounted) {
                                    Navigator.of(themedCtx).pop(_note);
                                  }
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(
                                    LucideIcons.arrowLeft,
                                    size: 18,
                                    color: c.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: _isEditingTitle
                                    ? Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: c.isDark
                                              ? Colors.white.withValues(alpha: 0.09)
                                              : Colors.black.withValues(alpha: 0.06),
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(
                                            color: c.accent.withValues(alpha: 0.55),
                                            width: 1,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: TextField(
                                                controller: _titleController,
                                                focusNode: _titleFocusNode,
                                                autofocus: true,
                                                onChanged: (_) => _scheduleAutoSave(),
                                                onSubmitted: (_) {
                                                  setState(() => _isEditingTitle = false);
                                                  _scheduleAutoSave();
                                                },
                                                maxLines: 1,
                                                style: FinanceTypography.display(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                  color: c.textPrimary,
                                                ),
                                                decoration: InputDecoration(
                                                  hintText: 'Notebook title...',
                                                  isDense: true,
                                                  filled: false,
                                                  border: InputBorder.none,
                                                  enabledBorder: InputBorder.none,
                                                  focusedBorder: InputBorder.none,
                                                  contentPadding: EdgeInsets.zero,
                                                  hintStyle: TextStyle(color: c.textTertiary),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            TdPressable(
                                              onTap: () {
                                                _titleFocusNode.unfocus();
                                                setState(() => _isEditingTitle = false);
                                                _scheduleAutoSave();
                                              },
                                              child: Icon(
                                                LucideIcons.check,
                                                size: 16,
                                                color: c.emerald,
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    : Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              _titleController.text.trim().isEmpty
                                                  ? 'Untitled Study Notebook'
                                                  : _titleController.text.trim(),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: FinanceTypography.display(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                                color: c.textPrimary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Tooltip(
                                            message: 'Rename notebook',
                                            child: TdPressable(
                                              onTap: () {
                                                setState(() => _isEditingTitle = true);
                                                WidgetsBinding.instance
                                                    .addPostFrameCallback((_) {
                                                  if (mounted) {
                                                    _titleFocusNode.requestFocus();
                                                  }
                                                });
                                              },
                                              child: Container(
                                                padding: const EdgeInsets.all(5),
                                                decoration: BoxDecoration(
                                                  color: c.isDark
                                                      ? Colors.white.withValues(alpha: 0.08)
                                                      : Colors.black.withValues(alpha: 0.05),
                                                  borderRadius: BorderRadius.circular(8),
                                                  border: Border.all(
                                                    color: c.separator,
                                                  ),
                                                ),
                                                child: Icon(
                                                  LucideIcons.pencil,
                                                  size: 12.5,
                                                  color: c.textSecondary,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                              ),
                              if (_isImportingPdf || _isSaving || _pendingCloudSync) ...[
                                const SizedBox(width: 6),
                                Tooltip(
                                  message: _isImportingPdf
                                      ? 'Importing PDF...'
                                      : (_isSaving
                                          ? 'Saving...'
                                          : 'Saved locally · pending cloud sync'),
                                  child: _isImportingPdf || _isSaving
                                      ? SizedBox(
                                          width: 13,
                                          height: 13,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.8,
                                            color: c.accent,
                                          ),
                                        )
                                      : Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: c.amber,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                ),
                              ],
                              const SizedBox(width: 6),
                              // Page navigation chip (< Page X / Y >)
                              Container(
                                decoration: BoxDecoration(
                                  color: c.accentSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_doc.pages.length > 1)
                                      TdPressable(
                                        onTap: _activePageIndex > 0
                                            ? () => _jumpToPage(_activePageIndex - 1)
                                            : null,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 5,
                                          ),
                                          child: Icon(
                                            LucideIcons.chevronLeft,
                                            size: 13,
                                            color: _activePageIndex > 0
                                                ? c.accent
                                                : c.textTertiary.withValues(alpha: 0.4),
                                          ),
                                        ),
                                      ),
                                    TdPressable(
                                      onTap: () => _showPaperAndPageSheet(themedCtx),
                                      child: Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: _doc.pages.length > 1 ? 4 : 9,
                                          vertical: 5,
                                        ),
                                        child: Text(
                                          'Page ${_activePageIndex + 1} / ${_doc.pages.length}',
                                          style: FinanceTypography.mono(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: c.accent,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (_doc.pages.length > 1)
                                      TdPressable(
                                        onTap: _activePageIndex < _doc.pages.length - 1
                                            ? () => _jumpToPage(_activePageIndex + 1)
                                            : null,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 5,
                                          ),
                                          child: Icon(
                                            LucideIcons.chevronRight,
                                            size: 13,
                                            color: _activePageIndex < _doc.pages.length - 1
                                                ? c.accent
                                                : c.textTertiary.withValues(alpha: 0.4),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 4),
                              // Quick Scroll / Draw toggle
                              Tooltip(
                                message: _tool == StudyToolType.pan
                                    ? 'Scroll Mode active — tap to draw'
                                    : 'Draw Mode active — tap to scroll',
                                child: TdPressable(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setState(() {
                                      if (_tool == StudyToolType.pan) {
                                        final restore = _previousTool == StudyToolType.pan
                                            ? StudyToolType.ballpointPen
                                            : _previousTool;
                                        _selectTool(restore);
                                      } else {
                                        _selectTool(StudyToolType.pan);
                                      }
                                      _showToolOptions = false;
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.all(7),
                                    child: Icon(
                                      _tool == StudyToolType.pan
                                          ? LucideIcons.hand
                                          : LucideIcons.penTool,
                                      size: 16,
                                      color: _tool == StudyToolType.pan
                                          ? c.emerald
                                          : c.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              // Outline / Bookmarks button
                              Tooltip(
                                message: 'Outline & Bookmarks',
                                child: TdPressable(
                                  onTap: () => _openPageOutlineSheet(themedCtx),
                                  child: Padding(
                                    padding: const EdgeInsets.all(7),
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Icon(
                                          LucideIcons.panelLeft,
                                          size: 17,
                                          color: bookmarkedCount > 0
                                              ? c.amber
                                              : c.textSecondary,
                                        ),
                                        if (bookmarkedCount > 0)
                                          Positioned(
                                            right: -2,
                                            top: -2,
                                            child: Container(
                                              width: 6,
                                              height: 6,
                                              decoration: BoxDecoration(
                                                color: c.amber,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              // Focus Mode toggle (distraction-free reading)
                              Tooltip(
                                message: _focusMode
                                    ? 'Exit Focus Mode'
                                    : 'Focus Mode (hide chrome)',
                                child: TdPressable(
                                  onTap: _toggleFocusMode,
                                  child: Padding(
                                    padding: const EdgeInsets.all(7),
                                    child: Icon(
                                      _focusMode
                                          ? LucideIcons.minimize2
                                          : LucideIcons.maximize2,
                                      size: 16,
                                      color: _focusMode
                                          ? c.accent
                                          : c.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                              // Overflow Notebook Options sheet
                              Tooltip(
                                message: 'Notebook Options',
                                child: TdPressable(
                                  onTap: () => _showNotebookOptionsSheet(
                                    themedCtx,
                                    c: c,
                                    smartInvert: smartInvert,
                                    studioSurroundDark: studioSurroundDark,
                                    stylusOnly: stylusOnly,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(7),
                                    child: Icon(
                                      LucideIcons.slidersHorizontal,
                                      size: 17,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                        ),
                      ),

                      // ── Multi-Page Vertical Scroll + Pinch-Zoom Study Canvas ──
                      Expanded(
                        child: LayoutBuilder(
                          key: _viewportKey,
                          builder: (layoutCtx, constraints) {
                            final expandBlankX =
                                _fullWidthInfiniteY && !isActivePdfOrImage;
                            final sidePad = expandBlankX
                                ? 12.0
                                : (_focusMode
                                    ? 12.0
                                    : (isWide ? 96.0 : 20.0));
                            final screenW = constraints.maxWidth - sidePad;
                            _lastDisplayW = expandBlankX
                                ? screenW.clamp(240.0, double.infinity)
                                : (_focusMode
                                    ? screenW.clamp(240.0, 1080.0)
                                    : math.min(screenW, 820.0).clamp(240.0, 820.0));
                            _lastTopPadding = _focusMode ? 6.0 : 10.0;

                            return Stack(
                              children: [
                                Listener(
                                  behavior: HitTestBehavior.translucent,
                                  onPointerDown: _onGlobalPointerDown,
                                  onPointerUp: _onGlobalPointerUpOrCancel,
                                  onPointerCancel: _onGlobalPointerUpOrCancel,
                                  child: InteractiveViewer(
                                    transformationController: _transformCtrl,
                                    minScale: 0.5,
                                    maxScale: 6.0,
                                    boundaryMargin: const EdgeInsets.symmetric(
                                      horizontal: 260,
                                      vertical: 160,
                                    ),
                                    clipBehavior: Clip.hardEdge,
                                    // When at default fit-width zoom, let SingleChildScrollView
                                    // own vertical paging smoothly; when zoomed in, enable
                                    // free horizontal + vertical panning.
                                    panEnabled: allowPanOrScroll && _currentScale > 1.02,
                                    scaleEnabled: true,
                                    child: SingleChildScrollView(
                                      controller: _scrollCtrl,
                                      physics: allowPanOrScroll
                                          ? const BouncingScrollPhysics(
                                              parent: AlwaysScrollableScrollPhysics(),
                                            )
                                          : const NeverScrollableScrollPhysics(),
                                      padding: EdgeInsets.fromLTRB(
                                        _focusMode ? 6 : (isWide ? 68 : 10),
                                        _lastTopPadding,
                                        _focusMode ? 6 : 10,
                                        _focusMode ? 36 : (isWide ? 56 : 86),
                                      ),
                                      child: Center(
                                        child: Column(
                                          children: [
                                            for (int i = 0; i < _doc.pages.length; i++) ...[
                                              _buildPageWidget(
                                                themedCtx: themedCtx,
                                                pageIndex: i,
                                                page: _doc.pages[i],
                                                displayW: _lastDisplayW,
                                                c: c,
                                                smartInvert: smartInvert,
                                                stylusOnly: stylusOnly,
                                              ),
                                              const SizedBox(
                                                height: _kPageVerticalSpacing,
                                              ),
                                            ],
                                            _buildAddPageFooterCard(
                                              themedCtx: themedCtx,
                                              displayW: _lastDisplayW,
                                              c: c,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),

                  // ── Lasso Selection Action Bar ─────────────────────────
                  if (_selectedStrokeIds.isNotEmpty)
                    Positioned(
                      left: isWide ? 84 : 14,
                      right: 14,
                      bottom: isWide ? 18 : 84,
                      child: Center(
                        child: FinanceGlassPill(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${_selectedStrokeIds.length} selected · Drag to move',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: c.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                for (final color in kStudyInkColors.take(5))
                                  Padding(
                                    padding: const EdgeInsets.only(right: 5),
                                    child: GestureDetector(
                                      onTap: () => _recolorSelection(color),
                                      child: Container(
                                        width: 18,
                                        height: 18,
                                        decoration: BoxDecoration(
                                          color: color.withSaberInversion(smartInvert),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white.withValues(alpha: 0.4),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(LucideIcons.copy, size: 16, color: c.cyan),
                                  onPressed: _duplicateSelection,
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(LucideIcons.trash2, size: 16, color: c.rose),
                                  onPressed: _deleteSelection,
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(LucideIcons.x, size: 16, color: c.textSecondary),
                                  onPressed: () {
                                    setState(() {
                                      _selectedStrokeIds.clear();
                                      _lassoPath = null;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                  // ── Color & Stroke Width Popover (Clean, non-overlapping, glassmorphic) ──
                  if (_showToolOptions)
                    Positioned(
                      left: isWide ? 66 : 12,
                      right: isWide ? null : 12,
                      bottom: 16,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 320),
                        child: GlassmorphicToolbarSurface(
                          isDark: studioSurroundDark,
                          borderRadius: 18,
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '${_tool.label} Size & Color',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                  const Spacer(),
                                  TdPressable(
                                    onTap: () =>
                                        setState(() => _showToolOptions = false),
                                    child: Icon(
                                      LucideIcons.x,
                                      size: 16,
                                      color: c.textTertiary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ThicknessProgressSlider(
                                label: '${_tool.label} Thickness',
                                value: _activeToolSize.clamp(1.0, 100.0),
                                min: 1.0,
                                max: 100.0,
                                isEraser: _tool == StudyToolType.eraser,
                                color: _tool == StudyToolType.highlighter
                                    ? _highlighterColor.withSaberInversion(smartInvert)
                                    : _inkColor.withSaberInversion(smartInvert),
                                onChanged: (val) {
                                  setState(() {
                                    if (_tool == StudyToolType.highlighter) {
                                      _highlighterSize = val;
                                    } else if (_tool == StudyToolType.eraser) {
                                      _eraserSize = val;
                                    } else {
                                      _penSize = val;
                                    }
                                  });
                                },
                              ),
                              const SizedBox(height: 8),
                              if (_tool != StudyToolType.eraser &&
                                  _tool != StudyToolType.lasso &&
                                  _tool != StudyToolType.pan &&
                                  _tool != StudyToolType.comment)
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: (_tool == StudyToolType.highlighter
                                          ? kStudyHighlighterColors
                                          : kStudyInkColors)
                                      .map((clr) {
                                    final isSelected =
                                        _activeToolColor.toARGB32() == clr.toARGB32();
                                    return GestureDetector(
                                      onTap: () {
                                        setState(() {
                                          if (_tool == StudyToolType.highlighter) {
                                            _highlighterColor = clr;
                                          } else {
                                            _inkColor = clr;
                                          }
                                        });
                                      },
                                      child: Container(
                                        width: 28,
                                        height: 28,
                                        decoration: BoxDecoration(
                                          color: clr.withSaberInversion(smartInvert),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: isSelected
                                                ? c.accent
                                                : c.borderButtonHover,
                                            width: isSelected ? 2.5 : 1,
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // ── Floating Header Restore Chip on Mobile ────────────
                  if (!_focusMode && !isWide && !_mobileHeaderVisible)
                    Positioned(
                      top: 8,
                      left: 12,
                      child: TdPressable(
                        onTap: () => setState(() => _mobileHeaderVisible = true),
                        child: GlassmorphicToolbarSurface(
                          isDark: studioSurroundDark,
                          borderRadius: 999,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.chevronDown, size: 14, color: c.textPrimary),
                              const SizedBox(width: 4),
                              Text(
                                '${_activePageIndex + 1}/${_doc.pages.length}',
                                style: FinanceTypography.mono(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: c.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // ── Floating Focus Mode Exit Pill ───────────────────────
                  if (_focusMode)
                    Positioned(
                      top: 10,
                      right: 12,
                      child: TdPressable(
                        onTap: _toggleFocusMode,
                        child: GlassmorphicToolbarSurface(
                          isDark: studioSurroundDark,
                          borderRadius: 999,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          accentBorderColor: c.accent.withValues(alpha: 0.55),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LucideIcons.minimize2,
                                size: 13,
                                color: c.accent,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'Exit Focus',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: studioSurroundDark
                                      ? Colors.white
                                      : const Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // ── TOOLBAR 1: Quick Controls (Fountain/Palm Guard, Theme, Focus) ──
                  // Glassmorphic, draggable to any edge, auto-collapses into a glowing dot.
                  Positioned.fill(
                    child: SmartDraggableToolbarHost(
                      key: ValueKey('primary_toolbar_$_focusMode'),
                      hidden: _toolbarsHidden,
                      initialEdge: ToolbarDockEdge.top,
                      initialOffsetRatio: 0.5,
                      topSafePadding: _focusMode ? 12 : (isWide ? 60 : 54),
                      bottomSafePadding: 14,
                      sideSafePadding: 10,
                      isDark: studioSurroundDark,
                      dotIcon: inputMode == StudyInputMode.smartAuto
                          ? LucideIcons.sparkles
                          : LucideIcons.shieldCheck,
                      dotTooltip: inputMode == StudyInputMode.smartAuto
                          ? 'Show Smart Auto & Quick Controls'
                          : 'Show Quick Controls (Pen & Palm Guard)',
                      accentColor: inputMode == StudyInputMode.smartAuto
                          ? (stylusDetected ? c.emerald : c.cyan)
                          : c.emerald,
                      autoCollapseAfter: const Duration(seconds: 10),
                      collapsedDotSize: 34,
                      builder: (ctx, axis, isExpanded, onInteract) {
                        final isVertical = axis == Axis.vertical;
                        final items = _buildQuickControlItems(
                          themedCtx: themedCtx,
                          c: c,
                          smartInvert: smartInvert,
                          studioSurroundDark: studioSurroundDark,
                          stylusOnly: stylusOnly,
                          isVertical: isVertical,
                          onInteract: onInteract,
                        );
                        return GlassmorphicToolbarSurface(
                          isDark: studioSurroundDark,
                          borderRadius: 999,
                          padding: EdgeInsets.symmetric(
                            horizontal: isVertical ? 4 : 7,
                            vertical: isVertical ? 7 : 4,
                          ),
                          child: isVertical
                              ? SingleChildScrollView(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _toolbarDragHandle(isVertical: true, isDark: studioSurroundDark),
                                      ...items,
                                    ],
                                  ),
                                )
                              : SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _toolbarDragHandle(isVertical: false, isDark: studioSurroundDark),
                                      ...items,
                                    ],
                                  ),
                                ),
                        );
                      },
                    ),
                  ),

                  // ── TOOLBAR 2: Single-Row Samsung Notes Floating Toolbar ──
                  Positioned.fill(
                    child: SmartDraggableToolbarHost(
                      key: ValueKey('secondary_toolbar_$_focusMode'),
                      hidden: _toolbarsHidden,
                      initialEdge: _focusMode
                          ? ToolbarDockEdge.bottom
                          : ToolbarDockEdge.top,
                      initialOffsetRatio: 0.5,
                      topSafePadding: _focusMode ? 12 : (isWide ? 60 : 54),
                      bottomSafePadding: _focusMode ? 16 : 14,
                      sideSafePadding: 10,
                      isDark: studioSurroundDark,
                      dotIcon: LucideIcons.penTool,
                      dotTooltip: 'Show Drawing Tools',
                      accentColor: c.accent,
                      autoCollapseAfter: _focusMode ? const Duration(seconds: 8) : null,
                      expandOnTouch: false,
                      idleScale: 1.0,
                      activeScale: 1.0,
                      builder: (ctx, axis, isExpanded, onInteract) {
                        final isVertical = axis == Axis.vertical;
                        final items = _buildDockItems(
                          themedCtx: themedCtx,
                          c: c,
                          smartInvert: smartInvert,
                          stylusOnly: stylusOnly,
                          isVertical: isVertical,
                          isExpanded: isExpanded,
                          isDarkSurface: studioSurroundDark,
                          onInteract: onInteract,
                        );
                        return GlassmorphicToolbarSurface(
                          isDark: studioSurroundDark,
                          borderRadius: 999,
                          padding: EdgeInsets.symmetric(
                            horizontal: isVertical ? 4 : 10,
                            vertical: isVertical ? 8 : 2,
                          ),
                          child: isVertical
                              ? SingleChildScrollView(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _toolbarDragHandle(isVertical: true, isDark: studioSurroundDark),
                                      ...items,
                                    ],
                                  ),
                                )
                              : SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _toolbarDragHandle(isVertical: false, isDark: studioSurroundDark),
                                      ...items,
                                    ],
                                  ),
                                ),
                        );
                      },
                    ),
                  ),

                  // ── Pin Placement Mode Banner ──────────────────────────
                  if (_pendingPinKind != null)
                    Positioned(
                      top: isWide ? 64 : 58,
                      left: 16,
                      right: 16,
                      child: Center(
                        child: GlassmorphicToolbarSurface(
                          isDark: studioSurroundDark,
                          borderRadius: 999,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          accentBorderColor: _pendingPinKind == 'canvas'
                              ? const Color(0xFF06B6D4)
                              : const Color(0xFFF59E0B),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 22,
                                height: 22,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _pendingPinKind == 'canvas'
                                      ? const Color(0xFF06B6D4)
                                      : const Color(0xFFF59E0B),
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  _pendingPinKind == 'canvas' ? 'C' : 'N',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  _pendingPinKind == 'canvas'
                                      ? 'Tap anywhere on a page to place Canvas (C) pin'
                                      : 'Tap anywhere on a page to place Note (N) pin',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: studioSurroundDark
                                        ? Colors.white
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              TdPressable(
                                onTap: () =>
                                    setState(() => _pendingPinKind = null),
                                child: Icon(
                                  LucideIcons.x,
                                  size: 16,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // ── Floating Samsung Notes Radial Color & Tool Wheel ──
                  if (_showRadialWheel)
                    Positioned.fill(
                      child: SamsungRadialToolWheel(
                        isDark: studioSurroundDark,
                        colors: (_tool == StudyToolType.highlighter
                                ? kStudyHighlighterColors
                                : kStudyInkColors)
                            .take(10)
                            .map((clr) => clr.withSaberInversion(smartInvert))
                            .toList(),
                        activeColor: _activeToolColor.withSaberInversion(smartInvert),
                        accentColor: c.accent,
                        activeToolId: _tool.id,
                        tools: [
                          SamsungWheelToolItem(
                            id: StudyToolType.ballpointPen.id,
                            label: 'Pen',
                            icon: StudyToolType.ballpointPen.icon,
                          ),
                          SamsungWheelToolItem(
                            id: StudyToolType.highlighter.id,
                            label: 'Highlighter',
                            icon: StudyToolType.highlighter.icon,
                          ),
                          SamsungWheelToolItem(
                            id: StudyToolType.eraser.id,
                            label: 'Eraser',
                            icon: StudyToolType.eraser.icon,
                          ),
                          SamsungWheelToolItem(
                            id: StudyToolType.lasso.id,
                            label: 'Lasso',
                            icon: StudyToolType.lasso.icon,
                          ),
                        ],
                        onSelectColor: (displayColor) {
                          final palette = _tool == StudyToolType.highlighter
                              ? kStudyHighlighterColors
                              : kStudyInkColors;
                          final matched = palette.firstWhere(
                            (p) =>
                                p.withSaberInversion(smartInvert).toARGB32() ==
                                displayColor.toARGB32(),
                            orElse: () => displayColor,
                          );
                          setState(() {
                            if (_tool == StudyToolType.highlighter) {
                              _highlighterColor = matched;
                            } else {
                              _inkColor = matched;
                              if (_tool == StudyToolType.eraser ||
                                  _tool == StudyToolType.lasso ||
                                  _tool == StudyToolType.pan) {
                                _selectTool(StudyToolType.ballpointPen);
                              }
                            }
                          });
                        },
                        onSelectTool: (toolId) {
                          final next = StudyToolType.fromId(toolId);
                          setState(() {
                            _selectTool(next);
                            _showToolOptions = false;
                            if (next != StudyToolType.lasso) {
                              _selectedStrokeIds.clear();
                              _lassoPath = null;
                            }
                          });
                        },
                        onCustomColorTap: () {
                          setState(() => _showToolOptions = !_showToolOptions);
                        },
                        onClose: () => setState(() => _showRadialWheel = false),
                      ),
                    ),

                  // ── Restore Floating Toolbars Pill when hidden via Stylus shortcut ──
                  if (_toolbarsHidden)
                    Positioned(
                      bottom: 18,
                      left: 14,
                      child: TdPressable(
                        onTap: () => setState(() => _toolbarsHidden = false),
                        child: GlassmorphicToolbarSurface(
                          isDark: studioSurroundDark,
                          borderRadius: 999,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(LucideIcons.penTool, size: 14, color: c.accent),
                              const SizedBox(width: 6),
                              Text(
                                'Show Tools',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  // ── Right-Side Vertical Stack (Bottom → Top):
                  //    Focus Session → Notes (+N pin) → Canvas (+C pin) → Zoom Pill
                  //    Zoom Pill ALWAYS stays visible in BOTH Normal & Focus Mode!
                  //    Extra Canvas/Notes pin icons smoothly collapse after 7s in Focus Mode.
                  Positioned(
                    left: _rightToolsFloatingPos?.dx,
                    top: _rightToolsFloatingPos?.dy,
                    right: _rightToolsFloatingPos == null ? 14 : null,
                    bottom: _rightToolsFloatingPos == null ? 72 : null,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onPanUpdate: _focusMode
                          ? (details) {
                              final size = MediaQuery.sizeOf(context);
                              final base = _rightToolsFloatingPos ??
                                  Offset(size.width - 130, size.height - 200);
                              setState(() {
                                _rightToolsFloatingPos = Offset(
                                  (base.dx + details.delta.dx)
                                      .clamp(8.0, (size.width - 52.0).clamp(8.0, double.infinity)),
                                  (base.dy + details.delta.dy)
                                      .clamp(48.0, (size.height - 96.0).clamp(48.0, double.infinity)),
                                );
                              });
                              _resetRightToolsCollapseTimer();
                            }
                          : null,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 1. Zoom pill + custom zoom trigger (ALWAYS visible in BOTH normal & focus mode)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Tooltip(
                                message: 'Custom Zoom',
                                child: Material(
                                  color: const Color(0xD90F172A),
                                  borderRadius: BorderRadius.circular(999),
                                  elevation: 5,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () {
                                      _touchRightTools();
                                      _showCustomZoomSheet(themedCtx, c: c);
                                    },
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 7,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            LucideIcons.scanSearch,
                                            size: 13,
                                            color: c.cyan,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${(_currentScale * 100).round()}%',
                                            style: FinanceTypography.mono(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              CornerZoomPill(
                                zoom: _currentScale,
                                min: 0.25,
                                max: 8.0,
                                step: 0.25,
                                dark: studioSurroundDark,
                                onChanged: (target) {
                                  _touchRightTools();
                                  _setZoomScale(target);
                                },
                                onReset: () {
                                  _touchRightTools();
                                  _resetZoom();
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            switchInCurve: Curves.easeOutBack,
                            switchOutCurve: Curves.easeInCubic,
                            child: (_focusMode && _rightToolsCollapsed)
                                ? TdPressable(
                                    key: const ValueKey('right-tools-collapsed'),
                                    onTap: _touchRightTools,
                                    child: GlassmorphicToolbarSurface(
                                      isDark: studioSurroundDark,
                                      borderRadius: 999,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      accentBorderColor: const Color(0xFF06B6D4).withValues(alpha: 0.65),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(LucideIcons.penTool, size: 14, color: Colors.cyanAccent),
                                          SizedBox(width: 5),
                                          Icon(LucideIcons.stickyNote, size: 14, color: Colors.amberAccent),
                                        ],
                                      ),
                                    ),
                                  )
                                : Column(
                                    key: const ValueKey('right-tools-expanded'),
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      // 2. Canvas pill + Place C pin button
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Tooltip(
                                        message: 'Place C (Canvas) pin on page',
                                        child: Material(
                                          color: _pendingPinKind == 'canvas'
                                              ? const Color(0xFF06B6D4)
                                              : const Color(0xD90F172A),
                                          borderRadius: BorderRadius.circular(999),
                                          elevation: 5,
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(999),
                                            onTap: () {
                                              _touchRightTools();
                                              setState(() {
                                                _pendingPinKind =
                                                    _pendingPinKind == 'canvas'
                                                        ? null
                                                        : 'canvas';
                                              });
                                            },
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 7,
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    LucideIcons.plus,
                                                    size: 12,
                                                    color: _pendingPinKind == 'canvas'
                                                        ? const Color(0xFF0F172A)
                                                        : Colors.cyanAccent,
                                                  ),
                                                  const SizedBox(width: 2),
                                                  Text(
                                                    'C',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w800,
                                                      color: _pendingPinKind == 'canvas'
                                                          ? const Color(0xFF0F172A)
                                                          : Colors.cyanAccent,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Material(
                                        color: _showFloatingCanvas
                                            ? const Color(0xFF06B6D4)
                                            : const Color(0xD90F172A),
                                        borderRadius: BorderRadius.circular(999),
                                        elevation: 6,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(999),
                                          onTap: () {
                                            _touchRightTools();
                                            setState(() {
                                              _activeCanvasPinKey = null;
                                              _activePinLabel = null;
                                              _showFloatingCanvas = !_showFloatingCanvas;
                                            });
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 8,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  LucideIcons.penTool,
                                                  size: 14,
                                                  color: _showFloatingCanvas
                                                      ? const Color(0xFF0F172A)
                                                      : Colors.cyanAccent,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  'Canvas',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: _showFloatingCanvas
                                                        ? const Color(0xFF0F172A)
                                                        : Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  // 3. Notes pill + Place N pin button (right above Focus Session)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Tooltip(
                                        message: 'Place N (Note) pin on page',
                                        child: Material(
                                          color: _pendingPinKind == 'note'
                                              ? const Color(0xFFF59E0B)
                                              : const Color(0xD90F172A),
                                          borderRadius: BorderRadius.circular(999),
                                          elevation: 5,
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(999),
                                            onTap: () {
                                              _touchRightTools();
                                              setState(() {
                                                _pendingPinKind =
                                                    _pendingPinKind == 'note'
                                                        ? null
                                                        : 'note';
                                              });
                                            },
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 7,
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    LucideIcons.plus,
                                                    size: 12,
                                                    color: _pendingPinKind == 'note'
                                                        ? const Color(0xFF0F172A)
                                                        : Colors.amberAccent,
                                                  ),
                                                  const SizedBox(width: 2),
                                                  Text(
                                                    'N',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w800,
                                                      color: _pendingPinKind == 'note'
                                                          ? const Color(0xFF0F172A)
                                                          : Colors.amberAccent,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Material(
                                        color: _showFloatingNote
                                            ? const Color(0xFFF59E0B)
                                            : const Color(0xD90F172A),
                                        borderRadius: BorderRadius.circular(999),
                                        elevation: 6,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(999),
                                          onTap: () {
                                            _touchRightTools();
                                            setState(() {
                                              _activeNotePinKey = null;
                                              _activePinLabel = null;
                                              _showFloatingNote = !_showFloatingNote;
                                            });
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 8,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  LucideIcons.stickyNote,
                                                  size: 14,
                                                  color: _showFloatingNote
                                                      ? const Color(0xFF0F172A)
                                                      : Colors.amberAccent,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  'Notes',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: _showFloatingNote
                                                        ? const Color(0xFF0F172A)
                                                        : Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (_showFloatingNote)
                    FloatingStudyNoteOverlay(
                      key: ValueKey(_activeNotePinKey ?? _note.id),
                      noteId: _activeNotePinKey ?? _note.id,
                      pageNumber: _activePageIndex + 1,
                      onClose: () => setState(() {
                        _showFloatingNote = false;
                        _activeNotePinKey = null;
                      }),
                    ),

                  if (_showFloatingCanvas)
                    FloatingCanvasOverlay(
                      key: ValueKey(
                        _activeCanvasPinKey ?? '${_note.id}_p${_activePageIndex + 1}',
                      ),
                      storageKey: _activeCanvasPinKey ??
                          '${_note.id}_p${_activePageIndex + 1}',
                      title: _activePinLabel ??
                          'Rough Work · Page ${_activePageIndex + 1}',
                      onClose: () => setState(() {
                        _showFloatingCanvas = false;
                        _activeCanvasPinKey = null;
                        _activePinLabel = null;
                      }),
                    ),

                  // 4. Floating Study Focus Corner Prompt (bottom-most on right side)
                  DraggableFloatingFocusHost(
                    initialRight: 14,
                    initialBottom: 16,
                    child: StudyFocusCornerPrompt(
                      studyTitle: _titleController.text.trim().isNotEmpty
                          ? _titleController.text.trim()
                          : 'Study Notebook',
                      mindNoteId: _note.id,
                      studyKind: 'canvas',
                      reopenTrigger: _focusPromptTrigger,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAddPageFooterCard({
    required BuildContext themedCtx,
    required double displayW,
    required FinanceColors c,
  }) {
    return SizedBox(
      width: displayW,
      child: FinanceGlassCard(
        borderRadius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        borderColor: c.accent.withValues(alpha: 0.35),
        child: Wrap(
          spacing: 12,
          runSpacing: 10,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TdPressable(
              onTap: () => _addStudyPage(jumpToNew: true),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: c.accentSoft,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: c.accent.withValues(alpha: 0.38)),
                    ),
                    child: Icon(LucideIcons.filePlus, size: 18, color: c.accent),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '+ Add Study Page',
                        style: FinanceTypography.display(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                      Text(
                        '${_activePage.paperPattern.label} · Page ${_doc.pages.length + 1}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!_isPdfOrImagePage(_doc.pages.length - 1)) ...[
                  ObsidianInteractiveButton(
                    label: '+ Extend Space',
                    icon: LucideIcons.arrowDownToLine,
                    accentColor: c.cyan,
                    compact: true,
                    onPressed: () {
                      _extendPageHeight(_doc.pages.length - 1, delta: 600.0);
                    },
                  ),
                  const SizedBox(width: 8),
                ],
                ObsidianInteractiveButton(
                  label: _isImportingPdf ? 'Importing...' : 'Import PDF',
                  icon: LucideIcons.fileUp,
                  compact: true,
                  isPrimary: false,
                  isLoading: _isImportingPdf,
                  onPressed: _isImportingPdf ? null : () => _importPdfPages(themedCtx),
                ),
                const SizedBox(width: 8),
                ObsidianInteractiveButton(
                  label: 'Add Page',
                  icon: LucideIcons.plus,
                  compact: true,
                  onPressed: () => _addStudyPage(jumpToNew: true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _toolbarDragHandle({
    required bool isVertical,
    required bool isDark,
  }) {
    return Container(
      width: isVertical ? 18 : 4,
      height: isVertical ? 4 : 18,
      margin: EdgeInsets.only(
        bottom: isVertical ? 4 : 0,
        right: isVertical ? 0 : 4,
      ),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.30)
            : Colors.black.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }

  /// Floating quick controls rail (Toolbar 1): Input Mode / Universal Palm Guard,
  /// Dark Paper, Dark Surround, Auto-Straighten, Focus Mode, Focus Timer, Options, Info.
  List<Widget> _buildQuickControlItems({
    required BuildContext themedCtx,
    required FinanceColors c,
    required bool smartInvert,
    required bool studioSurroundDark,
    required bool stylusOnly,
    required bool isVertical,
    VoidCallback? onInteract,
  }) {
    final inputMode = ref.watch(mindInputModeProvider);
    final stylusDetected = ref.watch(mindActiveStylusDetectedProvider);
    final autoStraighten = ref.watch(mindAutoStraightenProvider);

    final IconData modeIcon = switch (inputMode) {
      StudyInputMode.smartAuto => LucideIcons.sparkles,
      StudyInputMode.stylus => LucideIcons.penTool,
      StudyInputMode.universal => LucideIcons.shieldCheck,
      StudyInputMode.touch => LucideIcons.hand,
    };
    final Color modeColor = switch (inputMode) {
      StudyInputMode.smartAuto => stylusDetected ? c.emerald : c.cyan,
      StudyInputMode.stylus => c.sky,
      StudyInputMode.universal => c.emerald,
      StudyInputMode.touch => c.amber,
    };

    final primaryGuideItems = <_ToolbarFeatureInfo>[
      _ToolbarFeatureInfo(
        icon: modeIcon,
        title: inputMode == StudyInputMode.smartAuto
            ? 'Smart Auto (${stylusDetected ? "Stylus Linked" : "Auto Ready"})'
            : inputMode.label,
        description: inputMode == StudyInputMode.smartAuto
            ? 'Automatically detects connected active stylus. When detected, stylus writes, highlights, lassos, and edits while your finger automatically scrolls and pans—no manual mode switching needed. Falls back to Universal Palm Guard when no active stylus is detected.'
            : inputMode.subtitle,
        accent: modeColor,
      ),
      _ToolbarFeatureInfo(
        icon: smartInvert ? LucideIcons.stickyNote : LucideIcons.fileText,
        title: 'Dark Paper',
        description: 'Smart-inverts white paper and PDF pages for comfortable night studying while preserving ink hue and saturation.',
        accent: c.indigo,
      ),
      _ToolbarFeatureInfo(
        icon: studioSurroundDark ? LucideIcons.moon : LucideIcons.sun,
        title: 'Surround Theme',
        description: 'Toggles the outer canvas workspace background between dark studio mode and light mode, independent of paper color.',
        accent: c.accent,
      ),
      _ToolbarFeatureInfo(
        icon: LucideIcons.ruler,
        title: 'Auto-Straighten',
        description: 'Automatically snaps roughly straight pen and highlighter lines into crisp ruler-straight strokes.',
        accent: c.cyan,
      ),
      _ToolbarFeatureInfo(
        icon: _focusMode ? LucideIcons.minimize2 : LucideIcons.maximize2,
        title: 'Focus Mode',
        description: 'Hides the primary sidebar/bottom navbar, switches to dark mode, auto-starts the floating stopwatch, and auto-collapses toolbars when idle.',
        accent: c.accent,
      ),
      _ToolbarFeatureInfo(
        icon: LucideIcons.timer,
        title: 'Focus Timer',
        description: 'Opens or expands the floating Focus session timer and ambient study soundscape.',
        accent: c.emerald,
      ),
      _ToolbarFeatureInfo(
        icon: LucideIcons.slidersHorizontal,
        title: 'Notebook Options',
        description: 'Opens full settings for input detection, palm rejection, zoom, paper tint, and page controls.',
        accent: c.textPrimary,
      ),
    ];

    Widget quickBtn({
      required IconData icon,
      required String tooltip,
      required bool active,
      required Color activeColor,
      required VoidCallback onTap,
      _ToolbarFeatureInfo? info,
      bool showStylusBadge = false,
    }) {
      final btn = Tooltip(
        message: tooltip,
        child: TdPressable(
          onTap: () {
            onInteract?.call();
            onTap();
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 30,
                height: 30,
                margin: isVertical
                    ? const EdgeInsets.symmetric(vertical: 1.5)
                    : const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  color: active
                      ? activeColor.withValues(alpha: 0.20)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  border: active
                      ? Border.all(color: activeColor.withValues(alpha: 0.55))
                      : null,
                ),
                child: Icon(
                  icon,
                  size: 14.5,
                  color: active ? activeColor : c.textSecondary,
                ),
              ),
              if (showStylusBadge)
                Positioned(
                  right: 1,
                  top: 1,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: c.emerald,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black, width: 1),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      if (info == null) return btn;
      return _ToolbarHoldInfoWrapper(
        onHoldInfo: () {
          onInteract?.call();
          _showToolbarFeatureInfoDialog(
            themedCtx,
            c: c,
            item: info,
            toolbarTitle: 'Primary Toolbar Guide',
            allItems: primaryGuideItems,
          );
        },
        child: btn,
      );
    }

    return [
      _ToolbarHoldInfoWrapper(
        onHoldInfo: () {
          onInteract?.call();
          _showToolbarFeatureInfoDialog(
            themedCtx,
            c: c,
            item: primaryGuideItems[0],
            toolbarTitle: 'Primary Toolbar Guide',
            allItems: primaryGuideItems,
          );
        },
        child: Tooltip(
          message: inputMode == StudyInputMode.smartAuto
              ? 'Smart Auto ON (${stylusDetected ? "Stylus Linked" : "Auto Ready"}) · tap to cycle · hold 3s for info'
              : 'Input: ${inputMode.label} (tap to cycle · hold 3s for info)',
          child: TdPressable(
            onTap: () {
              onInteract?.call();
              final next = switch (inputMode) {
                StudyInputMode.smartAuto => StudyInputMode.stylus,
                StudyInputMode.stylus => StudyInputMode.universal,
                StudyInputMode.universal => StudyInputMode.touch,
                StudyInputMode.touch => StudyInputMode.smartAuto,
              };
              ref.read(mindInputModeProvider.notifier).state = next;
              ref.read(mindStylusOnlyProvider.notifier).state =
                  next == StudyInputMode.stylus;
              ScaffoldMessenger.maybeOf(themedCtx)?.showSnackBar(
                SnackBar(
                  duration: const Duration(milliseconds: 1600),
                  content: Text(
                    next == StudyInputMode.smartAuto
                        ? 'Smart Auto: ${stylusDetected ? "Active stylus linked · Finger scrolls" : "Waiting for stylus · Universal Guard active"}'
                        : '${next.label}: ${next.subtitle}',
                  ),
                ),
              );
            },
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: isVertical ? null : 30,
                  width: isVertical ? 34 : null,
                  padding: EdgeInsets.symmetric(
                    horizontal: isVertical ? 2 : 8,
                    vertical: isVertical ? 5 : 0,
                  ),
                  margin: isVertical
                      ? const EdgeInsets.symmetric(vertical: 1.5)
                      : const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: modeColor.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: modeColor.withValues(alpha: 0.65),
                      width: 1.1,
                    ),
                  ),
                  child: isVertical
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(modeIcon, size: 13.5, color: modeColor),
                            const SizedBox(height: 1),
                            Text(
                              inputMode == StudyInputMode.smartAuto
                                  ? 'AUTO'
                                  : (inputMode == StudyInputMode.stylus
                                      ? 'PEN'
                                      : (inputMode == StudyInputMode.universal
                                          ? 'GRD'
                                          : 'HND')),
                              style: TextStyle(
                                fontSize: 7,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.2,
                                color: modeColor,
                              ),
                            ),
                          ],
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(modeIcon, size: 13.5, color: modeColor),
                            const SizedBox(width: 4),
                            Text(
                              inputMode == StudyInputMode.smartAuto
                                  ? 'Auto'
                                  : inputMode.label.split(' ').first,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: modeColor,
                              ),
                            ),
                          ],
                        ),
                ),
                if (inputMode == StudyInputMode.smartAuto && stylusDetected)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: c.emerald,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.black, width: 1),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      quickBtn(
        icon: smartInvert ? LucideIcons.stickyNote : LucideIcons.fileText,
        tooltip: smartInvert ? 'Dark Paper: ON' : 'Dark Paper: OFF',
        active: smartInvert,
        activeColor: c.indigo,
        info: primaryGuideItems[1],
        onTap: () {
          final next = !smartInvert;
          ref.read(mindSmartInvertProvider.notifier).state = next;
          setState(() => _doc.darkPaper = next);
          _scheduleAutoSave();
        },
      ),
      quickBtn(
        icon: studioSurroundDark ? LucideIcons.moon : LucideIcons.sun,
        tooltip: studioSurroundDark ? 'Dark Surround: ON' : 'Light Surround: ON',
        active: studioSurroundDark,
        activeColor: c.accent,
        info: primaryGuideItems[2],
        onTap: () {
          ref.read(mindCanvasBackdropDarkProvider.notifier).state =
              !studioSurroundDark;
        },
      ),
      quickBtn(
        icon: LucideIcons.ruler,
        tooltip: autoStraighten
            ? 'Auto-Straighten: ON'
            : 'Auto-Straighten: OFF',
        active: autoStraighten,
        activeColor: c.cyan,
        info: primaryGuideItems[3],
        onTap: () {
          ref.read(mindAutoStraightenProvider.notifier).state = !autoStraighten;
        },
      ),
      if (_isPdfOrImagePage(_activePageIndex))
        quickBtn(
          icon: _pdfAnnotateEnabled ? LucideIcons.filePenLine : LucideIcons.hand,
          tooltip: _pdfAnnotateEnabled
              ? 'PDF / Image Annotate: ON (tap to scroll safely)'
              : 'PDF / Image Annotate: OFF (safe scroll/zoom)',
          active: _pdfAnnotateEnabled,
          activeColor: _pdfAnnotateEnabled ? c.emerald : c.amber,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _pdfAnnotateEnabled = !_pdfAnnotateEnabled);
          },
        )
      else
        quickBtn(
          icon: LucideIcons.expand,
          tooltip: _fullWidthInfiniteY
              ? 'Continuous Page: ON'
              : 'Continuous Page: OFF',
          active: _fullWidthInfiniteY,
          activeColor: c.cyan,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _fullWidthInfiniteY = !_fullWidthInfiniteY);
          },
        ),
      quickBtn(
        icon: LucideIcons.pointer,
        tooltip: 'Stylus Shortcuts (2× ${_stylusPrefs.doubleClickAction.label} · 3× ${_stylusPrefs.tripleClickAction.label})',
        active: _stylusPrefs.enabled,
        activeColor: c.sky,
        onTap: () => _showStylusShortcutsSheet(themedCtx, c: c),
      ),
      quickBtn(
        icon: _focusMode ? LucideIcons.minimize2 : LucideIcons.maximize2,
        tooltip: _focusMode ? 'Exit Focus Mode' : 'Focus Mode',
        active: _focusMode,
        activeColor: c.accent,
        info: primaryGuideItems[4],
        onTap: _toggleFocusMode,
      ),
      quickBtn(
        icon: LucideIcons.timer,
        tooltip: 'Open Focus Timer',
        active: false,
        activeColor: c.emerald,
        info: primaryGuideItems[5],
        onTap: () => _focusPromptTrigger.value++,
      ),
      quickBtn(
        icon: LucideIcons.slidersHorizontal,
        tooltip: 'All Notebook Options',
        active: false,
        activeColor: c.textPrimary,
        info: primaryGuideItems[6],
        onTap: () => _showNotebookOptionsSheet(
          themedCtx,
          c: c,
          smartInvert: smartInvert,
          studioSurroundDark: studioSurroundDark,
          stylusOnly: stylusOnly,
        ),
      ),
      quickBtn(
        icon: LucideIcons.info,
        tooltip: 'Primary Toolbar Info Guide',
        active: false,
        activeColor: c.cyan,
        onTap: () => _showToolbarGuideSheet(
          themedCtx,
          c: c,
          title: 'Primary Toolbar Features',
          subtitle: 'Tip: Hold any toolbar item for 3 seconds to see its info.',
          items: primaryGuideItems,
        ),
      ),
    ];
  }

  /// Single-row Samsung Notes toolbar strip with quiet hairline dividers:
  /// `[Pen] [Highlighter] [Eraser] [Lasso] | [3 Color Dots] [Thickness] [Undo] [Redo] | [Radial Wheel] [Stylus] [More]`
  List<Widget> _buildDockItems({
    required BuildContext themedCtx,
    required FinanceColors c,
    required bool smartInvert,
    required bool stylusOnly,
    required bool isVertical,
    bool isExpanded = true,
    bool isDarkSurface = true,
    VoidCallback? onInteract,
  }) {
    final divider = SamsungToolbarHairlineDivider(
      isDark: isDarkSurface,
      vertical: !isVertical,
      length: isVertical ? 20 : 22,
      margin: isVertical
          ? const EdgeInsets.symmetric(vertical: 5)
          : const EdgeInsets.symmetric(horizontal: 5),
    );

    const primaryTools = <StudyToolType>[
      StudyToolType.ballpointPen,
      StudyToolType.highlighter,
      StudyToolType.eraser,
      StudyToolType.lasso,
    ];
    final activeIsSecondary = !primaryTools.contains(_tool);
    final palette = _tool == StudyToolType.highlighter
        ? kStudyHighlighterColors
        : kStudyInkColors;
    final quickColors = palette.take(3).toList();
    final activeColor = _activeToolColor;

    final secondaryGuideItems = <_ToolbarFeatureInfo>[
      _ToolbarFeatureInfo(
        icon: LucideIcons.undo2,
        title: 'Undo',
        description: 'Reverts the last stroke, erase, or edit action on the active page.',
        accent: c.textPrimary,
      ),
      _ToolbarFeatureInfo(
        icon: LucideIcons.redo2,
        title: 'Redo',
        description: 'Restores the most recently undone action.',
        accent: c.textPrimary,
      ),
      _ToolbarFeatureInfo(
        icon: StudyToolType.ballpointPen.icon,
        title: 'Pen',
        description: 'Draws crisp pressure-sensitive ink strokes. Tap again when active to change ink color and tip size.',
        accent: c.accent,
      ),
      _ToolbarFeatureInfo(
        icon: StudyToolType.highlighter.icon,
        title: 'Highlighter',
        description: 'Adds translucent highlighting over PDFs and notes. Tap again to customize color and width.',
        accent: c.amber,
      ),
      _ToolbarFeatureInfo(
        icon: StudyToolType.eraser.icon,
        title: 'Eraser',
        description: 'Removes strokes you touch or sweep over. Tap again to change eraser radius.',
        accent: c.rose,
      ),
      _ToolbarFeatureInfo(
        icon: StudyToolType.lasso.icon,
        title: 'Lasso Select',
        description: 'Circle strokes or drag images to select, move, or re-arrange them on the page.',
        accent: c.indigo,
      ),
      _ToolbarFeatureInfo(
        icon: LucideIcons.palette,
        title: 'Radial Color & Tool Wheel',
        description: 'Toggles the floating Samsung Notes-style radial color & tool wheel for quick one-handed switching.',
        accent: c.cyan,
      ),
      _ToolbarFeatureInfo(
        icon: LucideIcons.pointer,
        title: 'Active Stylus Shortcuts',
        description: 'Configure double-click and triple-click actions for your active stylus side button or quick tip taps.',
        accent: c.sky,
      ),
      _ToolbarFeatureInfo(
        icon: LucideIcons.moreHorizontal,
        title: 'More Tools & Insert',
        description: 'Access Pencil, Shapes, Laser Pointer, Text Box, Comment Pins, Images, and PDFs.',
        accent: c.cyan,
      ),
    ];

    Widget wrapHold(_ToolbarFeatureInfo info, Widget child) {
      return _ToolbarHoldInfoWrapper(
        onHoldInfo: () {
          onInteract?.call();
          _showToolbarFeatureInfoDialog(
            themedCtx,
            c: c,
            item: info,
            toolbarTitle: 'Drawing Toolbar Guide',
            allItems: secondaryGuideItems,
          );
        },
        child: child,
      );
    }

    _ToolbarFeatureInfo infoForTool(StudyToolType t) {
      return secondaryGuideItems.firstWhere(
        (i) => i.title.toLowerCase().contains(t.label.toLowerCase().split(' ').first),
        orElse: () => _ToolbarFeatureInfo(
          icon: t.icon,
          title: t.label,
          description: 'Active canvas tool for annotating and editing your study page.',
          accent: c.accent,
        ),
      );
    }

    final thicknessRatio =
        ((_activeToolSize - 1.0) / 40.0).clamp(0.0, 1.0);
    final dashHeight = (2.0 + thicknessRatio * 4.5).clamp(2.0, 6.5);

    return [
      // Primary tools: [Pen] [Highlighter] [Eraser] [Lasso]
      for (final t in primaryTools)
        wrapHold(
          infoForTool(t),
          _buildToolChip(
            t,
            c,
            smartInvert,
            isVertical: isVertical,
            compact: true,
            onInteract: onInteract,
          ),
        ),
      divider,
      // 3 Quick color swatch dots (active dot enlarged with subtle ring)
      for (final clr in quickColors)
        Builder(
          builder: (_) {
            final isSelected = activeColor.toARGB32() == clr.toARGB32();
            final shown = clr.withSaberInversion(smartInvert);
            final dotDim = isSelected ? 20.0 : 15.0;
            return Tooltip(
              message: isSelected ? 'Active color' : 'Switch color',
              child: TdPressable(
                onTap: () {
                  onInteract?.call();
                  HapticFeedback.selectionClick();
                  setState(() {
                    if (_tool == StudyToolType.highlighter) {
                      _highlighterColor = clr;
                    } else {
                      _inkColor = clr;
                    }
                  });
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      width: dotDim,
                      height: dotDim,
                      decoration: BoxDecoration(
                        color: shown,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? (isDarkSurface ? Colors.white : c.accent)
                              : (isDarkSurface
                                  ? Colors.white.withValues(alpha: 0.24)
                                  : Colors.black.withValues(alpha: 0.16)),
                          width: isSelected ? 2.2 : 1.0,
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: shown.withValues(alpha: 0.45),
                                  blurRadius: 6,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      // Thickness dash toggle
      Tooltip(
        message: 'Stroke size & full palette',
        child: TdPressable(
          onTap: () {
            onInteract?.call();
            HapticFeedback.selectionClick();
            setState(() => _showToolOptions = !_showToolOptions);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 36, minHeight: 44),
            child: Center(
              child: Container(
                width: 20,
                height: dashHeight,
                decoration: BoxDecoration(
                  color: _showToolOptions
                      ? c.accent
                      : activeColor.withSaberInversion(smartInvert),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
      ),
      // Undo / Redo
      wrapHold(
        secondaryGuideItems[0],
        _toolIconBtn(
          c: c,
          icon: LucideIcons.undo2,
          label: 'Undo',
          enabled: _history.canUndo,
          onTap: () {
            onInteract?.call();
            _undo();
          },
        ),
      ),
      wrapHold(
        secondaryGuideItems[1],
        _toolIconBtn(
          c: c,
          icon: LucideIcons.redo2,
          label: 'Redo',
          enabled: _history.canRedo,
          onTap: () {
            onInteract?.call();
            _redo();
          },
        ),
      ),
      divider,
      // Radial Wheel toggle
      wrapHold(
        secondaryGuideItems[6],
        Tooltip(
          message: _showRadialWheel
              ? 'Hide Radial Color & Tool Wheel'
              : 'Show Radial Color & Tool Wheel',
          child: TdPressable(
            onTap: () {
              onInteract?.call();
              HapticFeedback.selectionClick();
              setState(() => _showRadialWheel = !_showRadialWheel);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              child: Center(
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _showRadialWheel
                        ? c.accent.withValues(alpha: 0.22)
                        : Colors.transparent,
                  ),
                  child: Icon(
                    LucideIcons.palette,
                    size: 16.5,
                    color: _showRadialWheel ? c.accent : c.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      // Stylus Shortcuts
      wrapHold(
        secondaryGuideItems[7],
        Tooltip(
          message:
              'Stylus Shortcuts (2× ${_stylusPrefs.doubleClickAction.label} · 3× ${_stylusPrefs.tripleClickAction.label})',
          child: TdPressable(
            onTap: () {
              onInteract?.call();
              _showStylusShortcutsSheet(themedCtx, c: c);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              child: Center(
                child: Icon(
                  LucideIcons.pointer,
                  size: 16.5,
                  color: _stylusPrefs.enabled ? c.sky : c.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
      // More / Shapes / Insert
      wrapHold(
        secondaryGuideItems[8],
        Tooltip(
          message: 'More Tools, Shapes & Insert',
          child: TdPressable(
            onTap: () {
              onInteract?.call();
              _showMoreToolsSheet(themedCtx, c: c, smartInvert: smartInvert);
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              child: Center(
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: activeIsSecondary
                        ? c.accent.withValues(alpha: 0.22)
                        : Colors.transparent,
                  ),
                  child: Icon(
                    activeIsSecondary ? _tool.icon : LucideIcons.moreHorizontal,
                    size: 17,
                    color: activeIsSecondary ? c.accent : c.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  void _showNotebookOptionsSheet(
    BuildContext themedCtx, {
    required FinanceColors c,
    required bool smartInvert,
    required bool studioSurroundDark,
    required bool stylusOnly,
  }) {
    showModalBottomSheet<void>(
      context: themedCtx,
      backgroundColor: c.bgPrimary,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final curSmartInvert = ref.read(mindSmartInvertProvider);
            final curSurroundDark = ref.read(mindCanvasBackdropDarkProvider);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: c.borderButton,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Notebook Options',
                        style: FinanceTypography.display(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: c.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      // Zoom bar
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: c.bgSecondary,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.borderButton),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.zoomIn, size: 16, color: c.textSecondary),
                            const SizedBox(width: 8),
                            Text(
                              'Zoom',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: c.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                _zoomBy(-0.25);
                                setSheetState(() {});
                              },
                              icon: const Icon(LucideIcons.minus, size: 16),
                            ),
                            Text(
                              '${(_currentScale * 100).round()}%',
                              style: FinanceTypography.mono(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: c.textPrimary,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                _zoomBy(0.25);
                                setSheetState(() {});
                              },
                              icon: const Icon(LucideIcons.plus, size: 16),
                            ),
                              TextButton(
                                onPressed: () {
                                  _fitToWidth();
                                  setSheetState(() {});
                                },
                                child: const Text('Fit Width'),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(
                          LucideIcons.sparkles,
                          size: 18,
                          color: ref.read(mindActiveStylusDetectedProvider)
                              ? c.emerald
                              : c.cyan,
                        ),
                        title: const Text('Smart Auto Stylus Detection'),
                        subtitle: Text(
                          ref.read(mindActiveStylusDetectedProvider)
                              ? 'Active stylus detected · Pen draws/edits & finger scrolls'
                              : 'Auto-ready · detects active stylus when used (palm guard active)',
                        ),
                        value: ref.read(mindInputModeProvider) == StudyInputMode.smartAuto,
                        onChanged: (v) {
                          ref.read(mindInputModeProvider.notifier).state =
                              v ? StudyInputMode.smartAuto : StudyInputMode.universal;
                          ref.read(mindStylusOnlyProvider.notifier).state = false;
                          setSheetState(() {});
                        },
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(LucideIcons.shieldCheck, size: 18, color: c.emerald),
                        title: const Text('Universal Palm Guard'),
                        subtitle: const Text('Passive mesh/disc stylus draws · palm rejected'),
                        value: ref.read(mindInputModeProvider) == StudyInputMode.universal,
                        onChanged: (v) {
                          final next = v
                              ? StudyInputMode.universal
                              : StudyInputMode.stylus;
                          ref.read(mindInputModeProvider.notifier).state = next;
                          ref.read(mindStylusOnlyProvider.notifier).state =
                              next == StudyInputMode.stylus;
                          setSheetState(() {});
                        },
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(LucideIcons.hand, size: 18, color: c.sky),
                        title: const Text('Palm Rejection (Stylus Only)'),
                        subtitle: const Text('Single finger scrolls & pans safely'),
                        value: ref.read(mindInputModeProvider) == StudyInputMode.stylus,
                        onChanged: (v) {
                          ref.read(mindInputModeProvider.notifier).state =
                              v ? StudyInputMode.stylus : StudyInputMode.touch;
                          ref.read(mindStylusOnlyProvider.notifier).state = v;
                          setSheetState(() {});
                        },
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(
                          curSmartInvert ? LucideIcons.stickyNote : LucideIcons.fileText,
                          size: 18,
                          color: c.indigo,
                        ),
                        title: const Text('Dark Paper'),
                        subtitle: const Text('Smart-invert PDF & paper sheets'),
                        value: curSmartInvert,
                        onChanged: (v) {
                          ref.read(mindSmartInvertProvider.notifier).state = v;
                          setState(() => _doc.darkPaper = v);
                          _scheduleAutoSave();
                          setSheetState(() {});
                        },
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(
                          curSurroundDark ? LucideIcons.moon : LucideIcons.sun,
                          size: 18,
                          color: c.accent,
                        ),
                        title: const Text('Dark Surround'),
                        subtitle: const Text('Workspace background theme'),
                        value: curSurroundDark,
                        onChanged: (v) {
                          ref.read(mindCanvasBackdropDarkProvider.notifier).state = v;
                          setSheetState(() {});
                        },
                      ),
                      const Divider(height: 20),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionChip(
                            avatar: Icon(
                              LucideIcons.star,
                              size: 15,
                              color: _note.isImportant ? c.amber : c.textSecondary,
                            ),
                            label: Text(_note.isImportant ? 'Important' : 'Mark Important'),
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              _openMarkImportantSheet(themedCtx);
                            },
                          ),
                          ActionChip(
                            avatar: Icon(LucideIcons.sparkles, size: 15, color: c.accent),
                            label: const Text('AI Summarize'),
                            onPressed: _isSummarizing
                                ? null
                                : () {
                                    Navigator.of(sheetCtx).pop();
                                    _runAiSummarize(themedCtx);
                                  },
                          ),
                          ActionChip(
                            avatar: Icon(LucideIcons.timer, size: 15, color: c.emerald),
                            label: const Text('Focus Session'),
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              _focusPromptTrigger.value++;
                            },
                          ),
                          ActionChip(
                            avatar: Icon(LucideIcons.pointer, size: 15, color: c.sky),
                            label: const Text('Stylus Shortcuts'),
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              _showStylusShortcutsSheet(themedCtx, c: c);
                            },
                          ),
                          ActionChip(
                            avatar: Icon(LucideIcons.layoutGrid, size: 15, color: c.cyan),
                            label: const Text('Paper & Pages'),
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              _showPaperAndPageSheet(themedCtx);
                            },
                          ),
                          ActionChip(
                            avatar: Icon(LucideIcons.save, size: 15, color: c.textPrimary),
                            label: const Text('Sync Now'),
                            onPressed: () {
                              Navigator.of(sheetCtx).pop();
                              unawaited(_saveNow());
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showMoreToolsSheet(
    BuildContext themedCtx, {
    required FinanceColors c,
    required bool smartInvert,
  }) {
    const secondaryTools = <StudyToolType>[
      StudyToolType.pencil,
      StudyToolType.shapePen,
      StudyToolType.laserPointer,
      StudyToolType.comment,
    ];
    showModalBottomSheet<void>(
      context: themedCtx,
      backgroundColor: c.bgPrimary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.borderButton,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Tools & Insert',
                  style: FinanceTypography.display(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in secondaryTools)
                      ChoiceChip(
                        avatar: Icon(t.icon, size: 15),
                        label: Text(t.label),
                        selected: _tool == t,
                        onSelected: (_) {
                          setState(() {
                            _selectTool(t);
                            _showToolOptions = false;
                          });
                          Navigator.of(sheetCtx).pop();
                        },
                      ),
                  ],
                ),
                const Divider(height: 22),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(LucideIcons.fileUp, color: c.rose),
                  title: const Text('Import PDF Pages'),
                  onTap: _isImportingPdf
                      ? null
                      : () {
                          Navigator.of(sheetCtx).pop();
                          _importPdfPages(themedCtx);
                        },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(LucideIcons.imagePlus, color: c.cyan),
                  title: const Text('Insert Diagram / Slide'),
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    _insertImageToPage(themedCtx);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(LucideIcons.layers, color: c.accent),
                  title: const Text('Create Flashcard from Note'),
                  onTap: () {
                    Navigator.of(sheetCtx).pop();
                    _promptCreateFlashcardFromNote(themedCtx);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPageWidget({
    required BuildContext themedCtx,
    required int pageIndex,
    required StudyPage page,
    required double displayW,
    required FinanceColors c,
    required bool smartInvert,
    required bool stylusOnly,
  }) {
    final scaleFactor = displayW / page.width;
    final displayH = page.height * scaleFactor;
    final isCurrent = pageIndex == _activePageIndex;

    return RepaintBoundary(
      child: Container(
        width: displayW,
        height: displayH,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isCurrent ? c.accent.withValues(alpha: 0.45) : c.borderButton,
            width: isCurrent ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: c.shadowColor,
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: Stack(
            children: [
              Positioned.fill(
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: page.width,
                    height: page.height,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Listener(
                            behavior: HitTestBehavior.opaque,
                            onPointerDown: (e) => _onPagePointerDown(
                              themedCtx,
                              e,
                              pageIndex,
                              stylusOnly,
                            ),
                            onPointerMove: (e) =>
                                _onPagePointerMove(e, pageIndex, stylusOnly),
                            onPointerUp: (e) => _onPagePointerUpOrCancel(
                              e,
                              pageIndex,
                              stylusOnly,
                            ),
                            onPointerCancel: (e) => _onPagePointerUpOrCancel(
                              e,
                              pageIndex,
                              stylusOnly,
                            ),
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: PaperPatternPainter(
                                      invert: smartInvert,
                                      backgroundColor: page.paperColor,
                                      pattern: page.paperPattern,
                                    ),
                                  ),
                                ),

                                for (final img in page.images)
                                  _buildPageImageWidget(
                                    page: page,
                                    img: img,
                                    smartInvert: smartInvert,
                                  ),

                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: StudyCanvasPainter(
                                      invert: smartInvert || isDarkPaperColor(page.paperColor),
                                      strokes: page.strokes,
                                      laserStrokes: _laserStrokes,
                                      currentStroke: pageIndex == _activePageIndex
                                          ? _currentStroke
                                          : null,
                                      detectedShapePreview:
                                          pageIndex == _activePageIndex
                                              ? _detectedShapePreview
                                              : null,
                                      lassoPath: pageIndex == _lassoPageIndex
                                          ? _lassoPath
                                          : null,
                                      selectedStrokeIds:
                                          pageIndex == _lassoPageIndex
                                              ? _selectedStrokeIds
                                              : const {},
                                      accentColor: c.accent,
                                      pageIndex: pageIndex,
                                      totalPages: _doc.pages.length,
                                      pdfPageNumber: page.pdfPageNumber,
                                      isBookmarked: page.isBookmarked,
                                      outlineTitle: page.outlineTitle,
                                    ),
                                  ),
                                ),

                                for (final box in page.textBoxes)
                                  Positioned(
                                    left: box.x,
                                    top: box.y,
                                    width: box.width,
                                    child: GestureDetector(
                                      onTap: () => _promptCreateTextBox(
                                        themedCtx,
                                        pageIndex,
                                        Offset(box.x, box.y),
                                        existing: box,
                                      ),
                                      onPanUpdate: (d) {
                                        setState(() {
                                          box.x = (box.x + d.delta.dx)
                                              .clamp(12.0, page.width - box.width);
                                          box.y = (box.y + d.delta.dy)
                                              .clamp(12.0, page.height - 40);
                                        });
                                        _scheduleAutoSave();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: (smartInvert
                                                  ? Colors.white
                                                  : Colors.black)
                                              .withValues(alpha: 0.03),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(
                                            color: c.accent.withValues(alpha: 0.16),
                                          ),
                                        ),
                                        child: Text(
                                          box.text,
                                          style: TextStyle(
                                            fontSize: box.fontSize,
                                            fontWeight: box.isBold
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: Color(box.colorValue)
                                                .withSaberInversion(smartInvert),
                                            height: 1.35,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),

                        // Interactive Sticky Comment Pins above drawing Listener
                        for (final pin in page.comments)
                          _buildCommentPinWidget(
                            themedCtx: themedCtx,
                            pageIndex: pageIndex,
                            page: page,
                            pin: pin,
                            c: c,
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // Subtle Top-Right Page Bookmark Ribbon Button (outside Listener)
              Positioned(
                top: 8,
                right: 8,
                child: Tooltip(
                  message: page.isBookmarked ? 'Remove Bookmark' : 'Bookmark Page',
                  child: TdPressable(
                    onTap: () => _togglePageBookmark(pageIndex),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: page.isBookmarked
                            ? c.amber.withValues(alpha: 0.22)
                            : (smartInvert
                                ? Colors.black.withValues(alpha: 0.45)
                                : Colors.white.withValues(alpha: 0.78)),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: page.isBookmarked
                              ? c.amber.withValues(alpha: 0.65)
                              : c.borderButton,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.bookmark,
                            size: 13,
                            color: page.isBookmarked ? c.amber : c.textSecondary,
                          ),
                          if (page.pdfPageNumber != null) ...[
                            const SizedBox(width: 4),
                            Text(
                              'PDF ${page.pdfPageNumber}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: page.isBookmarked
                                    ? c.amber
                                    : c.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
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

  Widget _buildPageImageWidget({
    required StudyPage page,
    required StudyImageBox img,
    required bool smartInvert,
  }) {
    final isLockedPdfBg = page.pdfPageNumber != null &&
        img.x == 0 &&
        img.y == 0 &&
        (img.width - page.width).abs() < 2;

    final layer = ClipRRect(
      borderRadius: isLockedPdfBg
          ? BorderRadius.zero
          : BorderRadius.circular(8),
      child: StudyImageLayer(
        urlOrBase64: img.urlOrBase64,
        smartInvert: smartInvert,
        fit: BoxFit.contain,
      ),
    );

    return Positioned(
      left: img.x,
      top: img.y,
      width: img.width,
      height: img.height,
      child: isLockedPdfBg
          ? layer
          : GestureDetector(
              onPanUpdate: _tool == StudyToolType.lasso
                  ? (d) {
                      setState(() {
                        img.x += d.delta.dx;
                        img.y += d.delta.dy;
                      });
                      _scheduleAutoSave();
                    }
                  : null,
              child: layer,
            ),
    );
  }

  Widget _buildCommentPinWidget({
    required BuildContext themedCtx,
    required int pageIndex,
    required StudyPage page,
    required StudyCommentPin pin,
    required FinanceColors c,
  }) {
    final trimmed = pin.text.trim();
    // Compact circular C (Canvas) / N (Note) page pins
    if (trimmed == '[[PIN:canvas]]' || trimmed == '[[PIN:note]]') {
      final isCanvas = trimmed == '[[PIN:canvas]]';
      final badgeColor =
          isCanvas ? const Color(0xFF06B6D4) : const Color(0xFFF59E0B);
      final left = (pin.x - 18).clamp(6.0, page.width - 42.0);
      final top = (pin.y - 18).clamp(6.0, page.height - 42.0);

      return Positioned(
        left: left,
        top: top,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (details) {
            final scale = _lastDisplayW / page.width;
            final dx = details.delta.dx / (scale > 0 ? scale : 1.0);
            final dy = details.delta.dy / (scale > 0 ? scale : 1.0);
            final idx = page.comments.indexWhere((p) => p.id == pin.id);
            if (idx < 0) return;
            final current = page.comments[idx];
            setState(() {
              page.comments[idx] = current.copyWith(
                x: (current.x + dx).clamp(24.0, page.width - 24.0),
                y: (current.y + dy).clamp(24.0, page.height - 24.0),
              );
            });
          },
          onPanEnd: (_) => _scheduleAutoSave(),
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() {
              if (isCanvas) {
                _activeCanvasPinKey = '${_note.id}_pin_${pin.id}';
                _activePinLabel = 'Canvas Pin · Page ${pageIndex + 1}';
                _showFloatingCanvas = true;
              } else {
                _activeNotePinKey = '${_note.id}_pin_${pin.id}';
                _showFloatingNote = true;
              }
            });
          },
          onLongPress: () async {
            final confirm = await showDialog<bool>(
              context: themedCtx,
              builder: (dlgCtx) => AlertDialog(
                backgroundColor: c.bgPrimary,
                title: Text(
                  isCanvas ? 'Remove Canvas (C) Pin?' : 'Remove Note (N) Pin?',
                  style: TextStyle(color: c.textPrimary, fontSize: 16),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dlgCtx, false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(dlgCtx, true),
                    child: Text('Delete', style: TextStyle(color: c.rose)),
                  ),
                ],
              ),
            );
            if (confirm == true && mounted) {
              setState(() {
                _doc.pages[pageIndex].comments.removeWhere((p) => p.id == pin.id);
              });
              _scheduleAutoSave();
            }
          },
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  badgeColor,
                  Color.lerp(badgeColor, Colors.black, 0.20) ?? badgeColor,
                ],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.92),
                width: 2.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: badgeColor.withValues(alpha: 0.55),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Text(
              isCanvas ? 'C' : 'N',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: Color(0xFF0F172A),
                height: 1.0,
              ),
            ),
          ),
        ),
      );
    }

    final baseColor = pin.resolved ? c.emerald : Color(pin.colorValue);
    final left = (pin.x - 22).clamp(8.0, page.width - 56.0);
    final top = (pin.y - 22).clamp(8.0, page.height - 56.0);

    return Positioned(
      left: left,
      top: top,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (details) {
          final scale = _lastDisplayW / page.width;
          final dx = details.delta.dx / (scale > 0 ? scale : 1.0);
          final dy = details.delta.dy / (scale > 0 ? scale : 1.0);
          final idx = page.comments.indexWhere((p) => p.id == pin.id);
          if (idx < 0) return;
          final current = page.comments[idx];
          setState(() {
            page.comments[idx] = current.copyWith(
              x: (current.x + dx).clamp(24.0, page.width - 24.0),
              y: (current.y + dy).clamp(24.0, page.height - 24.0),
            );
          });
        },
        onPanEnd: (_) => _scheduleAutoSave(),
        onTap: () => _promptCommentPinSheet(
          themedCtx,
          pageIndex,
          Offset(pin.x, pin.y),
          existing: pin,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    baseColor,
                    Color.lerp(baseColor, Colors.black, 0.22) ?? baseColor,
                  ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.88),
                  width: 2.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: baseColor.withValues(alpha: 0.55),
                    blurRadius: 16,
                    spreadRadius: 1,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                pin.resolved
                    ? LucideIcons.checkCircle
                    : LucideIcons.messageSquare,
                size: 20,
                color: Colors.white,
              ),
            ),
            if (pin.text.trim().isNotEmpty) ...[
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 190),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xE812141C),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: baseColor.withValues(alpha: 0.6),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Text(
                    pin.text.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(
                        alpha: pin.resolved ? 0.65 : 0.96,
                      ),
                      decoration: pin.resolved
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildToolChip(
    StudyToolType t,
    FinanceColors c,
    bool smartInvert, {
    required bool isVertical,
    bool compact = true,
    VoidCallback? onInteract,
  }) {
    final isSelected = _tool == t;
    final dotColor = t == StudyToolType.highlighter
        ? _highlighterColor.withSaberInversion(smartInvert)
        : (t == StudyToolType.eraser ||
                t == StudyToolType.lasso ||
                t == StudyToolType.pan ||
                t == StudyToolType.textBox ||
                t == StudyToolType.comment ||
                t == StudyToolType.laserPointer
            ? null
            : _inkColor.withSaberInversion(smartInvert));

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isVertical ? 0 : (compact ? 1 : 2),
        vertical: isVertical ? (compact ? 1 : 2) : 0,
      ),
      child: Semantics(
        label: t.label,
        button: true,
        selected: isSelected,
        child: Tooltip(
          message: t.label,
          child: TdPressable(
            onTap: () {
              onInteract?.call();
              HapticFeedback.selectionClick();
              setState(() {
                if (_tool == t &&
                    t != StudyToolType.pan &&
                    t != StudyToolType.textBox &&
                    t != StudyToolType.comment) {
                  _showToolOptions = !_showToolOptions;
                } else {
                  _selectTool(t);
                  _showToolOptions = false;
                  if (t != StudyToolType.lasso) {
                    _selectedStrokeIds.clear();
                    _lassoPath = null;
                  }
                }
              });
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: EdgeInsets.symmetric(
                    horizontal: isVertical ? (compact ? 7 : 9) : (compact ? 8 : 10),
                    vertical: isVertical ? (compact ? 6.5 : 8) : (compact ? 6 : 7.5),
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? c.accent.withValues(alpha: 0.22)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isSelected
                          ? c.accent.withValues(alpha: 0.65)
                          : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (t == StudyToolType.ballpointPen)
                        MindToolIcon(
                          kind: 'fountain',
                          size: 17,
                          color: isSelected ? c.accent : c.textSecondary,
                          active: isSelected,
                        )
                      else if (t == StudyToolType.pencil)
                        MindToolIcon(
                          kind: 'pencil',
                          size: 17,
                          color: isSelected ? c.accent : c.textSecondary,
                          active: isSelected,
                        )
                      else if (t == StudyToolType.highlighter)
                        MindToolIcon(
                          kind: 'highlighter',
                          size: 17,
                          color: isSelected ? c.accent : c.textSecondary,
                          active: isSelected,
                        )
                      else if (t == StudyToolType.eraser)
                        MindToolIcon(
                          kind: 'eraser',
                          size: 17,
                          color: isSelected ? c.accent : c.textSecondary,
                          active: isSelected,
                        )
                      else
                        Icon(
                          t.icon,
                          size: 16,
                          color: isSelected ? c.accent : c.textSecondary,
                        ),
                      if (dotColor != null) ...[
                        const SizedBox(width: 4),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showCustomZoomSheet(
    BuildContext themedCtx, {
    required FinanceColors c,
  }) {
    final pctCtrl = TextEditingController(
      text: '${(_currentScale * 100).round()}',
    );
    double tempScale = _currentScale.clamp(0.25, 8.0);
    const presets = <double>[0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0, 5.0];

    showMindModalSheet<void>(
      themedCtx,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (_, setSheet) => FinanceModalSheet(
          title: 'Custom Zoom',
          titleLeading: Icon(LucideIcons.scanSearch, size: 18, color: c.cyan),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: tempScale,
                      min: 0.25,
                      max: 8.0,
                      divisions: 155,
                      label: '${(tempScale * 100).round()}%',
                      onChanged: (v) {
                        setSheet(() {
                          tempScale = v;
                          pctCtrl.text = '${(v * 100).round()}';
                        });
                        _setZoomScale(v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 72,
                    child: TextField(
                      controller: pctCtrl,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(
                        isDense: true,
                        suffixText: '%',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                      ),
                      onSubmitted: (raw) {
                        final parsed = double.tryParse(raw.trim());
                        if (parsed == null) return;
                        final clamped = (parsed / 100.0).clamp(0.25, 8.0);
                        setSheet(() => tempScale = clamped);
                        _setZoomScale(clamped);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in presets)
                    TdPressable(
                      onTap: () {
                        setSheet(() {
                          tempScale = p;
                          pctCtrl.text = '${(p * 100).round()}';
                        });
                        _setZoomScale(p);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: (tempScale - p).abs() < 0.03
                              ? c.cyan.withValues(alpha: 0.22)
                              : c.bgSecondary,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: (tempScale - p).abs() < 0.03
                                ? c.cyan
                                : c.borderButton,
                          ),
                        ),
                        child: Text(
                          '${(p * 100).round()}%',
                          style: FinanceTypography.mono(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: (tempScale - p).abs() < 0.03
                                ? c.cyan
                                : c.textPrimary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        setSheet(() {
                          tempScale = 1.0;
                          pctCtrl.text = '100';
                        });
                        _resetZoom();
                      },
                      icon: const Icon(LucideIcons.rotateCcw, size: 15),
                      label: const Text('Reset 100%'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        final parsed = double.tryParse(pctCtrl.text.trim());
                        if (parsed != null) {
                          _setZoomScale((parsed / 100.0).clamp(0.25, 8.0));
                        }
                        Navigator.of(sheetCtx).pop();
                      },
                      child: const Text('Apply'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(pctCtrl.dispose);
  }

  void _showToolbarFeatureInfoDialog(
    BuildContext themedCtx, {
    required FinanceColors c,
    required _ToolbarFeatureInfo item,
    required String toolbarTitle,
    required List<_ToolbarFeatureInfo> allItems,
  }) {
    HapticFeedback.mediumImpact();
    showDialog<void>(
      context: themedCtx,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: c.bgPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: item.accent.withValues(alpha: 0.45)),
        ),
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: item.accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: item.accent.withValues(alpha: 0.45)),
              ),
              child: Icon(item.icon, size: 17, color: item.accent),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                item.title,
                style: FinanceTypography.display(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: c.textPrimary,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          item.description,
          style: TextStyle(fontSize: 13.5, height: 1.45, color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dlgCtx).pop();
              _showToolbarGuideSheet(
                themedCtx,
                c: c,
                title: toolbarTitle,
                subtitle: 'Hold any toolbar item for 3 seconds to see its info.',
                items: allItems,
              );
            },
            child: Text('All Features', style: TextStyle(color: c.cyan)),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _showToolbarGuideSheet(
    BuildContext themedCtx, {
    required FinanceColors c,
    required String title,
    required String subtitle,
    required List<_ToolbarFeatureInfo> items,
  }) {
    HapticFeedback.selectionClick();
    showMindModalSheet<void>(
      themedCtx,
      builder: (_) => FinanceModalSheet(
        title: title,
        titleLeading: Icon(LucideIcons.info, size: 18, color: c.cyan),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              subtitle,
              style: TextStyle(fontSize: 12, color: c.textTertiary),
            ),
            const SizedBox(height: 12),
            for (final item in items) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: c.bgSecondary,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: c.borderButton),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: item.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: item.accent.withValues(alpha: 0.40),
                        ),
                      ),
                      child: Icon(item.icon, size: 16, color: item.accent),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.description,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.38,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showStylusShortcutsSheet(
    BuildContext themedCtx, {
    required FinanceColors c,
  }) {
    showMindModalSheet<void>(
      themedCtx,
      builder: (_) => StatefulBuilder(
        builder: (_, setSheet) => FinanceModalSheet(
          title: 'Active Stylus Shortcuts',
          titleLeading: Icon(LucideIcons.pointer, size: 18, color: c.sky),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Enable Stylus Shortcuts'),
                subtitle: const Text(
                  'Works with side/barrel button presses and quick double/triple taps',
                ),
                value: _stylusPrefs.enabled,
                onChanged: (v) {
                  final next = _stylusPrefs.copyWith(enabled: v);
                  setState(() => _stylusPrefs = next);
                  setSheet(() {});
                  unawaited(StylusShortcutPrefs.save(next));
                },
              ),
              const SizedBox(height: 8),
              Text(
                'DOUBLE-CLICK / DOUBLE-TAP',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: c.textTertiary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: StylusShortcutAction.values.map((action) {
                  final selected = _stylusPrefs.doubleClickAction == action;
                  return ChoiceChip(
                    avatar: Icon(action.icon, size: 14),
                    label: Text(action.label),
                    selected: selected,
                    onSelected: (_) {
                      final next =
                          _stylusPrefs.copyWith(doubleClickAction: action);
                      setState(() => _stylusPrefs = next);
                      setSheet(() {});
                      unawaited(StylusShortcutPrefs.save(next));
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Text(
                'TRIPLE-CLICK / TRIPLE-TAP',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: c.textTertiary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: StylusShortcutAction.values.map((action) {
                  final selected = _stylusPrefs.tripleClickAction == action;
                  return ChoiceChip(
                    avatar: Icon(action.icon, size: 14),
                    label: Text(action.label),
                    selected: selected,
                    onSelected: (_) {
                      final next =
                          _stylusPrefs.copyWith(tripleClickAction: action);
                      setState(() => _stylusPrefs = next);
                      setSheet(() {});
                      unawaited(StylusShortcutPrefs.save(next));
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolIconBtn({
    required FinanceColors c,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool enabled = true,
  }) {
    return Semantics(
      label: label,
      button: true,
      enabled: enabled,
      child: Tooltip(
        message: label,
        child: TdPressable(
          onTap: enabled ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Center(
              child: Icon(
                icon,
                size: 17,
                color: enabled
                    ? c.textPrimary
                    : c.textTertiary.withValues(alpha: 0.4),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Safe Stateful Modal Sheets (Controllers disposed inside State.dispose()) ─

