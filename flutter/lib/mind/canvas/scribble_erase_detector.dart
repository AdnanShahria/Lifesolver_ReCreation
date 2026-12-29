import 'dart:math' as math;
import 'dart:ui';

import '../models/study_canvas_models.dart';

/// Result returned by [ScribbleEraseDetector.detect].
class ScribbleEraseResult {
  const ScribbleEraseResult({
    required this.isScribble,
    this.erasedStrokes = const [],
  });

  static const ScribbleEraseResult none = ScribbleEraseResult(isScribble: false);

  final bool isScribble;
  final List<StudyStroke> erasedStrokes;
}

/// GoodNotes / Katakati-style scribble-to-erase gesture recognizer.
///
/// Detects rapid back-and-forth zig-zags or repeated tight loops drawn inside
/// a compact bounding box over existing strokes, while avoiding false
/// positives on normal handwriting characters such as 'm', 'w', 'e', or
/// cursive words.
class ScribbleEraseDetector {
  ScribbleEraseDetector._();

  /// Minimum resampled segment length (px) to ignore sensor micro-jitter.
  static const double _minSegmentLen = 7.0;

  /// Sharp reversal angle threshold (radians, ~115 degrees).
  static const double _reversalAngleRad = 2.007;

  static ScribbleEraseResult detect(
    StudyStroke candidate,
    List<StudyStroke> existingStrokes,
  ) {
    if (existingStrokes.isEmpty || candidate.points.length < 12) {
      return ScribbleEraseResult.none;
    }

    // Resample points to ignore tiny hand tremor jitter.
    final filtered = _filterPoints(candidate.points, minStep: _minSegmentLen);
    if (filtered.length < 6) {
      return ScribbleEraseResult.none;
    }

    double minX = filtered.first.dx;
    double maxX = filtered.first.dx;
    double minY = filtered.first.dy;
    double maxY = filtered.first.dy;
    double pathLength = 0.0;

    for (int i = 0; i < filtered.length; i++) {
      final p = filtered[i];
      if (p.dx < minX) minX = p.dx;
      if (p.dx > maxX) maxX = p.dx;
      if (p.dy < minY) minY = p.dy;
      if (p.dy > maxY) maxY = p.dy;
      if (i > 0) {
        pathLength += (p - filtered[i - 1]).distance;
      }
    }

    final width = maxX - minX;
    final height = maxY - minY;
    final maxDim = math.max(width, height);
    final diag = math.sqrt(width * width + height * height);

    // Reject tiny dots/ticks or overly short lines.
    if (maxDim < 22.0 || diag < 26.0 || pathLength < 75.0) {
      return ScribbleEraseResult.none;
    }

    // Measure sharp direction reversals and cumulative absolute turning angle.
    int sharpReversals = 0;
    double totalAbsTurn = 0.0;
    int prevXSign = 0;
    int prevYSign = 0;
    int xFlips = 0;
    int yFlips = 0;

    for (int i = 1; i < filtered.length; i++) {
      final dx = filtered[i].dx - filtered[i - 1].dx;
      final dy = filtered[i].dy - filtered[i - 1].dy;

      if (dx.abs() >= 5.0) {
        final s = dx > 0 ? 1 : -1;
        if (prevXSign != 0 && s != prevXSign) xFlips++;
        prevXSign = s;
      }
      if (dy.abs() >= 5.0) {
        final s = dy > 0 ? 1 : -1;
        if (prevYSign != 0 && s != prevYSign) yFlips++;
        prevYSign = s;
      }

      if (i >= 2) {
        final v1 = filtered[i - 1] - filtered[i - 2];
        final v2 = filtered[i] - filtered[i - 1];
        final l1 = v1.distance;
        final l2 = v2.distance;
        if (l1 >= _minSegmentLen && l2 >= _minSegmentLen) {
          final dot = (v1.dx * v2.dx + v1.dy * v2.dy) / (l1 * l2);
          final clamped = dot.clamp(-1.0, 1.0);
          final turn = math.acos(clamped);
          totalAbsTurn += turn;
          if (turn >= _reversalAngleRad) {
            sharpReversals++;
          }
        }
      }
    }

    final axisReversals = math.max(xFlips, yFlips);
    final compactnessByMax = pathLength / maxDim;
    final compactnessByDiag = pathLength / diag;

    // Two scribble signatures:
    // 1. Back-and-forth katakati zig-zag (>=4 reversals, high turn density,
    //    folds back repeatedly over a compact bbox — unlike 'm'/'w' or cursive).
    final isBackAndForthScribble =
        (sharpReversals >= 4 || axisReversals >= 4) &&
            totalAbsTurn >= math.pi * 3.0 &&
            compactnessByMax >= 2.75 &&
            height >= 12.0 &&
            width >= 12.0;

    // 2. Repeated tight circular/oval scratch-out loops.
    final isLoopingScribble =
        totalAbsTurn >= math.pi * 4.2 &&
            compactnessByDiag >= 2.55 &&
            (axisReversals >= 3 || sharpReversals >= 3);

    if (!isBackAndForthScribble && !isLoopingScribble) {
      return ScribbleEraseResult.none;
    }

    // Must intersect at least one existing stroke on the page.
    final scribbleBounds =
        Rect.fromLTRB(minX, minY, maxX, maxY).inflate(candidate.size + 8.0);
    final hitStrokes = <StudyStroke>[];

    for (final stroke in existingStrokes) {
      if (stroke.id == candidate.id) continue;
      if (!stroke.getBounds().overlaps(scribbleBounds)) continue;
      if (_strokeIntersectsPolyline(stroke, filtered, candidate.size + 10.0)) {
        hitStrokes.add(stroke);
      }
    }

    if (hitStrokes.isEmpty) {
      return ScribbleEraseResult.none;
    }

    return ScribbleEraseResult(
      isScribble: true,
      erasedStrokes: hitStrokes,
    );
  }

  static List<Offset> _filterPoints(
    List<StudyPoint> points, {
    required double minStep,
  }) {
    final out = <Offset>[points.first.toOffset()];
    for (int i = 1; i < points.length; i++) {
      final p = points[i].toOffset();
      if ((p - out.last).distance >= minStep) {
        out.add(p);
      }
    }
    final last = points.last.toOffset();
    if ((last - out.last).distance >= 2.0) {
      out.add(last);
    }
    return out;
  }

  static bool _strokeIntersectsPolyline(
    StudyStroke stroke,
    List<Offset> scribble,
    double hitRadius,
  ) {
    final hitSq = hitRadius * hitRadius;

    // Shape strokes (rect, circle, polygon, line): check bounds / points.
    if (stroke.shapeType != null) {
      final bounds = stroke.getBounds().inflate(hitRadius * 0.5);
      for (final p in scribble) {
        if (bounds.contains(p)) return true;
      }
      return false;
    }

    final pts = stroke.points;
    if (pts.isEmpty) return false;

    // Fast sample check against stroke vertices.
    final step = pts.length > 80 ? 2 : 1;
    for (int i = 0; i < pts.length; i += step) {
      final sx = pts[i].x;
      final sy = pts[i].y;
      for (int j = 0; j < scribble.length; j++) {
        final dx = sx - scribble[j].dx;
        final dy = sy - scribble[j].dy;
        if (dx * dx + dy * dy <= hitSq) return true;
      }
    }

    // Also test segment intersections for long sparse strokes.
    for (int i = 0; i < pts.length - 1; i += step) {
      final a = pts[i].toOffset();
      final b = pts[math.min(i + step, pts.length - 1)].toOffset();
      for (int j = 0; j < scribble.length - 1; j++) {
        if (_segmentsIntersect(a, b, scribble[j], scribble[j + 1])) {
          return true;
        }
      }
    }
    return false;
  }

  static bool _segmentsIntersect(Offset p1, Offset p2, Offset p3, Offset p4) {
    double cross(Offset a, Offset b, Offset c) =>
        (b.dx - a.dx) * (c.dy - a.dy) - (b.dy - a.dy) * (c.dx - a.dx);

    final d1 = cross(p3, p4, p1);
    final d2 = cross(p3, p4, p2);
    final d3 = cross(p1, p2, p3);
    final d4 = cross(p1, p2, p4);

    if (((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
        ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))) {
      return true;
    }
    return false;
  }
}
