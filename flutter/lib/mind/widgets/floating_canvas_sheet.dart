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
  static const _penColors = <int>[
    0xFF0F172A,
    0xFF2563EB,
    0xFFDC2626,
    0xFF059669,
    0xFF7C3AED,
  ];

  Offset _winPos = const Offset(20, 96);
  Offset _toolbarPos = const Offset(12, 12);
  String _tool = 'pen'; // 'pen' | 'eraser' | 'text'
  String _paper = 'grid'; // 'grid' | 'dots' | 'plain'
  int _colorValue = _penColors.first;
  double _strokeSize = 3.2;
  double _boardZoom = 1.0;

  List<_ScratchStroke> _strokes = [];
  List<_ScratchText> _texts = [];
  _ScratchStroke? _activeStroke;
  String? _savedBadge;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant FloatingCanvasOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storageKey != widget.storageKey) {
      _load();
    }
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

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final width = (screen.width - 32).clamp(280.0, 440.0);
    final height = (screen.height * 0.56).clamp(320.0, 480.0);
    final clampedWin = Offset(
      _winPos.dx.clamp(8.0, (screen.width - width - 8).clamp(8.0, double.infinity)),
      _winPos.dy.clamp(48.0, (screen.height - height - 16).clamp(48.0, double.infinity)),
    );

    return Positioned(
      left: clampedWin.dx,
      top: clampedWin.dy,
      width: width,
      height: height,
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
                  onPanUpdate: (d) => setState(() => _winPos += d.delta),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      border: Border(
                        bottom: BorderSide(color: Colors.white.withValues(alpha: 0.14)),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.gripHorizontal, size: 15, color: Colors.white.withValues(alpha: 0.65)),
                        const SizedBox(width: 6),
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
                        const SizedBox(width: 6),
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

                // Pure White Drawing Canvas + Draggable Glassmorphic Toolbar + Corner Zoom
                Expanded(
                  child: ClipRect(
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Transform.scale(
                            scale: _boardZoom,
                            alignment: Alignment.topLeft,
                            child: GestureDetector(
                            onTapUp: _tool == 'text'
                                ? (d) => _addTextAt(d.localPosition)
                                : null,
                            onPanStart: _tool == 'text'
                                ? null
                                : (d) {
                                    setState(() {
                                      _activeStroke = _ScratchStroke(
                                        points: [d.localPosition],
                                        colorValue: _colorValue,
                                        size: _tool == 'eraser' ? (_strokeSize * 4.5).clamp(14, 34) : _strokeSize,
                                        isEraser: _tool == 'eraser',
                                      );
                                    });
                                  },
                            onPanUpdate: _tool == 'text'
                                ? null
                                : (d) {
                                    if (_activeStroke == null) return;
                                    setState(() {
                                      _activeStroke!.points.add(d.localPosition);
                                    });
                                  },
                            onPanEnd: _tool == 'text'
                                ? null
                                : (_) {
                                    if (_activeStroke == null) return;
                                    setState(() {
                                      _strokes = [..._strokes, _activeStroke!];
                                      _activeStroke = null;
                                    });
                                  },
                            child: CustomPaint(
                              painter: _ScratchCanvasPainter(
                                strokes: _strokes,
                                activeStroke: _activeStroke,
                                paper: _paper,
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                          ),
                        ),

                        // Corner Zoom Pill directly on the board
                        Positioned(
                          right: 10,
                          bottom: 10,
                          child: CornerZoomPill(
                            zoom: _boardZoom,
                            min: 0.5,
                            max: 3.0,
                            step: 0.25,
                            dark: false,
                            onChanged: (z) => setState(() => _boardZoom = z),
                            onReset: () => setState(() => _boardZoom = 1.0),
                          ),
                        ),

                        // Placed Text Items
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
                                  color: Color(t.colorValue),
                                ),
                              ),
                            ),
                          ),

                        // Independently Draggable Glassmorphic Toolbar
                        Positioned(
                          left: _toolbarPos.dx.clamp(4.0, (width - 250).clamp(4.0, double.infinity)),
                          top: _toolbarPos.dy.clamp(4.0, (height - 105).clamp(4.0, double.infinity)),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.78),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: const Color(0x220F172A)),
                                  boxShadow: const [
                                    BoxShadow(color: Color(0x260F172A), blurRadius: 16, offset: Offset(0, 6)),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    GestureDetector(
                                      onPanUpdate: (d) => setState(() => _toolbarPos += d.delta),
                                      child: const Padding(
                                        padding: EdgeInsets.only(right: 4),
                                        child: Icon(LucideIcons.gripVertical, size: 14, color: Color(0xFF64748B)),
                                      ),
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
                                          if (_tool == 'eraser') _tool = 'pen';
                                        }),
                                        child: Container(
                                          width: 16,
                                          height: 16,
                                          margin: const EdgeInsets.symmetric(horizontal: 2),
                                          decoration: BoxDecoration(
                                            color: Color(col),
                                            shape: BoxShape.circle,
                                            border: _colorValue == col
                                                ? Border.all(color: Colors.black, width: 2)
                                                : null,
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
                                      }),
                                    ),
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
              ],
            ),
          ),
        ),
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
  _ScratchCanvasPainter({required this.strokes, required this.activeStroke, required this.paper});
  final List<_ScratchStroke> strokes;
  final _ScratchStroke? activeStroke;
  final String paper;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);

    if (paper == 'grid') {
      final p = Paint()
        ..color = const Color(0x140F172A)
        ..strokeWidth = 1;
      for (double x = 20; x < size.width; x += 20) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
      }
      for (double y = 20; y < size.height; y += 20) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
      }
    } else if (paper == 'dots') {
      final p = Paint()..color = const Color(0x280F172A);
      for (double x = 18; x < size.width; x += 18) {
        for (double y = 18; y < size.height; y += 18) {
          canvas.drawCircle(Offset(x, y), 1.2, p);
        }
      }
    }

    canvas.saveLayer(Offset.zero & size, Paint());
    final all = activeStroke != null ? [...strokes, activeStroke!] : strokes;
    for (final s in all) {
      if (s.points.isEmpty) continue;
      final paint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = s.size
        ..style = PaintingStyle.stroke
        ..blendMode = s.isEraser ? BlendMode.clear : BlendMode.srcOver
        ..color = s.isEraser ? Colors.transparent : Color(s.colorValue);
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
