import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_drawing/path_drawing.dart';

import '../../_core/env.dart';
import '../models/mind_enums.dart';
import '../models/study_canvas_models.dart';
import 'saber_color_utils.dart';
import 'shape_detector.dart';

/// Bounded in-memory decoded [ui.Image] cache so multi-page PDF rasters and
/// embedded diagrams paint smoothly at 120Hz without re-decoding base64 on every stroke.
class StudyImageCache {
  StudyImageCache._();

  static const int _maxEntries = 36;
  static final Map<String, ui.Image> _cache = <String, ui.Image>{};
  static final Map<String, Future<ui.Image?>> _inflight =
      <String, Future<ui.Image?>>{};

  static ui.Image? getCached(String src) {
    final hit = _cache.remove(src);
    if (hit != null) {
      _cache[src] = hit;
    }
    return hit;
  }

  static void _put(String src, ui.Image image) {
    _cache.remove(src);
    _cache[src] = image;
    if (_cache.length > _maxEntries) {
      final oldestKey = _cache.keys.first;
      _cache.remove(oldestKey);
    }
  }

  static Uint8List? decodeDataUriBytes(String src) {
    if (!src.startsWith('data:image/')) return null;
    final idx = src.indexOf('base64,');
    final b64 = idx >= 0 ? src.substring(idx + 7) : src;
    try {
      return base64Decode(b64);
    } catch (_) {
      return null;
    }
  }

  static Future<ui.Image?> loadAndCache(
    String src, {
    Uint8List? predecodedBytes,
  }) async {
    final existing = getCached(src);
    if (existing != null) return existing;

    final pending = _inflight[src];
    if (pending != null) return pending;

    final future = _decodeInternal(src, predecodedBytes: predecodedBytes);
    _inflight[src] = future;
    try {
      final image = await future;
      if (image != null) {
        _put(src, image);
      }
      return image;
    } finally {
      _inflight.remove(src);
    }
  }

  static Future<ui.Image?> _decodeInternal(
    String src, {
    Uint8List? predecodedBytes,
  }) async {
    final bytes = predecodedBytes ?? decodeDataUriBytes(src);
    if (bytes == null || bytes.isEmpty) return null;
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    } catch (_) {
      return null;
    }
  }
}

/// High-performance decoded image layer for PDF pages and study diagrams.
class StudyImageLayer extends StatefulWidget {
  const StudyImageLayer({
    super.key,
    required this.urlOrBase64,
    this.smartInvert = false,
    this.fit = BoxFit.contain,
  });

  final String urlOrBase64;
  final bool smartInvert;
  final BoxFit fit;

  @override
  State<StudyImageLayer> createState() => _StudyImageLayerState();
}

class _StudyImageLayerState extends State<StudyImageLayer> {
  ui.Image? _image;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _resolveImage();
  }

  @override
  void didUpdateWidget(covariant StudyImageLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.urlOrBase64 != widget.urlOrBase64) {
      _resolveImage();
    }
  }

  Future<void> _resolveImage() async {
    final src = widget.urlOrBase64;
    final cached = StudyImageCache.getCached(src);
    if (cached != null) {
      if (mounted) {
        setState(() {
          _image = cached;
          _failed = false;
        });
      }
      return;
    }

    if (!src.startsWith('data:image/')) {
      if (mounted) {
        setState(() {
          _image = null;
          _failed = false;
        });
      }
      return;
    }

    final decoded = await StudyImageCache.loadAndCache(src);
    if (!mounted || widget.urlOrBase64 != src) return;
    setState(() {
      _image = decoded;
      _failed = decoded == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final src = widget.urlOrBase64;
    if (_image != null) {
      return CustomPaint(
        painter: _StudyDecodedImagePainter(
          image: _image!,
          smartInvert: widget.smartInvert,
          fit: widget.fit,
        ),
      );
    }

    if (!src.startsWith('data:image/') && src.isNotEmpty) {
      final resolvedSrc = src.startsWith('/cdn/') ? '${Env.apiBaseUrl}$src' : src;
      final netImg = Image.network(
        resolvedSrc,
        fit: widget.fit,
        errorBuilder: (_, __, ___) => const _StudyImagePlaceholder(failed: true),
      );
      if (!widget.smartInvert) return netImg;
      return ColorFiltered(
        colorFilter: const ColorFilter.matrix(_kSmartInvertMatrix),
        child: netImg,
      );
    }

    return _StudyImagePlaceholder(failed: _failed);
  }
}

const List<double> _kSmartInvertMatrix = <double>[
  -1, 0, 0, 0, 255,
  0, -1, 0, 0, 255,
  0, 0, -1, 0, 255,
  0, 0, 0, 1, 0,
];

class _StudyImagePlaceholder extends StatelessWidget {
  const _StudyImagePlaceholder({this.failed = false});

  final bool failed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.08),
      ),
      child: Center(
        child: failed
            ? const Icon(Icons.broken_image_outlined, size: 28, color: Colors.grey)
            : const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
      ),
    );
  }
}

class _StudyDecodedImagePainter extends CustomPainter {
  const _StudyDecodedImagePainter({
    required this.image,
    required this.smartInvert,
    required this.fit,
  });

  final ui.Image image;
  final bool smartInvert;
  final BoxFit fit;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final imgSize = Size(image.width.toDouble(), image.height.toDouble());
    final fitted = applyBoxFit(fit, imgSize, size);
    final srcRect = Alignment.center.inscribe(fitted.source, Offset.zero & imgSize);
    final dstRect = Alignment.center.inscribe(fitted.destination, Offset.zero & size);

    final paint = Paint()..filterQuality = FilterQuality.medium;
    if (smartInvert) {
      paint.colorFilter = const ColorFilter.matrix(_kSmartInvertMatrix);
    }
    canvas.drawImageRect(image, srcRect, dstRect, paint);
  }

  @override
  bool shouldRepaint(covariant _StudyDecodedImagePainter oldDelegate) {
    return oldDelegate.image != image ||
        oldDelegate.smartInvert != smartInvert ||
        oldDelegate.fit != fit;
  }
}

/// Saber-inspired layered vector canvas painter:
/// 1. Smart Composited Highlighters (saveLayer + BlendMode.darken/lighten, never muddy on overlap)
/// 2. Ink & Shape Strokes (Fountain Pen, Ballpoint, Pencil, Snapped Geometric Shapes)
/// 3. Ephemeral Glowing Laser Pointer Strokes
/// 4. Active Current Stroke + Live Shape Snap Preview
/// 5. Freehand Dashed Lasso Selection
class StudyCanvasPainter extends CustomPainter {
  const StudyCanvasPainter({
    required this.invert,
    required this.strokes,
    required this.laserStrokes,
    required this.currentStroke,
    required this.detectedShapePreview,
    required this.lassoPath,
    required this.selectedStrokeIds,
    required this.accentColor,
    required this.pageIndex,
    required this.totalPages,
    this.showPageIndicator = true,
    this.pdfPageNumber,
    this.isBookmarked = false,
    this.outlineTitle,
  });

  final bool invert;
  final List<StudyStroke> strokes;
  final List<StudyStroke> laserStrokes;
  final StudyStroke? currentStroke;
  final DetectedStudyShape? detectedShapePreview;
  final Path? lassoPath;
  final Set<String> selectedStrokeIds;
  final Color accentColor;
  final int pageIndex;
  final int totalPages;
  final bool showPageIndicator;
  final int? pdfPageNumber;
  final bool isBookmarked;
  final String? outlineTitle;

  @override
  void paint(Canvas canvas, Size size) {
    final canvasRect = Offset.zero & size;

    // 1. Highlighters underneath ink so equations & handwriting remain razor sharp
    _drawHighlighterStrokes(canvas, canvasRect);

    // 2. Non-highlighter strokes & geometric shapes
    _drawInkStrokes(canvas);

    // 3. Laser pointer strokes (glow + white core)
    for (final laser in laserStrokes) {
      _drawLaserStroke(canvas, laser);
    }

    // 4. Current active stroke
    if (currentStroke != null) {
      if (currentStroke!.toolId == StudyToolType.laserPointer) {
        _drawLaserStroke(canvas, currentStroke!);
      } else if (currentStroke!.toolId == StudyToolType.highlighter) {
        final c = currentStroke!.color
            .withValues(alpha: invert ? 0.34 : 0.38)
            .withSaberInversion(invert);
        canvas.drawPath(
          currentStroke!.getPath(isComplete: false),
          Paint()
            ..color = c
            ..blendMode = BlendMode.srcOver,
        );
      } else {
        _drawSingleInkStroke(canvas, currentStroke!, isComplete: false);
      }
    }

    // 5. Live Shape Snap preview
    if (detectedShapePreview != null) {
      _drawShapePreview(canvas, detectedShapePreview!);
    }

    // 6. Lasso Selection overlay
    if (lassoPath != null) {
      canvas.drawPath(
        lassoPath!,
        Paint()..color = accentColor.withValues(alpha: 0.10),
      );
      canvas.drawPath(
        dashPath(lassoPath!, dashArray: CircularIntervalList<double>([10, 8])),
        Paint()
          ..color = accentColor
          ..strokeWidth = 2.5
          ..style = PaintingStyle.stroke,
      );
    }

    // 7. Page indicator badge in corner
    if (showPageIndicator && (totalPages > 1 || pdfPageNumber != null)) {
      final badgeLabel = pdfPageNumber != null
          ? 'PDF p.$pdfPageNumber · ${pageIndex + 1} / $totalPages'
          : '${pageIndex + 1} / $totalPages';
      final tp = TextPainter(
        text: TextSpan(
          text: badgeLabel,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: (invert ? Colors.white : Colors.black).withValues(alpha: 0.45),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(size.width - tp.width - 18, size.height - tp.height - 14),
      );
    }
  }

  /// Non-overlapping highlighter compositing that is immune to GPU/Impeller
  /// `BlendMode.darken` black-box artifacts when toggling dark/light paper.
  /// Strokes of the same color render opaque inside an isolated `saveLayer` and
  /// composite once onto the canvas with `BlendMode.srcOver` group opacity.
  void _drawHighlighterStrokes(Canvas canvas, Rect canvasRect) {
    final layerPaint = Paint()
      ..blendMode = BlendMode.srcOver
      ..color = Colors.white.withAlpha(invert ? 88 : 98);

    bool layerOpen = false;
    Color? lastColor;

    for (final stroke in strokes) {
      if (stroke.toolId != StudyToolType.highlighter) continue;

      final baseColor =
          stroke.color.withValues(alpha: 1.0).withSaberInversion(invert);
      final isSelected = selectedStrokeIds.contains(stroke.id);
      final paintColor =
          isSelected ? Color.lerp(baseColor, accentColor, 0.45)! : baseColor;

      if (paintColor != lastColor) {
        if (layerOpen) canvas.restore();
        canvas.saveLayer(canvasRect, layerPaint);
        layerOpen = true;
        lastColor = paintColor;
      }

      canvas.drawPath(
        stroke.getPath(),
        Paint()
          ..color = paintColor
          ..isAntiAlias = true,
      );
    }

    if (layerOpen) canvas.restore();
  }

  void _drawInkStrokes(Canvas canvas) {
    for (final stroke in strokes) {
      if (stroke.toolId == StudyToolType.highlighter) continue;
      _drawSingleInkStroke(canvas, stroke, isComplete: true);
    }
  }

  void _drawSingleInkStroke(
    Canvas canvas,
    StudyStroke stroke, {
    required bool isComplete,
  }) {
    var color = stroke.color.withSaberInversion(invert);
    if (selectedStrokeIds.contains(stroke.id)) {
      color = Color.lerp(color, accentColor, 0.55)!;
    }

    if (stroke.shapeType != null) {
      final shapePaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = stroke.size;

      if (stroke.shapeType == 'line' && stroke.points.length >= 2) {
        canvas.drawLine(
          stroke.points.first.toOffset(),
          stroke.points.last.toOffset(),
          shapePaint,
        );
        return;
      }
      if (stroke.shapeType == 'rect' && stroke.shapeRect != null) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            stroke.shapeRect!,
            Radius.circular(stroke.size * 0.4),
          ),
          shapePaint,
        );
        return;
      }
      if (stroke.shapeType == 'circle' &&
          stroke.shapeCenter != null &&
          stroke.shapeRadius != null) {
        canvas.drawCircle(stroke.shapeCenter!, stroke.shapeRadius!, shapePaint);
        return;
      }
      if (stroke.shapeType == 'polygon' && stroke.points.length >= 3) {
        final polyPath = Path()
          ..addPolygon(stroke.points.map((p) => p.toOffset()).toList(), true);
        canvas.drawPath(polyPath, shapePaint);
        return;
      }
    }

    final paint = Paint()..color = color;
    if (stroke.toolId == StudyToolType.pencil) {
      paint.color = color.withValues(alpha: 0.62);
      paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.55);
    }

    canvas.drawPath(stroke.getPath(isComplete: isComplete), paint);
  }

  void _drawLaserStroke(Canvas canvas, StudyStroke stroke) {
    final path = stroke.getPath(isComplete: false);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFF43F5E)
        ..maskFilter = MaskFilter.blur(BlurStyle.solid, stroke.size * 0.55),
    );
    canvas.drawPath(path, Paint()..color = const Color(0xE6FFFFFF));
  }

  void _drawShapePreview(Canvas canvas, DetectedStudyShape preview) {
    final paint = Paint()
      ..color = accentColor.withValues(alpha: 0.78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (currentStroke?.size ?? 3.5)
      ..strokeCap = StrokeCap.round;

    switch (preview.shapeType) {
      case 'line':
        if (preview.points.length >= 2) {
          canvas.drawLine(
            preview.points.first.toOffset(),
            preview.points.last.toOffset(),
            paint,
          );
        }
      case 'rect':
        if (preview.rect != null) {
          canvas.drawRect(preview.rect!, paint);
        }
      case 'circle':
        if (preview.center != null && preview.radius != null) {
          canvas.drawCircle(preview.center!, preview.radius!, paint);
        }
      case 'polygon':
        if (preview.points.length >= 3) {
          canvas.drawPath(
            Path()..addPolygon(preview.points.map((p) => p.toOffset()).toList(), true),
            paint,
          );
        }
    }
  }

  @override
  bool shouldRepaint(covariant StudyCanvasPainter oldDelegate) => true;
}
