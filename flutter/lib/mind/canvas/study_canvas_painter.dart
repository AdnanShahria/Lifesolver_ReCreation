import 'package:flutter/material.dart';
import 'package:path_drawing/path_drawing.dart';

import '../models/mind_enums.dart';
import '../models/study_canvas_models.dart';
import 'saber_color_utils.dart';
import 'shape_detector.dart';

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
        final c = currentStroke!.color.withValues(alpha: 0.38).withSaberInversion(invert);
        canvas.drawPath(
          currentStroke!.getPath(isComplete: false),
          Paint()..color = c,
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
    if (showPageIndicator && totalPages > 1) {
      final tp = TextPainter(
        text: TextSpan(
          text: '${pageIndex + 1} / $totalPages',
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

  /// Saber's signature non-overlapping highlighter compositing algorithm.
  void _drawHighlighterStrokes(Canvas canvas, Rect canvasRect) {
    final layerPaint = Paint()
      ..blendMode = invert ? BlendMode.lighten : BlendMode.darken
      ..color = Colors.white.withAlpha(110);

    bool layerOpen = false;
    Color? lastColor;

    for (final stroke in strokes) {
      if (stroke.toolId != StudyToolType.highlighter) continue;

      final baseColor = stroke.color.withValues(alpha: 1.0).withSaberInversion(invert);
      final isSelected = selectedStrokeIds.contains(stroke.id);
      final paintColor =
          isSelected ? Color.lerp(baseColor, accentColor, 0.45)! : baseColor;

      if (paintColor != lastColor) {
        if (layerOpen) canvas.restore();
        canvas.saveLayer(canvasRect, layerPaint);
        layerOpen = true;
        lastColor = paintColor;
      }

      canvas.drawPath(stroke.getPath(), Paint()..color = paintColor);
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
