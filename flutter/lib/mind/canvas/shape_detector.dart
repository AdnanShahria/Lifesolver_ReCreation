import 'dart:math' as math;
import 'dart:ui';

import 'package:one_dollar_unistroke_recognizer/one_dollar_unistroke_recognizer.dart';

import '../models/study_canvas_models.dart';

/// Recognized geometric shape preview/result modeled on Saber's `ShapePen`.
class DetectedStudyShape {
  const DetectedStudyShape({
    required this.shapeType,
    required this.points,
    this.rect,
    this.center,
    this.radius,
  });

  /// `'line' | 'rect' | 'circle' | 'polygon'`
  final String shapeType;
  final List<StudyPoint> points;
  final Rect? rect;
  final Offset? center;
  final double? radius;
}

class StudyShapeDetector {
  static DetectedStudyShape? detect(List<StudyPoint> rawPoints) {
    if (rawPoints.length < 4) return null;

    final offsets = rawPoints.map((p) => p.toOffset()).toList();

    // Direct geometric straight-line check (handles exact horizontal/vertical lines
    // where 2D bounding-box aspect ratio is near 0).
    final first = offsets.first;
    final last = offsets.last;
    final chordLen = (last - first).distance;
    if (chordLen >= 18) {
      double maxDeviation = 0;
      double pathLen = 0;
      for (int i = 0; i < offsets.length; i++) {
        if (i > 0) {
          pathLen += (offsets[i] - offsets[i - 1]).distance;
        }
        final dev = _pointToSegmentDistance(offsets[i], first, last);
        if (dev > maxDeviation) maxDeviation = dev;
      }
      if (maxDeviation / chordLen < 0.10 && pathLen <= chordLen * 1.18) {
        final (snappedStart, snappedEnd) = _snapLineAngles(first, last);
        return DetectedStudyShape(
          shapeType: 'line',
          points: [
            StudyPoint(snappedStart.dx, snappedStart.dy),
            StudyPoint(snappedEnd.dx, snappedEnd.dy),
          ],
        );
      }
    }

    final recognized = recognizeUnistroke(offsets);
    if (recognized == null || recognized.name == null) return null;

    switch (recognized.name!) {
      case DefaultUnistrokeNames.line:
        final (start, end) = recognized.convertToLine();
        final (snappedStart, snappedEnd) = _snapLineAngles(start, end);
        return DetectedStudyShape(
          shapeType: 'line',
          points: [
            StudyPoint(snappedStart.dx, snappedStart.dy),
            StudyPoint(snappedEnd.dx, snappedEnd.dy),
          ],
        );
      case DefaultUnistrokeNames.rectangle:
        final rect = recognized.convertToRect();
        if (rect.width < 8 && rect.height < 8) return null;
        return DetectedStudyShape(
          shapeType: 'rect',
          rect: rect,
          points: [
            StudyPoint(rect.left, rect.top),
            StudyPoint(rect.right, rect.top),
            StudyPoint(rect.right, rect.bottom),
            StudyPoint(rect.left, rect.bottom),
          ],
        );
      case DefaultUnistrokeNames.circle:
        final (center, radius) = recognized.convertToCircle();
        if (radius < 6) return null;
        return DetectedStudyShape(
          shapeType: 'circle',
          center: center,
          radius: radius,
          points: [
            StudyPoint(center.dx - radius, center.dy),
            StudyPoint(center.dx, center.dy - radius),
            StudyPoint(center.dx + radius, center.dy),
            StudyPoint(center.dx, center.dy + radius),
          ],
        );
      case DefaultUnistrokeNames.triangle:
      case DefaultUnistrokeNames.star:
        final poly = recognized.convertToCanonicalPolygon();
        if (poly.length < 3) return null;
        return DetectedStudyShape(
          shapeType: 'polygon',
          points: poly.map((o) => StudyPoint(o.dx, o.dy)).toList(),
        );
    }
  }

  /// Snaps near-horizontal, near-vertical, and 45-degree lines just like Saber.
  static (Offset, Offset) _snapLineAngles(Offset a, Offset b) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final length = math.sqrt(dx * dx + dy * dy);
    if (length < 1) return (a, b);

    final angleDeg = math.atan2(dy, dx) * 180 / math.pi;
    final snappedDeg = (angleDeg / 45.0).round() * 45.0;
    if ((angleDeg - snappedDeg).abs() <= 8.0) {
      final rad = snappedDeg * math.pi / 180.0;
      return (
        a,
        Offset(a.dx + length * math.cos(rad), a.dy + length * math.sin(rad)),
      );
    }
    return (a, b);
  }

  static double _pointToSegmentDistance(Offset p, Offset a, Offset b) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final lenSq = dx * dx + dy * dy;
    if (lenSq == 0) return (p - a).distance;
    final t = (((p.dx - a.dx) * dx + (p.dy - a.dy) * dy) / lenSq).clamp(0.0, 1.0);
    final proj = Offset(a.dx + t * dx, a.dy + t * dy);
    return (p - proj).distance;
  }
}
