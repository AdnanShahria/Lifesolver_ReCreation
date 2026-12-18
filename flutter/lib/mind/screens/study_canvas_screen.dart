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

import '../../_core/offline/sync_engine.dart';
import '../../auth/providers/auth_provider.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../../focus/widgets/study_focus_corner_prompt.dart';
import '../canvas/paper_pattern_painter.dart';
import '../canvas/saber_color_utils.dart';
import '../canvas/shape_detector.dart';
import '../canvas/study_canvas_history.dart';
import '../canvas/study_canvas_painter.dart';
import '../models/mind_enums.dart';
import '../models/note_item.dart';
import '../models/study_canvas_models.dart';
import '../providers/mind_providers.dart';
import '../services/mind_local_cache.dart';
import '../widgets/mind_ui_library.dart';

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
  const StudyCanvasScreen({super.key, required this.initialNote});

  final NoteItem initialNote;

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

  StudyToolType _tool = StudyToolType.fountainPen;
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
  int? _drawingPointerId;

  // Study timer stopwatch
  bool _studyTimerRunning = false;
  int _studySeconds = 0;
  Timer? _studyTicker;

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
    _activePageIndex = _doc.activePageIndex.clamp(0, _doc.pages.length - 1);
    _titleController = TextEditingController(text: _note.title);
    _transformCtrl.addListener(_onTransformChanged);
    _scrollCtrl.addListener(_onCanvasScrolled);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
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
    });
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
        state == AppLifecycleState.detached) {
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
    if (_isDirty) {
      unawaited(_saveLocalNow(pendingCloudSync: true));
    }
    _shapePreviewTimer?.cancel();
    _studyTicker?.cancel();
    _transformCtrl.removeListener(_onTransformChanged);
    _transformCtrl.dispose();
    _scrollCtrl.removeListener(_onCanvasScrolled);
    _scrollCtrl.dispose();
    _titleController.dispose();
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

  void _onCanvasScrolled() {
    if (!_scrollCtrl.hasClients || _drawingPointerId != null || _doc.pages.isEmpty) {
      return;
    }
    final viewportHeight = _scrollCtrl.position.viewportDimension;
    final targetMid = _scrollCtrl.offset + viewportHeight * 0.42;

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

  void _setZoomScale(double targetScale) {
    HapticFeedback.selectionClick();
    final next = targetScale.clamp(0.45, 4.5);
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
      final rawCanvas = _doc.toJson();
      final dehydrated = await MindLocalCache.dehydrateCanvasForCloud(
        rawCanvas,
        uploadMedia: (bytes, filename, mimeType) async {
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

  void _toggleStudyTimer() {
    HapticFeedback.selectionClick();
    if (_studyTimerRunning) {
      _studyTicker?.cancel();
      setState(() => _studyTimerRunning = false);
    } else {
      _studyTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _studySeconds++);
      });
      setState(() => _studyTimerRunning = true);
    }
  }

  String _formatDuration(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ── Pointer Handling (Drawing, Erasing, Lasso, Shape Snap, Laser, Comment) ─

  bool _shouldHandleDraw(PointerEvent event, bool stylusOnly) {
    if (_tool == StudyToolType.pan) return false;
    if (stylusOnly && event.kind == PointerDeviceKind.touch) return false;
    return true;
  }

  void _onGlobalPointerDown(PointerDownEvent event) {
    if (_activePointers[event.pointer] == event.kind &&
        _activePointers.containsKey(event.pointer)) {
      return;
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

    if (!_shouldHandleDraw(event, stylusOnly)) return;

    _drawingPointerId = event.pointer;
    if (_activePageIndex != pageIndex) {
      setState(() {
        _activePageIndex = pageIndex;
        _doc.activePageIndex = pageIndex;
      });
    }

    final pos = event.localPosition;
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

    final newStroke = StudyStroke(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      toolId: _tool,
      colorValue: _activeToolColor.toARGB32(),
      size: _activeToolSize,
      points: [StudyPoint(pos.dx, pos.dy, pressure)],
      pressureEnabled: _tool == StudyToolType.fountainPen,
      smoothing: _tool == StudyToolType.shapePen ? 0.0 : 0.58,
      streamline: _tool == StudyToolType.shapePen ? 0.0 : 0.58,
      thinning: _tool == StudyToolType.fountainPen ? 0.48 : 0.0,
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
    if (stylusOnly && event.kind == PointerDeviceKind.touch) return;
    if (_activePointers.length > 1 || _drawingPointerId != event.pointer) {
      return;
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

  void _onPagePointerUpOrCancel(
    PointerEvent event,
    int pageIndex,
    bool stylusOnly,
  ) {
    _activePointers.remove(event.pointer);
    if (stylusOnly && event.kind == PointerDeviceKind.touch) return;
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
        );
      }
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
    final result = await showMindModalSheet<_TextBoxEditResult>(
      themedCtx,
      builder: (_) => _TextBoxEditorSheet(existing: existing),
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
      } else {
        final box = StudyTextBox(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          x: pos.dx.clamp(24.0, _doc.pages[pageIndex].width - 240),
          y: pos.dy.clamp(24.0, _doc.pages[pageIndex].height - 80),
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
      final bytes = await picked.readAsBytes();
      String src;
      try {
        src = await ref.read(mindApiServiceProvider).uploadImage(
              bytes: bytes,
              filename:
                  picked.name.isNotEmpty ? picked.name : 'study_diagram.jpg',
            );
      } catch (_) {
        src = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        await StudyImageCache.loadAndCache(src, predecodedBytes: bytes);
      }
      if (!mounted) return;
      setState(() {
        _activePage.images.add(
          StudyImageBox(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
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
      int pdfIdx = 0;
      final baseTs = DateTime.now().microsecondsSinceEpoch;

      await for (final raster in Printing.raster(pdfBytes, dpi: 135)) {
        if (!mounted) return;
        pdfIdx++;
        final pngBytes = await raster.toPng();
        final compressed = await MindLocalCache.compressRasterPage(pngBytes);
        final dataUri =
            'data:${compressed.mimeType};base64,${base64Encode(compressed.bytes)}';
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
                id: '${baseTs}_pdf_img_$pdfIdx',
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

      // Upload original PDF to R2/database and sync canvas immediately
      final bytesForUpload = pdfBytes;
      final fileNameForUpload =
          picked.name.isNotEmpty ? picked.name : 'study_document.pdf';
      try {
        final uploaded = await ref
            .read(mindApiServiceProvider)
            .uploadStudyFile(
              bytes: bytesForUpload,
              filename: fileNameForUpload,
              mimeType: 'application/pdf',
              folderId: _note.folderId,
              noteId: SyncEngine.instance.resolveServerId(_note.id),
            )
            .timeout(const Duration(seconds: 25));
        if (mounted && uploaded.url.isNotEmpty) {
          _doc.sourcePdfUrl = uploaded.url;
        }
      } catch (_) {
        // Offline / storage-optional: rasterized pages already embedded cleanly
      }
      if (mounted) {
        unawaited(_saveNow(silent: true));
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
    final totalStrokes =
        _doc.pages.fold<int>(0, (sum, p) => sum + p.strokes.length);
    final totalPins =
        _doc.pages.fold<int>(0, (sum, p) => sum + p.comments.length);
    final lines = <String>[
      'Core Idea: $title${_note.studySubject != null ? ' (${_note.studySubject})' : ''}.',
      if (_note.markedSnippet != null && _note.markedSnippet!.trim().isNotEmpty)
        '• Key Cue: ${_note.markedSnippet!.trim()}',
      for (final s in snippets.take(5)) '• $s',
      if (snippets.isEmpty)
        '• $totalStrokes handwritten ink strokes and $totalPins comment pins across ${_doc.pages.length} page(s).',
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
              Row(
                children: kStudyPaperColors.map((preset) {
                  final selected =
                      _activePage.paperColorValue == preset.colorValue;
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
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
                          color: Color(preset.colorValue),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected ? c.accent : c.borderButtonHover,
                            width: selected ? 2.5 : 1,
                          ),
                        ),
                        child: selected
                            ? Icon(LucideIcons.check, size: 15, color: c.accent)
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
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
    final isWide = MediaQuery.sizeOf(context).width >= 760;

    final surroundColor =
        studioSurroundDark ? const Color(0xFF06070B) : const Color(0xFFE5ECF5);

    final hasTouchPointer =
        _activePointers.values.any((k) => k == PointerDeviceKind.touch);
    final isStylusDrawing = _drawingPointerId != null &&
        _activePointers[_drawingPointerId] != PointerDeviceKind.touch;
    final allowPanOrScroll = _tool == StudyToolType.pan ||
        _activePointers.length >= 2 ||
        (stylusOnly &&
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
                      // ── Top Studio HUD ─────────────────────────────────
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                        child: FinanceGlassPill(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          child: Row(
                            children: [
                              TdPressable(
                                onTap: () async {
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
                                flex: 2,
                                child: TextField(
                                  controller: _titleController,
                                  onChanged: (_) => _scheduleAutoSave(),
                                  style: FinanceTypography.display(
                                    fontSize: 15,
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
                              Flexible(
                                flex: isWide ? 5 : 3,
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (isWide) ...[
                                        BenchoLiquidToggle(
                                          value: stylusOnly,
                                          onChanged: (v) {
                                            ref
                                                .read(mindStylusOnlyProvider.notifier)
                                                .state = v;
                                          },
                                          label: 'Palm Reject',
                                          icon: LucideIcons.hand,
                                          activeColor: c.sky,
                                        ),
                                        const SizedBox(width: 6),
                                      ],

                                      // Page Outline & Bookmarks Drawer Trigger
                                      Tooltip(
                                        message: 'Outline / Bookmarks',
                                        child: TdPressable(
                                          onTap: () => _openPageOutlineSheet(themedCtx),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: bookmarkedCount > 0
                                                  ? c.amberSoft
                                                  : c.bgSecondary,
                                              borderRadius: BorderRadius.circular(999),
                                              border: Border.all(
                                                color: bookmarkedCount > 0
                                                    ? c.amber.withValues(alpha: 0.45)
                                                    : c.borderButton,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  LucideIcons.panelLeft,
                                                  size: 13,
                                                  color: bookmarkedCount > 0
                                                      ? c.amber
                                                      : c.textSecondary,
                                                ),
                                                if (isWide) ...[
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    'Outline',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: c.textPrimary,
                                                    ),
                                                  ),
                                                ],
                                                if (bookmarkedCount > 0) ...[
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    '$bookmarkedCount★',
                                                    style: TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight: FontWeight.w700,
                                                      color: c.amber,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),

                                      // 1) Independent Paper Sheet Dark / White Toggle
                                      Tooltip(
                                        message: smartInvert
                                            ? 'Paper Sheet: Dark Paper (Tap for White Paper)'
                                            : 'Paper Sheet: White Paper (Tap for Dark Paper)',
                                        child: TdPressable(
                                          onTap: () {
                                            final next = !smartInvert;
                                            ref
                                                .read(mindSmartInvertProvider.notifier)
                                                .state = next;
                                            setState(() => _doc.darkPaper = next);
                                            _scheduleAutoSave();
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: smartInvert
                                                  ? c.indigoSoft
                                                  : Colors.white.withValues(alpha: 0.92),
                                              borderRadius: BorderRadius.circular(999),
                                              border: Border.all(
                                                color: smartInvert
                                                    ? c.indigo.withValues(alpha: 0.5)
                                                    : c.borderButtonHover,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  smartInvert
                                                      ? LucideIcons.stickyNote
                                                      : LucideIcons.fileText,
                                                  size: 13,
                                                  color: smartInvert
                                                      ? c.indigo
                                                      : const Color(0xFF0F172A),
                                                ),
                                                if (isWide) ...[
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    smartInvert
                                                        ? 'Dark Paper'
                                                        : 'White Paper',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: smartInvert
                                                          ? c.indigo
                                                          : const Color(0xFF0F172A),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),

                                      // 2) Independent Studio Surround Dark / Light Toggle
                                      Tooltip(
                                        message: studioSurroundDark
                                            ? 'Studio Surround: Dark Surround (Tap for Light)'
                                            : 'Studio Surround: Light Surround (Tap for Dark)',
                                        child: TdPressable(
                                          onTap: () {
                                            ref
                                                .read(mindCanvasBackdropDarkProvider.notifier)
                                                .state = !studioSurroundDark;
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: studioSurroundDark
                                                  ? c.bgTertiary
                                                  : c.skySoft,
                                              borderRadius: BorderRadius.circular(999),
                                              border: Border.all(
                                                color: studioSurroundDark
                                                    ? c.borderButtonHover
                                                    : c.sky.withValues(alpha: 0.45),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  studioSurroundDark
                                                      ? LucideIcons.moon
                                                      : LucideIcons.sun,
                                                  size: 13,
                                                  color: studioSurroundDark
                                                      ? c.textPrimary
                                                      : c.sky,
                                                ),
                                                if (isWide) ...[
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    studioSurroundDark
                                                        ? 'Dark Surround'
                                                        : 'Light Surround',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w600,
                                                      color: studioSurroundDark
                                                          ? c.textPrimary
                                                          : c.sky,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),

                                      // Study Workflow: Mark Important
                                      TdPressable(
                                        onTap: () => _openMarkImportantSheet(themedCtx),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _note.isImportant
                                                ? c.amberSoft
                                                : c.bgSecondary,
                                            borderRadius: BorderRadius.circular(999),
                                            border: Border.all(
                                              color: _note.isImportant
                                                  ? c.amber.withValues(alpha: 0.55)
                                                  : c.borderButton,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                LucideIcons.star,
                                                size: 13,
                                                color: _note.isImportant
                                                    ? c.amber
                                                    : c.textSecondary,
                                              ),
                                              if (isWide) ...[
                                                const SizedBox(width: 4),
                                                Text(
                                                  _note.isImportant ? 'Important' : 'Mark',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: _note.isImportant
                                                        ? c.amber
                                                        : c.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),

                                      // Study Workflow: AI Summarize
                                      TdPressable(
                                        onTap: _isSummarizing
                                            ? null
                                            : () => _runAiSummarize(themedCtx),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: c.accentSoft,
                                            borderRadius: BorderRadius.circular(999),
                                            border: Border.all(
                                              color: c.accent.withValues(alpha: 0.45),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (_isSummarizing)
                                                SizedBox(
                                                  width: 12,
                                                  height: 12,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 1.8,
                                                    color: c.accent,
                                                  ),
                                                )
                                              else
                                                Icon(
                                                  LucideIcons.sparkles,
                                                  size: 13,
                                                  color: c.accent,
                                                ),
                                              if (isWide) ...[
                                                const SizedBox(width: 4),
                                                Text(
                                                  _isSummarizing
                                                      ? 'Summarizing...'
                                                      : 'AI Summarize',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color: c.accent,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),

                                      // Live Study Timer Pill
                                      TdPressable(
                                        onTap: _toggleStudyTimer,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _studyTimerRunning
                                                ? c.emeraldSoft
                                                : c.bgSecondary,
                                            borderRadius: BorderRadius.circular(999),
                                            border: Border.all(
                                              color: _studyTimerRunning
                                                  ? c.emerald
                                                  : c.borderButton,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                _studyTimerRunning
                                                    ? LucideIcons.pause
                                                    : LucideIcons.timer,
                                                size: 12,
                                                color: _studyTimerRunning
                                                    ? c.emerald
                                                    : c.textSecondary,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                _formatDuration(_studySeconds),
                                                style: FinanceTypography.mono(
                                                  fontSize: 11,
                                                  color: _studyTimerRunning
                                                      ? c.emerald
                                                      : c.textSecondary,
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
                              const SizedBox(width: 6),
                              // Pinned Page Indicator Badge ('1/1' etc.)
                              TdPressable(
                                onTap: () => _showPaperAndPageSheet(themedCtx),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.accentSoft,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${_activePageIndex + 1}/${_doc.pages.length}',
                                    style: FinanceTypography.mono(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: c.accent,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // ── Multi-Page Vertical Scroll + Pinch-Zoom Study Canvas ──
                      Expanded(
                        child: LayoutBuilder(
                          key: _viewportKey,
                          builder: (layoutCtx, constraints) {
                            final screenW =
                                constraints.maxWidth - (isWide ? 112 : 32);
                            _lastDisplayW =
                                math.min(screenW, 820.0).clamp(240.0, 820.0);
                            _lastTopPadding = 10.0;

                            return Stack(
                              children: [
                                Listener(
                                  behavior: HitTestBehavior.translucent,
                                  onPointerDown: _onGlobalPointerDown,
                                  onPointerUp: _onGlobalPointerUpOrCancel,
                                  onPointerCancel: _onGlobalPointerUpOrCancel,
                                  child: InteractiveViewer(
                                    transformationController: _transformCtrl,
                                    minScale: 0.45,
                                    maxScale: 4.5,
                                    boundaryMargin: const EdgeInsets.all(140),
                                    panEnabled: allowPanOrScroll,
                                    scaleEnabled: true,
                                    child: SingleChildScrollView(
                                      controller: _scrollCtrl,
                                      physics: allowPanOrScroll
                                          ? const BouncingScrollPhysics()
                                          : const NeverScrollableScrollPhysics(),
                                      padding: EdgeInsets.fromLTRB(
                                        isWide ? 82 : 16,
                                        _lastTopPadding,
                                        16,
                                        isWide ? 90 : 155,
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

                                // Top-Right Zoom HUD Pill (- | 100% | + | Fit) & Status Badges
                                Positioned(
                                  top: 8,
                                  left: isWide ? 84 : 14,
                                  right: 14,
                                  child: Align(
                                    alignment: Alignment.topRight,
                                    child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    alignment: WrapAlignment.end,
                                    children: [
                                      if (stylusOnly)
                                        FinanceGlassPill(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          borderColor: c.sky.withValues(alpha: 0.45),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                LucideIcons.penTool,
                                                size: 11,
                                                color: c.sky,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                'Stylus Only',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: c.sky,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (_isImportingPdf)
                                        FinanceGlassPill(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 4,
                                          ),
                                          borderColor: c.accent.withValues(alpha: 0.45),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              SizedBox(
                                                width: 11,
                                                height: 11,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 1.8,
                                                  color: c.accent,
                                                ),
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                'Importing PDF...',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: c.accent,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      if (_isSaving || _isDirty)
                                        FinanceGlassPill(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          child: Text(
                                            _isSaving ? 'Saving...' : 'Unsaved',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w600,
                                              color: _isSaving ? c.cyan : c.amber,
                                            ),
                                          ),
                                        ),

                                      // GoodNotes Zoom HUD Pill (- | 100% | + | Fit)
                                      FinanceGlassPill(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 3,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Tooltip(
                                              message: 'Zoom Out',
                                              child: TdPressable(
                                                onTap: () => _zoomBy(-0.25),
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 3,
                                                  ),
                                                  child: Text(
                                                    '-',
                                                    style: FinanceTypography.mono(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.w700,
                                                      color: c.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '|',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: c.separator,
                                              ),
                                            ),
                                            TdPressable(
                                              onTap: _resetZoom,
                                              child: Padding(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 3,
                                                ),
                                                child: Text(
                                                  '${(_currentScale * 100).round()}%',
                                                  style: FinanceTypography.mono(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: c.textPrimary,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '|',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: c.separator,
                                              ),
                                            ),
                                            Tooltip(
                                              message: 'Zoom In',
                                              child: TdPressable(
                                                onTap: () => _zoomBy(0.25),
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 3,
                                                  ),
                                                  child: Text(
                                                    '+',
                                                    style: FinanceTypography.mono(
                                                      fontSize: 13,
                                                      fontWeight: FontWeight.w700,
                                                      color: c.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '|',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: c.separator,
                                              ),
                                            ),
                                            Tooltip(
                                              message: 'Fit to Width',
                                              child: TdPressable(
                                                onTap: _resetZoom,
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 3,
                                                  ),
                                                  child: Text(
                                                    'Fit',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w700,
                                                      color: (_currentScale - 1.0).abs() > 0.04
                                                          ? c.accent
                                                          : c.textSecondary,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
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

                  // ── Color & Stroke Width Popover ───────────────────────
                  if (_showToolOptions)
                    Positioned(
                      left: isWide ? 84 : 14,
                      right: isWide ? null : 14,
                      bottom: isWide ? 24 : 78,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 340),
                        child: FinanceGlassCard(
                          borderRadius: 18,
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '${_tool.label} Size (${_activeToolSize.toStringAsFixed(1)})',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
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
                              Slider(
                                value: _activeToolSize,
                                min: _tool == StudyToolType.highlighter ? 12 : 1.5,
                                max: _tool == StudyToolType.highlighter
                                    ? 54
                                    : (_tool == StudyToolType.eraser ? 48 : 22),
                                activeColor: c.accent,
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

                  // ── Ergonomic Floating Studio Dock ─────────────────────
                  if (isWide)
                    Positioned(
                      left: 12,
                      top: 76,
                      bottom: 18,
                      child: Center(
                        child: SingleChildScrollView(
                          child: AceternityFloatingDock(
                            axis: Axis.vertical,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 10,
                            ),
                            children: _buildDockItems(
                              themedCtx: themedCtx,
                              c: c,
                              smartInvert: smartInvert,
                              stylusOnly: stylusOnly,
                              isVertical: true,
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: 10,
                      child: AceternityFloatingDock(
                        axis: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        children: [
                          Flexible(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: _buildDockItems(
                                  themedCtx: themedCtx,
                                  c: c,
                                  smartInvert: smartInvert,
                                  stylusOnly: stylusOnly,
                                  isVertical: false,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Floating Study Focus Corner Prompt
                  Positioned(
                    right: 14,
                    bottom: isWide ? 18 : 76,
                    child: StudyFocusCornerPrompt(
                      studyTitle: _titleController.text.trim().isNotEmpty
                          ? _titleController.text.trim()
                          : 'Study Notebook',
                      mindNoteId: _note.id,
                      studyKind: 'canvas',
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

  List<Widget> _buildDockItems({
    required BuildContext themedCtx,
    required FinanceColors c,
    required bool smartInvert,
    required bool stylusOnly,
    required bool isVertical,
  }) {
    final divider = isVertical
        ? Container(
            width: 24,
            height: 1,
            color: c.separator,
            margin: const EdgeInsets.symmetric(vertical: 4),
          )
        : Container(
            width: 1,
            height: 22,
            color: c.separator,
            margin: const EdgeInsets.symmetric(horizontal: 4),
          );

    return [
      _toolIconBtn(
        c: c,
        icon: LucideIcons.undo2,
        label: 'Undo',
        enabled: _history.canUndo,
        onTap: _undo,
      ),
      _toolIconBtn(
        c: c,
        icon: LucideIcons.redo2,
        label: 'Redo',
        enabled: _history.canRedo,
        onTap: _redo,
      ),
      divider,
      for (final t in StudyToolType.values)
        _buildToolChip(t, c, smartInvert, isVertical: isVertical),
      divider,
      if (!isVertical) ...[
        BenchoLiquidToggle(
          value: stylusOnly,
          onChanged: (v) {
            ref.read(mindStylusOnlyProvider.notifier).state = v;
          },
          label: 'Palm',
          icon: LucideIcons.hand,
          activeColor: c.sky,
        ),
        divider,
      ],
      _toolIconBtn(
        c: c,
        icon: LucideIcons.fileUp,
        label: 'Import PDF',
        enabled: !_isImportingPdf,
        onTap: () => _importPdfPages(themedCtx),
      ),
      _toolIconBtn(
        c: c,
        icon: LucideIcons.imagePlus,
        label: 'Upload Diagram / Slide',
        onTap: () => _insertImageToPage(themedCtx),
      ),
      _toolIconBtn(
        c: c,
        icon: LucideIcons.layers,
        label: 'Add Flashcard from Note',
        onTap: () => _promptCreateFlashcardFromNote(themedCtx),
      ),
    ];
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
                                      invert: smartInvert,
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
    final baseColor = pin.resolved ? c.emerald : Color(pin.colorValue);
    final left = (pin.x - 22).clamp(8.0, page.width - 56.0);
    final top = (pin.y - 22).clamp(8.0, page.height - 56.0);

    return Positioned(
      left: left,
      top: top,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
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
        horizontal: isVertical ? 0 : 2,
        vertical: isVertical ? 2 : 0,
      ),
      child: Semantics(
        label: t.label,
        button: true,
        selected: isSelected,
        child: Tooltip(
          message: t.label,
          child: TdPressable(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() {
                if (_tool == t &&
                    t != StudyToolType.pan &&
                    t != StudyToolType.textBox &&
                    t != StudyToolType.comment) {
                  _showToolOptions = !_showToolOptions;
                } else {
                  _tool = t;
                  _showToolOptions = false;
                  if (t != StudyToolType.lasso) {
                    _selectedStrokeIds.clear();
                    _lassoPath = null;
                  }
                }
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              padding: EdgeInsets.symmetric(
                horizontal: isVertical ? 9 : 10,
                vertical: isVertical ? 8 : 7,
              ),
              decoration: BoxDecoration(
                color: isSelected ? c.accentSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isSelected
                      ? c.accent.withValues(alpha: 0.45)
                      : Colors.transparent,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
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
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(
              icon,
              size: 17,
              color: enabled ? c.textPrimary : c.textTertiary.withValues(alpha: 0.4),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Safe Stateful Modal Sheets (Controllers disposed inside State.dispose()) ─

class _CommentPinEditResult {
  const _CommentPinEditResult({
    this.text = '',
    this.colorValue = 0xFFF59E0B,
    this.resolved = false,
    this.deleted = false,
  });

  final String text;
  final int colorValue;
  final bool resolved;
  final bool deleted;
}

class _CommentPinEditorSheet extends StatefulWidget {
  const _CommentPinEditorSheet({this.existing});

  final StudyCommentPin? existing;

  @override
  State<_CommentPinEditorSheet> createState() => _CommentPinEditorSheetState();
}

class _CommentPinEditorSheetState extends State<_CommentPinEditorSheet> {
  late final TextEditingController _ctrl;
  late int _colorValue;
  late bool _resolved;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.existing?.text ?? '');
    _colorValue = widget.existing?.colorValue ?? _kCommentPinColors.first.toARGB32();
    _resolved = widget.existing?.resolved ?? false;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final pinColor = Color(_colorValue);

    return FinanceModalSheet(
      title: widget.existing == null ? 'Drop Study Comment Pin' : 'Study Comment Pin',
      titleLeading: Icon(
        LucideIcons.messageSquare,
        size: 18,
        color: _resolved ? c.emerald : pinColor,
      ),
      footer: Row(
        children: [
          if (widget.existing != null) ...[
            ObsidianInteractiveButton(
              label: 'Delete',
              icon: LucideIcons.trash2,
              accentColor: c.rose,
              isPrimary: false,
              compact: true,
              onPressed: () => Navigator.of(context).pop(
                const _CommentPinEditResult(deleted: true),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Cancel',
              isPrimary: false,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ObsidianInteractiveButton(
              label: widget.existing == null ? 'Pin Comment' : 'Save Pin',
              icon: LucideIcons.check,
              accentColor: _resolved ? c.emerald : pinColor,
              onPressed: () => Navigator.of(context).pop(
                _CommentPinEditResult(
                  text: _ctrl.text.trim(),
                  colorValue: _colorValue,
                  resolved: _resolved,
                ),
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('ANNOTATION / DOUBT / MARGIN NOTE'),
          TextField(
            controller: _ctrl,
            autofocus: true,
            maxLines: 4,
            minLines: 2,
            decoration: const InputDecoration(
              hintText: 'E.g. Re-check step 3 proof before exam, or ask professor...',
            ),
          ),
          const SizedBox(height: 14),
          const FieldLabel('PIN GLOW COLOR'),
          Row(
            children: _kCommentPinColors.map((clr) {
              final val = clr.toARGB32();
              final selected = _colorValue == val;
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: TdPressable(
                  onTap: () => setState(() => _colorValue = val),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: clr,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? Colors.white : Colors.transparent,
                        width: 2.5,
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: clr.withValues(alpha: 0.5),
                                blurRadius: 10,
                              ),
                            ]
                          : null,
                    ),
                    child: selected
                        ? const Icon(LucideIcons.check, size: 14, color: Colors.white)
                        : null,
                  ),
                ),
              );
            }).toList(),
          ),
          if (widget.existing != null) ...[
            const SizedBox(height: 14),
            BenchoLiquidToggle(
              value: _resolved,
              onChanged: (v) => setState(() => _resolved = v),
              label: 'Mark Comment as Resolved',
              icon: LucideIcons.checkCircle,
              activeColor: c.emerald,
            ),
          ],
        ],
      ),
    );
  }
}

class _PageOutlineSheet extends StatefulWidget {
  const _PageOutlineSheet({
    required this.doc,
    required this.activePageIndex,
    required this.smartInvert,
    required this.onSelectPage,
    required this.onToggleBookmark,
    required this.onDuplicatePage,
    required this.onDeletePage,
    required this.onAddPage,
    required this.onImportPdf,
    required this.onOpenPaperSettings,
  });

  final StudyDocument doc;
  final int activePageIndex;
  final bool smartInvert;
  final ValueChanged<int> onSelectPage;
  final ValueChanged<int> onToggleBookmark;
  final ValueChanged<int> onDuplicatePage;
  final ValueChanged<int> onDeletePage;
  final VoidCallback onAddPage;
  final VoidCallback onImportPdf;
  final VoidCallback onOpenPaperSettings;

  @override
  State<_PageOutlineSheet> createState() => _PageOutlineSheetState();
}

class _PageOutlineSheetState extends State<_PageOutlineSheet> {
  String _filter = 'all'; // 'all' | 'bookmarked'

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final pages = widget.doc.pages;
    final bookmarkedCount = pages.where((p) => p.isBookmarked).length;
    final visibleIndices = <int>[
      for (int i = 0; i < pages.length; i++)
        if (_filter == 'all' || pages[i].isBookmarked) i,
    ];

    return FinanceModalSheet(
      title: 'Page Outline & Bookmarks',
      titleLeading: Icon(LucideIcons.panelLeft, size: 18, color: c.accent),
      footer: Row(
        children: [
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Import PDF',
              icon: LucideIcons.fileUp,
              isPrimary: false,
              onPressed: widget.onImportPdf,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Add Page',
              icon: LucideIcons.plus,
              onPressed: () {
                widget.onAddPage();
                setState(() {});
              },
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.doc.sourcePdfName != null &&
              widget.doc.sourcePdfName!.isNotEmpty) ...[
            FinanceGlassCard(
              borderRadius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              borderColor: c.cyan.withValues(alpha: 0.35),
              child: Row(
                children: [
                  Icon(LucideIcons.fileText, size: 15, color: c.cyan),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.doc.sourcePdfName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: BoardPillTabs(
                  activeId: _filter,
                  onSelected: (id) => setState(() => _filter = id),
                  items: [
                    BoardPillTabItem(
                      id: 'all',
                      label: 'All Pages',
                      badge: pages.length,
                      icon: LucideIcons.layers,
                    ),
                    BoardPillTabItem(
                      id: 'bookmarked',
                      label: 'Bookmarked Only',
                      badge: bookmarkedCount,
                      icon: LucideIcons.star,
                      activeColor: c.amber,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              TdPressable(
                onTap: widget.onOpenPaperSettings,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: c.bgSecondary,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: c.borderButton),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(LucideIcons.contrast, size: 13, color: c.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        'Paper',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (visibleIndices.isEmpty)
            AstryxInsetSurface(
              padding: const EdgeInsets.all(18),
              child: Center(
                child: Text(
                  'No bookmarked pages yet. Tap the star or bookmark icon on any page to pin it here.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                ),
              ),
            )
          else
            for (final idx in visibleIndices) ...[
              _buildOutlinePageCard(
                c: c,
                idx: idx,
                page: pages[idx],
                isActive: idx == widget.activePageIndex,
                canDelete: pages.length > 1,
              ),
              const SizedBox(height: 9),
            ],
        ],
      ),
    );
  }

  Widget _buildOutlinePageCard({
    required FinanceColors c,
    required int idx,
    required StudyPage page,
    required bool isActive,
    required bool canDelete,
  }) {
    final title = (page.outlineTitle != null && page.outlineTitle!.trim().isNotEmpty)
        ? page.outlineTitle!.trim()
        : (page.pdfPageNumber != null
            ? 'PDF Page ${page.pdfPageNumber}'
            : 'Page ${idx + 1}');

    return TdPressable(
      onTap: () => widget.onSelectPage(idx),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isActive ? c.accentSoft : c.bgSecondary,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive ? c.accent.withValues(alpha: 0.6) : c.borderButton,
            width: isActive ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            // Live miniature paper preview thumbnail
            Container(
              width: 44,
              height: 60,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: c.borderButtonHover),
              ),
              child: CustomPaint(
                painter: PaperPatternPainter(
                  invert: widget.smartInvert,
                  backgroundColor: page.paperColor,
                  pattern: page.paperPattern,
                  preview: true,
                ),
                child: Center(
                  child: Text(
                    '${idx + 1}',
                    style: FinanceTypography.mono(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: (widget.smartInvert ? Colors.white : Colors.black)
                          .withValues(alpha: 0.55),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FinanceTypography.display(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: isActive ? c.accent : c.textPrimary,
                          ),
                        ),
                      ),
                      if (isActive) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.accent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'ACTIVE',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: c.accent,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${page.paperPattern.label} · ${page.strokes.length} strokes · ${page.comments.length} pins',
                    style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: page.isBookmarked ? 'Remove Bookmark' : 'Bookmark Page',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                LucideIcons.star,
                size: 16,
                color: page.isBookmarked ? c.amber : c.textTertiary,
              ),
              onPressed: () {
                widget.onToggleBookmark(idx);
                setState(() {});
              },
            ),
            IconButton(
              tooltip: 'Duplicate Page',
              visualDensity: VisualDensity.compact,
              icon: Icon(LucideIcons.copyPlus, size: 16, color: c.cyan),
              onPressed: () {
                widget.onDuplicatePage(idx);
                setState(() {});
              },
            ),
            IconButton(
              tooltip: 'Delete Page',
              visualDensity: VisualDensity.compact,
              icon: Icon(
                LucideIcons.trash2,
                size: 16,
                color: canDelete ? c.rose : c.textTertiary.withValues(alpha: 0.35),
              ),
              onPressed: canDelete
                  ? () {
                      widget.onDeletePage(idx);
                      setState(() {});
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _TextBoxEditResult {
  const _TextBoxEditResult({
    this.text = '',
    this.isBold = false,
    this.fontSize = 16,
    this.deleted = false,
  });

  final String text;
  final bool isBold;
  final double fontSize;
  final bool deleted;
}

class _TextBoxEditorSheet extends StatefulWidget {
  const _TextBoxEditorSheet({this.existing});

  final StudyTextBox? existing;

  @override
  State<_TextBoxEditorSheet> createState() => _TextBoxEditorSheetState();
}

class _TextBoxEditorSheetState extends State<_TextBoxEditorSheet> {
  late final TextEditingController _ctrl;
  late bool _isBold;
  late double _fontSize;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.existing?.text ?? '');
    _isBold = widget.existing?.isBold ?? false;
    _fontSize = widget.existing?.fontSize ?? 16;
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FinanceModalSheet(
      title: widget.existing == null ? 'Add Study Text Block' : 'Edit Text Block',
      titleLeading: Icon(LucideIcons.type, size: 18, color: c.accent),
      footer: Row(
        children: [
          if (widget.existing != null) ...[
            ObsidianInteractiveButton(
              label: 'Delete',
              icon: LucideIcons.trash2,
              accentColor: c.rose,
              isPrimary: false,
              compact: true,
              onPressed: () => Navigator.of(context).pop(
                const _TextBoxEditResult(deleted: true),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Cancel',
              isPrimary: false,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ObsidianInteractiveButton(
              label: 'Save Block',
              icon: LucideIcons.check,
              onPressed: () => Navigator.of(context).pop(
                _TextBoxEditResult(
                  text: _ctrl.text.trim(),
                  isBold: _isBold,
                  fontSize: _fontSize,
                ),
              ),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('THEOREM, DEFINITION, OR FORMULA'),
          TextField(
            controller: _ctrl,
            autofocus: true,
            maxLines: 5,
            minLines: 2,
            decoration: const InputDecoration(
              hintText: 'Write theorem, definition, or formula note...',
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              BenchoLiquidToggle(
                value: _isBold,
                onChanged: (v) => setState(() => _isBold = v),
                label: 'Bold',
                icon: LucideIcons.bold,
                activeColor: c.accent,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Size ${_fontSize.round()}pt',
                      style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                    ),
                    Slider(
                      value: _fontSize,
                      min: 12,
                      max: 28,
                      divisions: 8,
                      activeColor: c.accent,
                      onChanged: (v) => setState(() => _fontSize = v),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CreateFlashcardFromCanvasSheet extends ConsumerStatefulWidget {
  const _CreateFlashcardFromCanvasSheet({
    required this.initialDeck,
    required this.noteId,
  });

  final String initialDeck;
  final String noteId;

  @override
  ConsumerState<_CreateFlashcardFromCanvasSheet> createState() =>
      _CreateFlashcardFromCanvasSheetState();
}

class _CreateFlashcardFromCanvasSheetState
    extends ConsumerState<_CreateFlashcardFromCanvasSheet> {
  late final TextEditingController _deckCtrl;
  final TextEditingController _frontCtrl = TextEditingController();
  final TextEditingController _backCtrl = TextEditingController();
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _deckCtrl = TextEditingController(text: widget.initialDeck);
  }

  @override
  void dispose() {
    _deckCtrl.dispose();
    _frontCtrl.dispose();
    _backCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final front = _frontCtrl.text.trim();
    final back = _backCtrl.text.trim();
    final deck = _deckCtrl.text.trim().isEmpty ? 'General' : _deckCtrl.text.trim();
    if (front.isEmpty || back.isEmpty) {
      setState(() => _error = 'Enter both Question/Cue and Answer/Formula.');
      return;
    }

    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      await ref.read(mindFlashcardsProvider.notifier).createCard(
            front: front,
            back: back,
            deckName: deck,
            noteId: widget.noteId,
          );
      if (mounted) Navigator.of(context).pop(deck);
    } catch (err) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = 'Failed to create flashcard: $err';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FinanceModalSheet(
      title: 'Create Active Recall Card',
      titleLeading: Icon(LucideIcons.layers, size: 18, color: c.accent),
      footer: Row(
        children: [
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Cancel',
              isPrimary: false,
              onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ObsidianInteractiveButton(
              label: 'Add Card',
              icon: LucideIcons.plus,
              isLoading: _isSaving,
              onPressed: _isSaving ? null : _submit,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FieldLabel('DECK / SUBJECT'),
          TextField(
            controller: _deckCtrl,
            decoration: const InputDecoration(hintText: 'General'),
          ),
          const SizedBox(height: 12),
          const FieldLabel('QUESTION / CUE'),
          TextField(
            controller: _frontCtrl,
            autofocus: true,
            maxLines: 2,
            decoration: const InputDecoration(
              hintText: 'What key formula or concept are you testing?',
            ),
          ),
          const SizedBox(height: 12),
          const FieldLabel('ANSWER / FORMULA'),
          TextField(
            controller: _backCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Concise answer or mechanism...',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.rose),
            ),
          ],
        ],
      ),
    );
  }
}

class _MarkImportantSheet extends ConsumerStatefulWidget {
  const _MarkImportantSheet({
    required this.note,
    required this.pageTextCandidates,
  });

  final NoteItem note;
  final List<String> pageTextCandidates;

  @override
  ConsumerState<_MarkImportantSheet> createState() => _MarkImportantSheetState();
}

class _MarkImportantSheetState extends ConsumerState<_MarkImportantSheet> {
  late final TextEditingController _snippetCtrl;
  late bool _isImportant;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _isImportant = widget.note.isImportant;
    _snippetCtrl = TextEditingController(text: widget.note.markedSnippet ?? '');
  }

  @override
  void dispose() {
    _snippetCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      final snippet = _snippetCtrl.text.trim();
      final updated = await ref.read(mindNotesProvider.notifier).updateNote(
            widget.note.id,
            isImportant: _isImportant,
            markedSnippet: snippet,
          );
      if (mounted) Navigator.of(context).pop(updated);
    } catch (_) {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    return FinanceModalSheet(
      title: 'Mark Important & Pin Cue',
      titleLeading: Icon(LucideIcons.star, size: 18, color: c.amber),
      footer: Row(
        children: [
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Cancel',
              isPrimary: false,
              onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: ObsidianInteractiveButton(
              label: 'Save to Important Hub',
              icon: LucideIcons.bookmarkCheck,
              accentColor: c.amber,
              isLoading: _isSaving,
              onPressed: _isSaving ? null : _save,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BenchoLiquidToggle(
            value: _isImportant,
            onChanged: (v) => setState(() => _isImportant = v),
            label: 'Mark Notebook as Important',
            icon: LucideIcons.star,
            activeColor: c.amber,
          ),
          const SizedBox(height: 14),
          const FieldLabel('MARKED SNIPPET / EXAM CUE'),
          TextField(
            controller: _snippetCtrl,
            maxLines: 4,
            minLines: 2,
            onChanged: (val) {
              if (val.trim().isNotEmpty && !_isImportant) {
                setState(() => _isImportant = true);
              }
            },
            decoration: const InputDecoration(
              hintText:
                  'Highlight a theorem, key insight, or exam warning to pin in Important Hub...',
            ),
          ),
          if (widget.pageTextCandidates.isNotEmpty) ...[
            const SizedBox(height: 12),
            const FieldLabel('TAP A TEXT BLOCK TO USE AS SNIPPET'),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: widget.pageTextCandidates.take(6).map((txt) {
                return TdPressable(
                  onTap: () {
                    setState(() {
                      _snippetCtrl.text = txt;
                      _isImportant = true;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: c.amberSoft,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.amber.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      txt.length > 48 ? '${txt.substring(0, 48)}...' : txt,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _StudySummarySheet extends ConsumerStatefulWidget {
  const _StudySummarySheet({
    required this.noteTitle,
    required this.summaryText,
    required this.defaultDeck,
    required this.noteId,
    required this.onOpenCustomFlashcard,
  });

  final String noteTitle;
  final String summaryText;
  final String defaultDeck;
  final String noteId;
  final VoidCallback onOpenCustomFlashcard;

  @override
  ConsumerState<_StudySummarySheet> createState() => _StudySummarySheetState();
}

class _StudySummarySheetState extends ConsumerState<_StudySummarySheet> {
  final Set<int> _savedIndexes = <int>{};
  final Set<int> _savingIndexes = <int>{};

  List<String> _extractBullets(String raw) {
    final lines = raw
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final bullets = <String>[];
    for (final line in lines) {
      if (line.startsWith('•') ||
          line.startsWith('-') ||
          line.startsWith('*') ||
          RegExp(r'^\d+[\.\)]').hasMatch(line)) {
        final cleaned = line
            .replaceFirst(RegExp(r'^[•\-\*]+\s*'), '')
            .replaceFirst(RegExp(r'^\d+[\.\)]\s*'), '')
            .trim();
        if (cleaned.isNotEmpty) bullets.add(cleaned);
      }
    }
    if (bullets.isEmpty) {
      return lines.where((l) => l.length > 10).take(5).toList();
    }
    return bullets;
  }

  Future<void> _saveBulletToFlashcard(int index, String bullet) async {
    if (_savingIndexes.contains(index) || _savedIndexes.contains(index)) return;
    setState(() => _savingIndexes.add(index));
    try {
      String front;
      String back;
      final colonIdx = bullet.indexOf(':');
      if (colonIdx > 4 && colonIdx < bullet.length - 4 && colonIdx < 48) {
        front = '${widget.noteTitle} — ${bullet.substring(0, colonIdx).trim()}?';
        back = bullet.substring(colonIdx + 1).trim();
      } else {
        front = 'Key Point from ${widget.noteTitle} (#${index + 1})';
        back = bullet;
      }
      await ref.read(mindFlashcardsProvider.notifier).createCard(
            front: front,
            back: back,
            deckName: widget.defaultDeck,
            noteId: widget.noteId,
          );
      if (mounted) {
        setState(() {
          _savingIndexes.remove(index);
          _savedIndexes.add(index);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _savingIndexes.remove(index));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = FinanceColors.of(context);
    final bullets = _extractBullets(widget.summaryText);

    return FinanceModalSheet(
      title: 'AI Study Summary',
      titleLeading: Icon(LucideIcons.sparkles, size: 18, color: c.accent),
      footer: Row(
        children: [
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Custom Card',
              icon: LucideIcons.plus,
              isPrimary: false,
              onPressed: () {
                Navigator.of(context).pop();
                widget.onOpenCustomFlashcard();
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ObsidianInteractiveButton(
              label: 'Done',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FinanceGlassCard(
            borderRadius: 14,
            padding: const EdgeInsets.all(13),
            borderColor: c.accent.withValues(alpha: 0.35),
            child: SelectableText(
              widget.summaryText,
              style: TextStyle(
                fontSize: 13,
                height: 1.48,
                color: c.textPrimary,
              ),
            ),
          ),
          if (bullets.isNotEmpty) ...[
            const SizedBox(height: 16),
            const FieldLabel('1-TAP SAVE BULLET TO FLASHCARD'),
            for (int i = 0; i < bullets.length; i++) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.bgSecondary,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _savedIndexes.contains(i)
                        ? c.emerald.withValues(alpha: 0.45)
                        : c.borderButton,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        bullets[i],
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.38,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ObsidianInteractiveButton(
                      label: _savedIndexes.contains(i) ? 'Saved' : 'Save Card',
                      icon: _savedIndexes.contains(i)
                          ? LucideIcons.check
                          : LucideIcons.plus,
                      accentColor:
                          _savedIndexes.contains(i) ? c.emerald : c.accent,
                      isPrimary: !_savedIndexes.contains(i),
                      compact: true,
                      isLoading: _savingIndexes.contains(i),
                      onPressed: _savedIndexes.contains(i)
                          ? null
                          : () => _saveBulletToFlashcard(i, bullets[i]),
                    ),
                  ],
                ),
              ),
              if (i < bullets.length - 1) const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }
}
