import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';

import '../../auth/providers/auth_provider.dart';
import '../../finance/providers/finance_providers.dart';
import '../../finance/theme/finance_theme.dart';
import '../../finance/widgets/finance_ui_primitives.dart';
import '../canvas/paper_pattern_painter.dart';
import '../canvas/saber_color_utils.dart';
import '../canvas/shape_detector.dart';
import '../canvas/study_canvas_history.dart';
import '../canvas/study_canvas_painter.dart';
import '../models/mind_enums.dart';
import '../models/note_item.dart';
import '../models/study_canvas_models.dart';
import '../providers/mind_providers.dart';

/// Saber-inspired multi-page Study Canvas Editor adapted for LifeSolver's
/// Finance/CyberNoir design system.
class StudyCanvasScreen extends ConsumerStatefulWidget {
  const StudyCanvasScreen({super.key, required this.initialNote});

  final NoteItem initialNote;

  @override
  ConsumerState<StudyCanvasScreen> createState() => _StudyCanvasScreenState();
}

class _StudyCanvasScreenState extends ConsumerState<StudyCanvasScreen> {
  late NoteItem _note;
  late StudyDocument _doc;
  late TextEditingController _titleController;
  final TransformationController _transformCtrl = TransformationController();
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

  // Multi-touch / palm rejection tracking
  final Set<int> _activePointers = {};
  int? _drawingPointerId;

  // Study timer stopwatch
  bool _studyTimerRunning = false;
  int _studySeconds = 0;
  Timer? _studyTicker;

  // Save & UI state
  Timer? _autoSaveTimer;
  bool _isDirty = false;
  bool _isSaving = false;
  bool _showToolOptions = false;
  double _currentScale = 1.0;

  @override
  void initState() {
    super.initState();
    _note = widget.initialNote;
    _doc = _note.parseStudyDocument();
    _activePageIndex = _doc.activePageIndex.clamp(0, _doc.pages.length - 1);
    _titleController = TextEditingController(text: _note.title);
    _transformCtrl.addListener(_onTransformChanged);

    // Touch lastOpenedAt on server when signed in
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(authProvider).valueOrNull?.user != null) {
        ref.read(mindNotesProvider.notifier).updateNote(
              _note.id,
              touchLastOpened: true,
              refreshList: false,
            );
      }
    });
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _shapePreviewTimer?.cancel();
    _studyTicker?.cancel();
    _transformCtrl.removeListener(_onTransformChanged);
    _transformCtrl.dispose();
    _titleController.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final s = _transformCtrl.value.getMaxScaleOnAxis();
    if ((s - _currentScale).abs() > 0.02 && mounted) {
      setState(() => _currentScale = s);
    }
  }

  StudyPage get _activePage => _doc.pages[_activePageIndex];

  Color get _activeToolColor => _tool == StudyToolType.highlighter
      ? _highlighterColor
      : _inkColor;

  double get _activeToolSize => switch (_tool) {
        StudyToolType.highlighter => _highlighterSize,
        StudyToolType.eraser => _eraserSize,
        _ => _penSize,
      };

  void _scheduleAutoSave() {
    _isDirty = true;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) _saveNow(silent: true);
    });
  }

  Future<void> _saveNow({bool silent = false}) async {
    if (_isSaving) return;
    _autoSaveTimer?.cancel();
    setState(() => _isSaving = true);
    try {
      _doc.activePageIndex = _activePageIndex;
      final updated = await ref.read(mindNotesProvider.notifier).updateNote(
            _note.id,
            title: _titleController.text.trim().isEmpty
                ? 'Untitled Study Notebook'
                : _titleController.text.trim(),
            noteType: NoteType.studyCanvas,
            canvasData: _doc.toJson(),
            paperPattern: _activePage.paperPattern,
            paperColor:
                '#${_activePage.paperColorValue.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
            refreshList: !silent,
          );
      _note = updated;
      _isDirty = false;
    } catch (_) {
      // Keep dirty flag so retry happens on next edit/exit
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

  // ── Pointer Handling (Drawing, Erasing, Lasso, Shape Snap, Laser) ─────

  bool _shouldHandleDraw(PointerEvent event, bool stylusOnly) {
    if (_tool == StudyToolType.pan) return false;
    if (stylusOnly && event.kind == PointerDeviceKind.touch) return false;
    return true;
  }

  void _onPagePointerDown(
    PointerDownEvent event,
    int pageIndex,
    bool stylusOnly,
  ) {
    _activePointers.add(event.pointer);
    if (_activePointers.length > 1) {
      // Cancel accidental single-finger touch when pinching to zoom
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
      setState(() => _activePageIndex = pageIndex);
    }

    final pos = event.localPosition;
    final pressure = event.pressureMin < event.pressureMax && event.pressure > 0
        ? event.pressure
        : null;

    if (_tool == StudyToolType.textBox) {
      _drawingPointerId = null;
      _promptCreateTextBox(pageIndex, pos);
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
        // Dragging existing selection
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

    // Drawing tools: Fountain, Ballpoint, Pencil, Highlighter, Shape, Laser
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

  void _onPagePointerMove(PointerMoveEvent event, int pageIndex) {
    if (_activePointers.length > 1 || _drawingPointerId != event.pointer) {
      return;
    }

    final pos = event.localPosition;
    final pressure = event.pressureMin < event.pressureMax && event.pressure > 0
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

  void _onPagePointerUpOrCancel(PointerEvent event, int pageIndex) {
    _activePointers.remove(event.pointer);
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

  // ── Text Boxes & Image Annotation ────────────────────────────────────

  Future<void> _promptCreateTextBox(int pageIndex, Offset pos,
      {StudyTextBox? existing}) async {
    final c = FinanceColors.of(context);
    final ctrl = TextEditingController(text: existing?.text ?? '');
    bool isBold = existing?.isBold ?? false;
    double fontSize = existing?.fontSize ?? 16;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => StatefulBuilder(
        builder: (_, setDlgState) => AlertDialog(
          backgroundColor: c.bgPrimary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(
            existing == null ? 'Add Study Text Block' : 'Edit Text Block',
            style: FinanceTypography.display(fontSize: 16, color: c.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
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
                  FilterChip(
                    label: const Text('Bold'),
                    selected: isBold,
                    onSelected: (v) => setDlgState(() => isBold = v),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Slider(
                      value: fontSize,
                      min: 12,
                      max: 28,
                      divisions: 8,
                      label: '${fontSize.round()}pt',
                      onChanged: (v) => setDlgState(() => fontSize = v),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            if (existing != null)
              TextButton(
                onPressed: () {
                  setState(() {
                    _doc.pages[pageIndex].textBoxes
                        .removeWhere((b) => b.id == existing.id);
                  });
                  _history.record(DeleteTextBoxHistory(pageIndex, existing));
                  _scheduleAutoSave();
                  Navigator.of(dlgCtx).pop(false);
                },
                child: Text('Delete', style: TextStyle(color: c.rose)),
              ),
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(false),
              child: Text('Cancel', style: TextStyle(color: c.textSecondary)),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dlgCtx).pop(true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );

    final text = ctrl.text.trim();
    ctrl.dispose();
    if (confirmed != true || text.isEmpty) return;

    setState(() {
      if (existing != null) {
        existing.text = text;
        existing.isBold = isBold;
        existing.fontSize = fontSize;
      } else {
        final box = StudyTextBox(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          x: pos.dx.clamp(24.0, _doc.pages[pageIndex].width - 240),
          y: pos.dy.clamp(24.0, _doc.pages[pageIndex].height - 80),
          width: 320,
          text: text,
          fontSize: fontSize,
          colorValue: _inkColor.toARGB32(),
          isBold: isBold,
        );
        _doc.pages[pageIndex].textBoxes.add(box);
        _history.record(AddTextBoxHistory(pageIndex, box));
      }
    });
    _scheduleAutoSave();
  }

  Future<void> _insertImageToPage() async {
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1400,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      String src;
      try {
        src = await ref.read(mindApiServiceProvider).uploadImage(
              bytes: bytes,
              filename: picked.name.isNotEmpty ? picked.name : 'study_diagram.jpg',
            );
      } catch (_) {
        src = 'data:image/jpeg;base64,${base64Encode(bytes)}';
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
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not insert image: $err')),
      );
    }
  }

  // ── Page Manager & Paper Settings ────────────────────────────────────

  void _showPaperAndPageSheet() {
    final c = FinanceColors.of(context);
    FinanceModalSheet.show(
      context,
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
                      setState(() {
                        _doc.pages.add(
                          StudyPage(
                            id: DateTime.now().microsecondsSinceEpoch.toString(),
                            paperPattern: _activePage.paperPattern,
                            paperColorValue: _activePage.paperColorValue,
                          ),
                        );
                        _activePageIndex = _doc.pages.length - 1;
                      });
                      setSheetState(() {});
                      _scheduleAutoSave();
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
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _doc.pages.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, idx) {
                    final isCurrent = idx == _activePageIndex;
                    return TdPressable(
                      onTap: () {
                        setState(() => _activePageIndex = idx);
                        Navigator.of(sheetCtx).pop();
                      },
                      child: Container(
                        width: 68,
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
                            Text(
                              'Page ${idx + 1}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isCurrent ? c.accent : c.textPrimary,
                              ),
                            ),
                            Text(
                              _doc.pages[idx].paperPattern.label,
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
                              setState(() {
                                _doc.pages.removeAt(_activePageIndex);
                                _activePageIndex = math.max(
                                  0,
                                  math.min(
                                    _activePageIndex,
                                    _doc.pages.length - 1,
                                  ),
                                );
                              });
                              setSheetState(() {});
                              _scheduleAutoSave();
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
                        _exportActivePagePng();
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

  Future<void> _exportActivePagePng() async {
    try {
      final page = _activePage;
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final smartInvert = ref.read(mindSmartInvertProvider) && isDark;
      final c = FinanceColors.of(context);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final size = page.size;

      PaperPatternPainter(
        invert: smartInvert,
        backgroundColor: page.paperColor,
        pattern: page.paperPattern,
      ).paint(canvas, size);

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

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Exported page PNG to ${file.path}')),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export failed: $err')),
      );
    }
  }

  Future<void> _promptCreateFlashcardFromNote() async {
    final c = FinanceColors.of(context);
    final frontCtrl = TextEditingController();
    final backCtrl = TextEditingController();
    final deckCtrl = TextEditingController(
      text: _note.studySubject?.isNotEmpty == true
          ? _note.studySubject!
          : _titleController.text.trim(),
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: c.bgPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Create Active Recall Card',
          style: FinanceTypography.display(fontSize: 16, color: c.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: deckCtrl,
              decoration: const InputDecoration(labelText: 'Deck / Subject'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: frontCtrl,
              autofocus: true,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Question / Cue'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: backCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Answer / Formula'),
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
            child: const Text('Add Card'),
          ),
        ],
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Added flashcard to "$deck" deck')),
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
    final c = financeTheme.extension<FinanceColors>()!;
    final smartInvert = ref.watch(mindSmartInvertProvider) && c.isDark;
    final stylusOnly = ref.watch(mindStylusOnlyProvider);

    return Theme(
      data: financeTheme,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          if (_isDirty) await _saveNow();
          if (context.mounted) Navigator.of(context).pop(_note);
        },
        child: Scaffold(
          backgroundColor: c.canvasBg,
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
                                if (context.mounted) {
                                  Navigator.of(context).pop(_note);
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
                            const SizedBox(width: 6),
                            // Smart Dark Paper Inversion Toggle (Saber signature)
                            if (c.isDark)
                              TdPressable(
                                onTap: () {
                                  ref
                                      .read(mindSmartInvertProvider.notifier)
                                      .state = !ref.read(mindSmartInvertProvider);
                                },
                                child: Tooltip(
                                  message: 'Smart Dark Paper Inversion',
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Icon(
                                      smartInvert
                                          ? LucideIcons.moonStar
                                          : LucideIcons.sun,
                                      size: 17,
                                      color: smartInvert
                                          ? c.accent
                                          : c.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            // Palm / Stylus-Only Toggle
                            TdPressable(
                              onTap: () {
                                ref
                                    .read(mindStylusOnlyProvider.notifier)
                                    .state = !stylusOnly;
                              },
                              child: Tooltip(
                                message: stylusOnly
                                    ? 'Stylus-only draw (finger pans)'
                                    : 'Finger & stylus draw',
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: Icon(
                                    stylusOnly
                                        ? LucideIcons.hand
                                        : LucideIcons.penTool,
                                    size: 17,
                                    color: stylusOnly
                                        ? c.cyan
                                        : c.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                            // Page Manager & Templates
                            TdPressable(
                              onTap: _showPaperAndPageSheet,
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

                    // ── Multi-Page Infinite Zoomable Study Canvas ──────
                    Expanded(
                      child: Stack(
                        children: [
                          InteractiveViewer(
                            transformationController: _transformCtrl,
                            minScale: 0.45,
                            maxScale: 4.0,
                            boundaryMargin: const EdgeInsets.all(140),
                            panEnabled: _tool == StudyToolType.pan ||
                                stylusOnly ||
                                _activePointers.length > 1,
                            scaleEnabled: true,
                            child: SingleChildScrollView(
                              physics: (_tool == StudyToolType.pan ||
                                      stylusOnly ||
                                      _activePointers.length > 1)
                                  ? const BouncingScrollPhysics()
                                  : const NeverScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 150),
                              child: Center(
                                child: Column(
                                  children: [
                                    for (int i = 0; i < _doc.pages.length; i++) ...[
                                      _buildPageWidget(
                                        pageIndex: i,
                                        page: _doc.pages[i],
                                        c: c,
                                        smartInvert: smartInvert,
                                        stylusOnly: stylusOnly,
                                      ),
                                      const SizedBox(height: 18),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),

                          // Zoom indicator + Quick Save/Flashcard HUD
                          Positioned(
                            top: 8,
                            right: 14,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_isSaving || _isDirty)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: FinanceGlassPill(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        _isSaving ? 'Saving...' : 'Unsaved',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: _isSaving
                                              ? c.cyan
                                              : c.amber,
                                        ),
                                      ),
                                    ),
                                  ),
                                if ((_currentScale - 1.0).abs() > 0.05)
                                  TdPressable(
                                    onTap: () {
                                      _transformCtrl.value = Matrix4.identity();
                                    },
                                    child: FinanceGlassPill(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      child: Text(
                                        '${(_currentScale * 100).round()}% · Reset',
                                        style: FinanceTypography.mono(
                                          fontSize: 10.5,
                                          color: c.textPrimary,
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
                  ],
                ),

                // ── Lasso Selection Action Bar ─────────────────────────
                if (_selectedStrokeIds.isNotEmpty)
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 84,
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
                                tooltip: 'Duplicate',
                                icon: Icon(LucideIcons.copy, size: 16, color: c.cyan),
                                onPressed: _duplicateSelection,
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Delete selection',
                                icon: Icon(LucideIcons.trash2, size: 16, color: c.rose),
                                onPressed: _deleteSelection,
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'Clear',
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
                    left: 14,
                    right: 14,
                    bottom: 74,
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
                              _tool != StudyToolType.pan)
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

                // ── Bottom Saber Floating Studio Toolbar ───────────────
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 10,
                  child: FinanceGlassPill(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _toolIconBtn(
                            c: c,
                            icon: LucideIcons.undo2,
                            tooltip: 'Undo',
                            enabled: _history.canUndo,
                            onTap: _undo,
                          ),
                          _toolIconBtn(
                            c: c,
                            icon: LucideIcons.redo2,
                            tooltip: 'Redo',
                            enabled: _history.canRedo,
                            onTap: _redo,
                          ),
                          const SizedBox(width: 4),
                          Container(width: 1, height: 22, color: c.separator),
                          const SizedBox(width: 4),
                          for (final t in StudyToolType.values)
                            _buildToolChip(t, c, smartInvert),
                          const SizedBox(width: 4),
                          Container(width: 1, height: 22, color: c.separator),
                          const SizedBox(width: 4),
                          _toolIconBtn(
                            c: c,
                            icon: LucideIcons.imagePlus,
                            tooltip: 'Insert Diagram / Image',
                            onTap: _insertImageToPage,
                          ),
                          _toolIconBtn(
                            c: c,
                            icon: LucideIcons.sparkles,
                            tooltip: 'Add Flashcard from Note',
                            onTap: _promptCreateFlashcardFromNote,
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
      ),
    );
  }

  Widget _buildPageWidget({
    required int pageIndex,
    required StudyPage page,
    required FinanceColors c,
    required bool smartInvert,
    required bool stylusOnly,
  }) {
    final screenW = MediaQuery.sizeOf(context).width - 32;
    final displayW = math.min(screenW, 760.0);
    final scaleFactor = displayW / page.width;
    final displayH = page.height * scaleFactor;
    final isCurrent = pageIndex == _activePageIndex;

    return Container(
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
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: page.width,
            height: page.height,
            child: Listener(
              onPointerDown: (e) => _onPagePointerDown(e, pageIndex, stylusOnly),
              onPointerMove: (e) => _onPagePointerMove(e, pageIndex),
              onPointerUp: (e) => _onPagePointerUpOrCancel(e, pageIndex),
              onPointerCancel: (e) => _onPagePointerUpOrCancel(e, pageIndex),
              child: Stack(
                children: [
                  // 1. Paper Background & Study Pattern
                  Positioned.fill(
                    child: CustomPaint(
                      painter: PaperPatternPainter(
                        invert: smartInvert,
                        backgroundColor: page.paperColor,
                        pattern: page.paperPattern,
                      ),
                    ),
                  ),

                  // 2. Embedded Images (diagrams / slides to annotate over)
                  for (final img in page.images)
                    Positioned(
                      left: img.x,
                      top: img.y,
                      width: img.width,
                      height: img.height,
                      child: GestureDetector(
                        onPanUpdate: _tool == StudyToolType.lasso ||
                                _tool == StudyToolType.pan
                            ? (d) {
                                setState(() {
                                  img.x += d.delta.dx;
                                  img.y += d.delta.dy;
                                });
                                _scheduleAutoSave();
                              }
                            : null,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: _buildStudyImage(img.urlOrBase64, smartInvert),
                        ),
                      ),
                    ),

                  // 3. Saber Vector Ink + Composited Highlighter + Shapes + Laser + Lasso
                  Positioned.fill(
                    child: CustomPaint(
                      painter: StudyCanvasPainter(
                        invert: smartInvert,
                        strokes: page.strokes,
                        laserStrokes: _laserStrokes,
                        currentStroke:
                            pageIndex == _activePageIndex ? _currentStroke : null,
                        detectedShapePreview: pageIndex == _activePageIndex
                            ? _detectedShapePreview
                            : null,
                        lassoPath:
                            pageIndex == _lassoPageIndex ? _lassoPath : null,
                        selectedStrokeIds: pageIndex == _lassoPageIndex
                            ? _selectedStrokeIds
                            : const {},
                        accentColor: c.accent,
                        pageIndex: pageIndex,
                        totalPages: _doc.pages.length,
                      ),
                    ),
                  ),

                  // 4. Movable Study Text Blocks
                  for (final box in page.textBoxes)
                    Positioned(
                      left: box.x,
                      top: box.y,
                      width: box.width,
                      child: GestureDetector(
                        onTap: () => _promptCreateTextBox(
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
                            color: (smartInvert ? Colors.white : Colors.black)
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
                              fontWeight:
                                  box.isBold ? FontWeight.w700 : FontWeight.w500,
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
        ),
      ),
    );
  }

  Widget _buildStudyImage(String src, bool smartInvert) {
    Widget imgWidget;
    if (src.startsWith('data:image/')) {
      final idx = src.indexOf('base64,');
      final bytes = base64Decode(idx >= 0 ? src.substring(idx + 7) : src);
      imgWidget = Image.memory(bytes, fit: BoxFit.contain);
    } else {
      imgWidget = Image.network(src, fit: BoxFit.contain);
    }

    if (!smartInvert) return imgWidget;
    // Saber-inspired gentle inversion filter for white-background textbook diagrams
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        -1, 0, 0, 0, 255,
        0, -1, 0, 0, 255,
        0, 0, -1, 0, 255,
        0, 0, 0, 1, 0,
      ]),
      child: imgWidget,
    );
  }

  Widget _buildToolChip(
    StudyToolType t,
    FinanceColors c,
    bool smartInvert,
  ) {
    final isSelected = _tool == t;
    final dotColor = t == StudyToolType.highlighter
        ? _highlighterColor.withSaberInversion(smartInvert)
        : (t == StudyToolType.eraser ||
                t == StudyToolType.lasso ||
                t == StudyToolType.pan ||
                t == StudyToolType.textBox ||
                t == StudyToolType.laserPointer
            ? null
            : _inkColor.withSaberInversion(smartInvert));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: TdPressable(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            if (_tool == t &&
                t != StudyToolType.pan &&
                t != StudyToolType.textBox) {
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
        child: Tooltip(
          message: t.label,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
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
    );
  }

  Widget _toolIconBtn({
    required FinanceColors c,
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool enabled = true,
  }) {
    return TdPressable(
      onTap: enabled ? onTap : null,
      child: Tooltip(
        message: tooltip,
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Icon(
            icon,
            size: 17,
            color: enabled ? c.textPrimary : c.textTertiary.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }
}
