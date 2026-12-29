import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:path_provider/path_provider.dart';

import 'mind_tool_icons.dart';

class _ScratchStroke {
  _ScratchStroke({
    required this.points,
    required this.colorValue,
    required this.size,
    this.isEraser = false,
  });

  final List<Offset> points;
  final int colorValue;
  final double size;
  final bool isEraser;

  Map<String, dynamic> toJson() => {
        'points': points.map((p) => [p.dx, p.dy]).toList(),
        'colorValue': colorValue,
        'size': size,
        'isEraser': isEraser,
      };

  static _ScratchStroke fromJson(Map<String, dynamic> json) => _ScratchStroke(
        points: ((json['points'] as List?) ?? const [])
            .map((e) => Offset((e[0] as num).toDouble(), (e[1] as num).toDouble()))
            .toList(),
        colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF0F172A,
        size: (json['size'] as num?)?.toDouble() ?? 3.0,
        isEraser: json['isEraser'] == true,
      );
}

class _ScratchText {
  _ScratchText({
    required this.id,
    required this.x,
    required this.y,
    required this.text,
    required this.colorValue,
  });

  final String id;
  final double x;
  final double y;
  final String text;
  final int colorValue;

  Map<String, dynamic> toJson() => {
        'id': id,
        'x': x,
        'y': y,
        'text': text,
        'colorValue': colorValue,
      };

  static _ScratchText fromJson(Map<String, dynamic> json) => _ScratchText(
        id: json['id']?.toString() ?? '',
        x: (json['x'] as num?)?.toDouble() ?? 16,
        y: (json['y'] as num?)?.toDouble() ?? 16,
        text: json['text']?.toString() ?? '',
        colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF0F172A,
      );
}

/// Floating White Canvas (Math / Rough Work Scratchpad) for Android & Tablet.
/// Features a freely draggable glassmorphic window AND independently draggable
/// glassmorphic toolbar, freehand pen, eraser, text notes, grid/dots/plain paper,
/// undo/clear, and local persistent save per note + page.
class FloatingCanvasOverlay extends StatefulWidget {
  const FloatingCanvasOverlay({
    super.key,
    required this.storageKey,
    required this.title,
    required this.onClose,
  });

  final String storageKey;
  final String title;
  final VoidCallback onClose;

  @override
  State<FloatingCanvasOverlay> createState() => _FloatingCanvasOverlayState();
}

class _FloatingCanvasOverlayState extends State<FloatingCanvasOverlay> {
  static const _penColorsLight = <int>[
    0xFF0F172A,
    0xFF2563EB,
    0xFFDC2626,
    0xFF059669,
    0xFF7C3AED,
  ];

  static const _penColorsDark = <int>[
    0xFFF8FAFC,
    0xFF60A5FA,
    0xFFFB7185,
    0xFF34D399,
    0xFFA78BFA,
  ];

  static const _canvasBgOptions = <({String label, int color})>[
    (label: 'White', color: 0xFFFFFFFF),
    (label: 'Black', color: 0xFF0D0F15),
    (label: 'Grey', color: 0xFF2B303A),
    (label: 'Cream', color: 0xFFFFF9EC),
  ];

  static Offset? _lastWinPos;
  static Size? _lastWinSize;
  static Offset? _lastToolbarPos;
  static bool _layoutLoadedFromDisk = false;

  Offset _winPos = _lastWinPos ?? const Offset(20, 96);
  Size? _winSize = _lastWinSize;
  Offset _toolbarPos = _lastToolbarPos ?? const Offset(12, 12);
  bool _userMovedWin = false;
  bool _userResizedWin = false;
  bool _userMovedToolbar = false;
  Offset _panOffset = Offset.zero;
  bool _limitX = false;
  bool _limitY = false;
  String _tool = 'pen'; // 'pen' | 'eraser' | 'text' | 'pan'
  String _paper = 'grid'; // 'grid' | 'dots' | 'plain'
  int _bgColorValue = 0xFFFFFFFF;
  int _colorValue = 0xFF0F172A;
  double _strokeSize = 3.2;
  double _boardZoom = 1.0;

  bool get _isDarkBg => Color(_bgColorValue).computeLuminance() < 0.25;
  List<int> get _penColors => _isDarkBg ? _penColorsDark : _penColorsLight;

  List<_ScratchStroke> _strokes = [];
  List<_ScratchText> _texts = [];
  _ScratchStroke? _activeStroke;
  String? _savedBadge;

  @override
  void initState() {
    super.initState();
    if (_lastWinPos != null) _winPos = _lastWinPos!;
    if (_lastWinSize != null) _winSize = _lastWinSize;
    if (_lastToolbarPos != null) _toolbarPos = _lastToolbarPos!;
    if (!_layoutLoadedFromDisk) {
      _loadLayout();
    }
    _load();
  }

  @override
  void didUpdateWidget(covariant FloatingCanvasOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storageKey != widget.storageKey) {
      _load();
    }
  }

  Future<File> _layoutFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/ls_float_canvas_layout.json');
  }

  Future<void> _loadLayout() async {
    _layoutLoadedFromDisk = true;
    try {
      final f = await _layoutFile();
      if (!await f.exists()) return;
      final raw = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final wx = (raw['winX'] as num?)?.toDouble();
      final wy = (raw['winY'] as num?)?.toDouble();
      final ww = (raw['winW'] as num?)?.toDouble();
      final wh = (raw['winH'] as num?)?.toDouble();
      final tx = (raw['tbX'] as num?)?.toDouble();
      final ty = (raw['tbY'] as num?)?.toDouble();
      if (!mounted) return;
      setState(() {
        if (!_userMovedWin && wx != null && wy != null && wx.isFinite && wy.isFinite) {
          final loadedPos = Offset(wx, wy);
          _winPos = loadedPos;
          _lastWinPos = loadedPos;
        }
        if (!_userResizedWin &&
            ww != null &&
            wh != null &&
            ww.isFinite &&
            wh.isFinite &&
            ww >= 220 &&
            wh >= 200) {
          final loadedSize = Size(ww, wh);
          _winSize = loadedSize;
          _lastWinSize = loadedSize;
        }
        if (!_userMovedToolbar && tx != null && ty != null && tx.isFinite && ty.isFinite) {
          final loadedTb = Offset(tx, ty);
          _toolbarPos = loadedTb;
          _lastToolbarPos = loadedTb;
        }
      });
    } catch (_) {
      // ignore corrupt layout cache
    }
  }

  Future<void> _saveLayout() async {
    try {
      final f = await _layoutFile();
      await f.writeAsString(jsonEncode({
        'winX': _winPos.dx,
        'winY': _winPos.dy,
        if (_winSize != null) 'winW': _winSize!.width,
        if (_winSize != null) 'winH': _winSize!.height,
        'tbX': _toolbarPos.dx,
        'tbY': _toolbarPos.dy,
      }));
    } catch (_) {
      // ignore
    }
  }

  Offset _clampWinPos(Offset pos, double parentW, double parentH, double w, double h) {
    final maxX = (parentW - w - 8).clamp(8.0, double.infinity);
    final maxY = (parentH - h - 8).clamp(8.0, double.infinity);
    return Offset(
      pos.dx.clamp(8.0, maxX),
      pos.dy.clamp(8.0, maxY),
    );
  }

  Offset _clampToolbarPos(Offset pos, double viewW, double viewH) {
    final maxX = (viewW - 120).clamp(4.0, double.infinity);
    final maxY = (viewH - 44).clamp(4.0, double.infinity);
    return Offset(
      pos.dx.clamp(4.0, maxX),
      pos.dy.clamp(4.0, maxY),
    );
  }

  Future<File> _file() async {
    final dir = await getApplicationDocumentsDirectory();
    final safe = widget.storageKey.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File('${dir.path}/ls_float_canvas_$safe.json');
  }

  Future<void> _load() async {
    try {
      final f = await _file();
      if (!await f.exists()) {
        if (mounted) {
          setState(() {
            _strokes = [];
            _texts = [];
          });
        }
        return;
      }
      final raw = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _strokes = ((raw['strokes'] as List?) ?? const [])
            .map((e) => _ScratchStroke.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _texts = ((raw['texts'] as List?) ?? const [])
            .map((e) => _ScratchText.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _paper = raw['paper']?.toString() ?? 'grid';
        final savedBg = (raw['bgColor'] as num?)?.toInt();
        if (savedBg != null) {
          _bgColorValue = savedBg;
          if (_isDarkBg && _colorValue == 0xFF0F172A) {
            _colorValue = 0xFFF8FAFC;
          }
        }
      });
    } catch (_) {
      // ignore corrupt cache
    }
  }

  Future<void> _save() async {
    try {
      final f = await _file();
      await f.writeAsString(jsonEncode({
        'strokes': _strokes.map((s) => s.toJson()).toList(),
        'texts': _texts.map((t) => t.toJson()).toList(),
        'paper': _paper,
        'bgColor': _bgColorValue,
        'savedAt': DateTime.now().toIso8601String(),
      }));
      HapticFeedback.lightImpact();
      if (!mounted) return;
      setState(() => _savedBadge = 'Saved');
      Future.delayed(const Duration(milliseconds: 1400), () {
        if (mounted) setState(() => _savedBadge = null);
      });
    } catch (_) {
      // ignore
    }
  }

  Future<void> _addTextAt(Offset pos) async {
    final ctrl = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Rough Note'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Formula or quick text...'),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(ctrl.text), child: const Text('Add')),
        ],
      ),
    );
    if (text != null && text.trim().isNotEmpty && mounted) {
      setState(() {
        _texts = [
          ..._texts,
          _ScratchText(
            id: 't_${DateTime.now().millisecondsSinceEpoch}',
            x: pos.dx,
            y: pos.dy,
            text: text.trim(),
            colorValue: _colorValue,
          ),
        ];
      });
    }
  }

  Offset _toScene(Offset local) {
    return (local - _panOffset) / _boardZoom;
  }

  Offset _clampScenePoint(Offset scene, double viewW, double viewH) {
    return Offset(
      _limitX ? scene.dx.clamp(0.0, viewW) : scene.dx,
      _limitY ? scene.dy.clamp(0.0, viewH) : scene.dy,
    );
  }

  void _setCanvasBg(int nextBg) {
    final wasDark = _isDarkBg;
    final willBeDark = Color(nextBg).computeLuminance() < 0.25;
    setState(() {
      _bgColorValue = nextBg;
      if (wasDark != willBeDark) {
        if (willBeDark && Color(_colorValue).computeLuminance() < 0.22) {
          _colorValue = 0xFFF8FAFC;
        } else if (!willBeDark && Color(_colorValue).computeLuminance() > 0.78) {
          _colorValue = 0xFF0F172A;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: LayoutBuilder(
        builder: (parentCtx, parentBox) {
          final parentW = parentBox.maxWidth.isFinite
              ? parentBox.maxWidth
              : MediaQuery.sizeOf(context).width;
          final parentH = parentBox.maxHeight.isFinite
              ? parentBox.maxHeight
              : MediaQuery.sizeOf(context).height;
          final defaultW = (parentW - 32).clamp(280.0, 480.0);
          final defaultH = (parentH * 0.56).clamp(320.0, 540.0);
          final maxW = (parentW - 16).clamp(240.0, double.infinity);
          final maxH = (parentH - 24).clamp(220.0, double.infinity);
          final width = (_winSize?.width ?? defaultW).clamp(220.0, maxW);
          final height = (_winSize?.height ?? defaultH).clamp(200.0, maxH);
          final clampedWin = _clampWinPos(_winPos, parentW, parentH, width, height);
          final isDarkCanvas = _isDarkBg;
          final bgColor = Color(_bgColorValue);

          return Stack(
            children: [
              Positioned(
                left: clampedWin.dx,
                top: clampedWin.dy,
                width: width,
                height: height,
                child: Stack(
                  children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xCC0F172A),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
                    boxShadow: const [
                      BoxShadow(color: Color(0x70000000), blurRadius: 36, offset: Offset(0, 16)),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Draggable Glassmorphic Header
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanUpdate: (d) => setState(() {
                          _userMovedWin = true;
                          final next = _clampWinPos(
                            _winPos + d.delta,
                            parentW,
                            parentH,
                            width,
                            height,
                          );
                          _winPos = next;
                          _lastWinPos = next;
                        }),
                        onPanEnd: (_) => _saveLayout(),
                        onPanCancel: _saveLayout,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            border: Border(
                              bottom: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(LucideIcons.gripHorizontal, size: 15, color: Colors.white.withValues(alpha: 0.65)),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  widget.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              Tooltip(
                                message: _limitX
                                    ? 'Horizontal scroll locked (tap for X:∞)'
                                    : 'Infinite horizontal pan (tap to lock X)',
                                child: _HeaderChip(
                                  label: _limitX ? 'X:Fix' : 'X:∞',
                                  accent: _limitX,
                                  onTap: () => setState(() => _limitX = !_limitX),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Tooltip(
                                message: _limitY
                                    ? 'Vertical scroll locked (tap for Y:∞)'
                                    : 'Infinite vertical pan (tap to lock Y)',
                                child: _HeaderChip(
                                  label: _limitY ? 'Y:Fix' : 'Y:∞',
                                  accent: _limitY,
                                  onTap: () => setState(() => _limitY = !_limitY),
                                ),
                              ),
                              const SizedBox(width: 4),
                              _HeaderChip(
                                label: _paper.toUpperCase(),
                                onTap: () => setState(() {
                                  _paper = _paper == 'grid'
                                      ? 'dots'
                                      : _paper == 'dots'
                                          ? 'plain'
                                          : 'grid';
                                }),
                              ),
                              const SizedBox(width: 4),
                              _HeaderChip(
                                label: _savedBadge ?? 'Save',
                                accent: true,
                                onTap: _save,
                              ),
                              const SizedBox(width: 4),
                              InkWell(
                                onTap: widget.onClose,
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(LucideIcons.x, size: 15, color: Colors.white.withValues(alpha: 0.85)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Infinite/Bounded Drawing Canvas + Unified Pan & Zoom + Draggable Toolbar
                      Expanded(
                        child: ClipRect(
                          child: LayoutBuilder(
                            builder: (ctx, box) {
                              final viewW = box.maxWidth;
                              final viewH = box.maxHeight;
                              return Stack(
                                children: [
                                  Positioned.fill(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTapUp: _tool == 'text'
                                          ? (d) => _addTextAt(_clampScenePoint(_toScene(d.localPosition), viewW, viewH))
                                          : null,
                                      onPanStart: _tool == 'text'
                                          ? null
                                          : (d) {
                                              if (_tool == 'pan') return;
                                              final pt = _clampScenePoint(_toScene(d.localPosition), viewW, viewH);
                                              setState(() {
                                                _activeStroke = _ScratchStroke(
                                                  points: [pt],
                                                  colorValue: _colorValue,
                                                  size: (_tool == 'eraser'
                                                          ? (_strokeSize * 4.5).clamp(14, 34)
                                                          : _strokeSize) /
                                                      _boardZoom,
                                                  isEraser: _tool == 'eraser',
                                                );
                                              });
                                            },
                                      onPanUpdate: _tool == 'text'
                                          ? null
                                          : (d) {
                                              if (_tool == 'pan') {
                                                setState(() {
                                                  _panOffset = Offset(
                                                    _limitX ? 0.0 : _panOffset.dx + d.delta.dx,
                                                    _limitY ? 0.0 : _panOffset.dy + d.delta.dy,
                                                  );
                                                });
                                                return;
                                              }
                                              if (_activeStroke == null) return;
                                              final pt = _clampScenePoint(_toScene(d.localPosition), viewW, viewH);
                                              setState(() {
                                                _activeStroke!.points.add(pt);
                                              });
                                            },
                                      onPanEnd: _tool == 'text' || _tool == 'pan'
                                          ? null
                                          : (_) {
                                              if (_activeStroke == null) return;
                                              setState(() {
                                                _strokes = [..._strokes, _activeStroke!];
                                                _activeStroke = null;
                                              });
                                            },
                                      child: ColoredBox(
                                        color: bgColor,
                                        child: Transform(
                                          transform: Matrix4.identity()
                                            ..translateByDouble(_panOffset.dx, _panOffset.dy, 0.0, 1.0)
                                            ..scaleByDouble(_boardZoom, _boardZoom, 1.0, 1.0),
                                          child: Stack(
                                            clipBehavior: Clip.none,
                                            children: [
                                              Positioned.fill(
                                                child: CustomPaint(
                                                  painter: _ScratchCanvasPainter(
                                                    strokes: _strokes,
                                                    activeStroke: _activeStroke,
                                                    paper: _paper,
                                                    bgColor: bgColor,
                                                    panOffset: _panOffset,
                                                    zoom: _boardZoom,
                                                  ),
                                                ),
                                              ),
                                              // Placed Text Items move & zoom WITH the canvas content
                                              for (final t in _texts)
                                                Positioned(
                                                  left: t.x,
                                                  top: t.y,
                                                  child: IgnorePointer(
                                                    child: Text(
                                                      t.text,
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight: FontWeight.w600,
                                                        color: isDarkCanvas &&
                                                                Color(t.colorValue).computeLuminance() < 0.18
                                                            ? const Color(0xFFF8FAFC)
                                                            : (!isDarkCanvas &&
                                                                    Color(t.colorValue).computeLuminance() > 0.85
                                                                ? const Color(0xFF0F172A)
                                                                : Color(t.colorValue)),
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

                                  // Corner Zoom Pill directly on the board
                                  Positioned(
                                    right: 18,
                                    bottom: 18,
                                    child: CornerZoomPill(
                                      zoom: _boardZoom,
                                      min: 0.4,
                                      max: 4.0,
                                      step: 0.25,
                                      dark: isDarkCanvas,
                                      onChanged: (z) => setState(() => _boardZoom = z),
                                      onReset: () => setState(() {
                                        _boardZoom = 1.0;
                                        _panOffset = Offset.zero;
                                      }),
                                    ),
                                  ),

                                  // Independently Draggable Glassmorphic Toolbar
                                  Builder(
                                    builder: (_) {
                                      final clampedTb = _clampToolbarPos(_toolbarPos, viewW, viewH);
                                      return Positioned(
                                        left: clampedTb.dx,
                                        top: clampedTb.dy,
                                        child: ConstrainedBox(
                                          constraints: BoxConstraints(maxWidth: (viewW - 12).clamp(180.0, double.infinity)),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(18),
                                            child: BackdropFilter(
                                              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                                                decoration: BoxDecoration(
                                                  color: Colors.white.withValues(alpha: 0.88),
                                                  borderRadius: BorderRadius.circular(18),
                                                  border: Border.all(color: const Color(0x220F172A)),
                                                  boxShadow: const [
                                                    BoxShadow(color: Color(0x260F172A), blurRadius: 16, offset: Offset(0, 6)),
                                                  ],
                                                ),
                                                child: SingleChildScrollView(
                                                  scrollDirection: Axis.horizontal,
                                                  child: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      GestureDetector(
                                                        behavior: HitTestBehavior.opaque,
                                                        onPanUpdate: (d) => setState(() {
                                                          _userMovedToolbar = true;
                                                          final next = _clampToolbarPos(
                                                            _toolbarPos + d.delta,
                                                            viewW,
                                                            viewH,
                                                          );
                                                          _toolbarPos = next;
                                                          _lastToolbarPos = next;
                                                        }),
                                                        onPanEnd: (_) => _saveLayout(),
                                                        onPanCancel: _saveLayout,
                                                        child: const Padding(
                                                          padding: EdgeInsets.only(right: 4),
                                                          child: Icon(LucideIcons.gripVertical, size: 14, color: Color(0xFF64748B)),
                                                        ),
                                                      ),
                                                  _ToolBtn(
                                                    icon: LucideIcons.hand,
                                                    active: _tool == 'pan',
                                                    onTap: () => setState(() => _tool = 'pan'),
                                                  ),
                                                  _ToolBtn(
                                                    icon: LucideIcons.penTool,
                                                    active: _tool == 'pen',
                                                    onTap: () => setState(() => _tool = 'pen'),
                                                  ),
                                                  _ToolBtn(
                                                    icon: LucideIcons.eraser,
                                                    active: _tool == 'eraser',
                                                    onTap: () => setState(() => _tool = 'eraser'),
                                                  ),
                                                  _ToolBtn(
                                                    icon: LucideIcons.type,
                                                    active: _tool == 'text',
                                                    onTap: () => setState(() => _tool = 'text'),
                                                  ),
                                                  Container(width: 1, height: 18, color: const Color(0x220F172A), margin: const EdgeInsets.symmetric(horizontal: 4)),
                                                  for (final col in _penColors)
                                                    GestureDetector(
                                                      onTap: () => setState(() {
                                                        _colorValue = col;
                                                        if (_tool == 'eraser' || _tool == 'pan') _tool = 'pen';
                                                      }),
                                                      child: Container(
                                                        width: 16,
                                                        height: 16,
                                                        margin: const EdgeInsets.symmetric(horizontal: 2),
                                                        decoration: BoxDecoration(
                                                          color: Color(col),
                                                          shape: BoxShape.circle,
                                                          border: Border.all(
                                                            color: _colorValue == col
                                                                ? const Color(0xFF2563EB)
                                                                : const Color(0x440F172A),
                                                            width: _colorValue == col ? 2 : 0.8,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  Container(width: 1, height: 18, color: const Color(0x220F172A), margin: const EdgeInsets.symmetric(horizontal: 4)),
                                                  const Icon(LucideIcons.palette, size: 12, color: Color(0xFF64748B)),
                                                  const SizedBox(width: 3),
                                                  for (final bg in _canvasBgOptions)
                                                    Tooltip(
                                                      message: 'Canvas: ${bg.label}',
                                                      child: GestureDetector(
                                                        onTap: () => _setCanvasBg(bg.color),
                                                        child: Container(
                                                          width: 16,
                                                          height: 16,
                                                          margin: const EdgeInsets.symmetric(horizontal: 2),
                                                          decoration: BoxDecoration(
                                                            color: Color(bg.color),
                                                            borderRadius: BorderRadius.circular(5),
                                                            border: Border.all(
                                                              color: _bgColorValue == bg.color
                                                                  ? const Color(0xFF06B6D4)
                                                                  : const Color(0x550F172A),
                                                              width: _bgColorValue == bg.color ? 2 : 1,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  Container(width: 1, height: 18, color: const Color(0x220F172A), margin: const EdgeInsets.symmetric(horizontal: 4)),
                                                  _ToolBtn(
                                                    icon: LucideIcons.minus,
                                                    active: false,
                                                    onTap: () => setState(() {
                                                      _strokeSize = (_strokeSize - 0.8).clamp(1.2, 10.0);
                                                    }),
                                                  ),
                                                  Text(
                                                    _strokeSize.round().toString(),
                                                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                                  ),
                                                  _ToolBtn(
                                                    icon: LucideIcons.plus,
                                                    active: false,
                                                    onTap: () => setState(() {
                                                      _strokeSize = (_strokeSize + 0.8).clamp(1.2, 10.0);
                                                    }),
                                                  ),
                                                  Container(width: 1, height: 18, color: const Color(0x220F172A), margin: const EdgeInsets.symmetric(horizontal: 4)),
                                                  _ToolBtn(
                                                    icon: LucideIcons.undo2,
                                                    active: false,
                                                    onTap: () {
                                                      if (_strokes.isNotEmpty) {
                                                        setState(() => _strokes = _strokes.sublist(0, _strokes.length - 1));
                                                      }
                                                    },
                                                  ),
                                                  _ToolBtn(
                                                    icon: LucideIcons.trash2,
                                                    active: false,
                                                    danger: true,
                                                    onTap: () => setState(() {
                                                      _strokes = [];
                                                      _texts = [];
                                                      _panOffset = Offset.zero;
                                                    }),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                    },
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Right-edge resize handle (X axis)
          Positioned(
            right: 0,
            top: 48,
            bottom: 24,
            width: 10,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) => setState(() {
                _userResizedWin = true;
                final next = Size(
                  (width + d.delta.dx).clamp(220.0, maxW),
                  height,
                );
                _winSize = next;
                _lastWinSize = next;
              }),
              onPanEnd: (_) => _saveLayout(),
              onPanCancel: _saveLayout,
            ),
          ),
          // Bottom-edge resize handle (Y axis)
          Positioned(
            left: 24,
            right: 24,
            bottom: 0,
            height: 10,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) => setState(() {
                _userResizedWin = true;
                final next = Size(
                  width,
                  (height + d.delta.dy).clamp(200.0, maxH),
                );
                _winSize = next;
                _lastWinSize = next;
              }),
              onPanEnd: (_) => _saveLayout(),
              onPanCancel: _saveLayout,
            ),
          ),
          // Bottom-right corner resize grip (X & Y axes)
          Positioned(
            right: 0,
            bottom: 0,
            width: 28,
            height: 28,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) => setState(() {
                _userResizedWin = true;
                final next = Size(
                  (width + d.delta.dx).clamp(220.0, maxW),
                  (height + d.delta.dy).clamp(200.0, maxH),
                );
                _winSize = next;
                _lastWinSize = next;
              }),
              onPanEnd: (_) => _saveLayout(),
              onPanCancel: _saveLayout,
              child: const Align(
                alignment: Alignment.bottomRight,
                child: Padding(
                  padding: EdgeInsets.all(6),
                  child: Icon(
                    LucideIcons.moveDiagonal2,
                    size: 13,
                    color: Color(0xCC64748B),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
            ],
          );
        },
      ),
    );
  }
}

class _HeaderChip extends StatelessWidget {
  const _HeaderChip({required this.label, required this.onTap, this.accent = false});
  final String label;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: accent ? const Color(0xFF22D3EE) : Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: accent ? const Color(0xFF0F172A) : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _ToolBtn extends StatelessWidget {
  const _ToolBtn({required this.icon, required this.active, required this.onTap, this.danger = false});
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF0F172A) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          icon,
          size: 14,
          color: danger
              ? const Color(0xFFDC2626)
              : active
                  ? Colors.white
                  : const Color(0xFF1E293B),
        ),
      ),
    );
  }
}

class _ScratchCanvasPainter extends CustomPainter {
  _ScratchCanvasPainter({
    required this.strokes,
    required this.activeStroke,
    required this.paper,
    this.bgColor = Colors.white,
    this.panOffset = Offset.zero,
    this.zoom = 1.0,
  });
  final List<_ScratchStroke> strokes;
  final _ScratchStroke? activeStroke;
  final String paper;
  final Color bgColor;
  final Offset panOffset;
  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final startX = (-panOffset.dx / zoom) - 200;
    final startY = (-panOffset.dy / zoom) - 200;
    final endX = startX + (size.width / zoom) + 400;
    final endY = startY + (size.height / zoom) + 400;
    final visible = Rect.fromLTRB(startX, startY, endX, endY);
    final isDark = bgColor.computeLuminance() < 0.25;
    canvas.drawRect(visible, Paint()..color = bgColor);

    if (paper == 'grid') {
      final p = Paint()
        ..color = isDark ? const Color(0x26FFFFFF) : const Color(0x140F172A)
        ..strokeWidth = 1 / zoom;
      final firstX = (startX / 20).floor() * 20.0;
      final firstY = (startY / 20).floor() * 20.0;
      for (double x = firstX; x <= endX; x += 20) {
        canvas.drawLine(Offset(x, startY), Offset(x, endY), p);
      }
      for (double y = firstY; y <= endY; y += 20) {
        canvas.drawLine(Offset(startX, y), Offset(endX, y), p);
      }
    } else if (paper == 'dots') {
      final p = Paint()
        ..color = isDark ? const Color(0x38FFFFFF) : const Color(0x280F172A);
      final firstX = (startX / 18).floor() * 18.0;
      final firstY = (startY / 18).floor() * 18.0;
      for (double x = firstX; x <= endX; x += 18) {
        for (double y = firstY; y <= endY; y += 18) {
          canvas.drawCircle(Offset(x, y), 1.2, p);
        }
      }
    }

    canvas.saveLayer(visible, Paint());
    final all = activeStroke != null ? [...strokes, activeStroke!] : strokes;
    for (final s in all) {
      if (s.points.isEmpty) continue;
      final strokeColor = Color(s.colorValue);
      final resolvedColor = s.isEraser
          ? Colors.transparent
          : (isDark && strokeColor.computeLuminance() < 0.16
              ? const Color(0xFFF8FAFC)
              : (!isDark && strokeColor.computeLuminance() > 0.85
                  ? const Color(0xFF0F172A)
                  : strokeColor));
      final paint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = s.size
        ..style = PaintingStyle.stroke
        ..blendMode = s.isEraser ? BlendMode.clear : BlendMode.srcOver
        ..color = resolvedColor;
      final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
      for (int i = 1; i < s.points.length; i++) {
        path.lineTo(s.points[i].dx, s.points[i].dy);
      }
      if (s.points.length == 1) {
        path.lineTo(s.points.first.dx + 0.1, s.points.first.dy + 0.1);
      }
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScratchCanvasPainter old) => true;
}
