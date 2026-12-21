import 'dart:math' as math;
import 'dart:ui';

import '../models/mind_enums.dart';
import '../models/study_canvas_models.dart';

/// Pure-math, zero-latency Handwriting Beautification & Ruler-Clean Highlighter utility.
/// Smooths hand wobble while keeping sharp letter corners (A, B, E, M) crisp,
/// straightens slight vertical stem tilt, and gently balances top vs bottom loop
/// proportions in dual-lobe characters (like B, 8, 3).
class HandwritingBeautifier {
  HandwritingBeautifier._();

  static List<StudyPoint> smoothPoints(List<StudyPoint> points, {int passes = 2}) {
    if (points.length < 5) return points;
    var cur = List<StudyPoint>.from(points);

    for (int pass = 0; pass < passes; pass++) {
      final next = <StudyPoint>[cur.first];
      for (int i = 1; i < cur.length - 1; i++) {
        final prev = cur[i - 1];
        final p = cur[i];
        final nxt = cur[i + 1];

        final v1x = p.x - prev.x;
        final v1y = p.y - prev.y;
        final v2x = nxt.x - p.x;
        final v2y = nxt.y - p.y;
        final len1 = math.sqrt(v1x * v1x + v1y * v1y);
        final len2 = math.sqrt(v2x * v2x + v2y * v2y);

        bool isCorner = false;
        if (len1 > 0.5 && len2 > 0.5) {
          final cosA = (v1x * v2x + v1y * v2y) / (len1 * len2);
          if (cosA < 0.62) isCorner = true;
        }

        if (isCorner) {
          next.add(p);
        } else {
          next.add(StudyPoint(
            prev.x * 0.22 + p.x * 0.56 + nxt.x * 0.22,
            prev.y * 0.22 + p.y * 0.56 + nxt.y * 0.22,
            p.pressure,
          ));
        }
      }
      next.add(cur.last);
      cur = next;
    }

    return cur;
  }

  static List<StudyPoint> _balanceStackedLobes(List<StudyPoint> points) {
    if (points.length < 14) return points;

    double minX = points.first.x;
    double maxX = points.first.x;
    double minY = points.first.y;
    double maxY = points.first.y;
    for (final p in points) {
      if (p.x < minX) minX = p.x;
      if (p.x > maxX) maxX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.y > maxY) maxY = p.y;
    }
    final w = maxX - minX;
    final h = maxY - minY;
    if (h < 18 || w < 8 || h / w < 1.05 || h / w > 3.8) return points;

    final midY = (minY + maxY) / 2;
    int pinchIdx = -1;
    double pinchScore = double.infinity;
    final startIdx = (points.length * 0.22).floor();
    final endIdx = (points.length * 0.78).floor();
    for (int i = startIdx; i < endIdx; i++) {
      final p = points[i];
      final normY = (p.y - minY) / h;
      if (normY < 0.34 || normY > 0.66) continue;
      final distLeft = p.x - minX;
      if (distLeft < w * 0.52 && distLeft < pinchScore) {
        pinchScore = distLeft;
        pinchIdx = i;
      }
    }
    if (pinchIdx < 0) return points;

    final pinchY = points[pinchIdx].y;
    final topH = math.max(4.0, pinchY - minY);
    final botH = math.max(4.0, maxY - pinchY);
    final heightImbalance = (topH - botH).abs() / math.max(topH, botH);

    double topMaxX = minX;
    double botMaxX = minX;
    for (final p in points) {
      if (p.y < pinchY && p.x > topMaxX) topMaxX = p.x;
      if (p.y >= pinchY && p.x > botMaxX) botMaxX = p.x;
    }
    final topW = math.max(2.0, topMaxX - minX);
    final botW = math.max(2.0, botMaxX - minX);
    final widthImbalance = (topW - botW).abs() / math.max(topW, botW);

    if (heightImbalance < 0.16 && widthImbalance < 0.18) return points;

    final targetW = (topW + botW) / 2;
    const blend = 0.55;

    return points.map((p) {
      double nx = p.x;
      double ny = p.y;
      if (p.y < pinchY) {
        final t = (p.y - minY) / topH;
        final evenY = minY + t * (midY - minY);
        ny = p.y * (1 - blend) + evenY * blend;
        final sx = targetW / topW;
        if (sx > 0.7 && sx < 1.45) {
          nx = p.x * (1 - blend) + (minX + (p.x - minX) * sx) * blend;
        }
      } else {
        final t = (p.y - pinchY) / botH;
        final evenY = midY + t * (maxY - midY);
        ny = p.y * (1 - blend) + evenY * blend;
        final sx = targetW / botW;
        if (sx > 0.7 && sx < 1.45) {
          nx = p.x * (1 - blend) + (minX + (p.x - minX) * sx) * blend;
        }
      }
      return StudyPoint(nx, ny, p.pressure);
    }).toList();
  }

  static List<StudyPoint> _straightenSlant(List<StudyPoint> points) {
    if (points.length < 4) return points;
    final first = points.first;
    final last = points.last;
    final dx = last.x - first.x;
    final dy = last.y - first.y;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 16) return points;

    final angleFromVert = (math.atan2(dx, dy.abs()).abs()) * (180 / math.pi);
    if (angleFromVert > 11) return points;

    double maxDev = 0;
    for (final p in points) {
      final num = (dy * p.x - dx * p.y + last.x * first.y - last.y * first.x).abs();
      final d = num / len;
      if (d > maxDev) maxDev = d;
    }
    if (maxDev / len > 0.08) return points;

    final targetX = (first.x + last.x) / 2;
    return points
        .map((p) => StudyPoint(p.x * 0.3 + targetX * 0.7, p.y, p.pressure))
        .toList();
  }

  static StudyStroke beautify(StudyStroke stroke) {
    if (stroke.toolId == StudyToolType.highlighter ||
        stroke.toolId == StudyToolType.eraser ||
        stroke.points.length < 5) {
      return stroke;
    }
    var pts = smoothPoints(stroke.points, passes: 2);
    pts = _straightenSlant(pts);
    pts = _balanceStackedLobes(pts);

    return StudyStroke(
      id: stroke.id,
      toolId: stroke.toolId,
      colorValue: stroke.colorValue,
      size: stroke.size,
      points: pts,
      pressureEnabled: stroke.pressureEnabled,
      smoothing: stroke.smoothing,
      streamline: stroke.streamline,
      thinning: stroke.thinning,
    );
  }

  /// Ruler-straight highlighter snap with crisp horizontal/vertical/45° angles
  static StudyStroke straightenHighlighter(StudyStroke stroke) {
    if (stroke.toolId != StudyToolType.highlighter || stroke.points.length < 3) {
      return stroke;
    }
    final first = stroke.points.first.toOffset();
    final last = stroke.points.last.toOffset();
    final dx = last.dx - first.dx;
    final dy = last.dy - first.dy;
    final chord = math.sqrt(dx * dx + dy * dy);
    if (chord < 18) return stroke;

    double maxDev = 0;
    for (final p in stroke.points) {
      final d = ((dy * p.x - dx * p.y + last.dx * first.dy - last.dy * first.dx).abs()) / chord;
      if (d > maxDev) maxDev = d;
    }
    if (maxDev > math.max(12.0, chord * 0.14)) return stroke;

    final angle = math.atan2(dy, dx);
    final deg = angle * 180 / math.pi;
    final snappedDeg = (deg / 45.0).round() * 45.0;
    final rad = (deg - snappedDeg).abs() <= 12.0
        ? snappedDeg * math.pi / 180.0
        : angle;

    final end = Offset(
      first.dx + chord * math.cos(rad),
      first.dy + chord * math.sin(rad),
    );
    return StudyStroke(
      id: stroke.id,
      toolId: stroke.toolId,
      colorValue: stroke.colorValue,
      size: stroke.size,
      points: [
        StudyPoint(first.dx, first.dy),
        StudyPoint(end.dx, end.dy),
      ],
      pressureEnabled: false,
      smoothing: 0,
      streamline: 0,
      thinning: 0,
      shapeType: 'line',
    );
  }
}
