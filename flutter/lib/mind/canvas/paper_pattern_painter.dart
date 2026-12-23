import 'package:flutter/material.dart';

import '../models/mind_enums.dart';
import 'saber_color_utils.dart';

/// Port & enhancement of Saber's `CanvasBackgroundPainter` supporting
/// Blank, Ruled, College Ruled, Grid, Dot Grid, Cornell Study, and Music Staffs.
class PaperPatternPainter extends CustomPainter {
  const PaperPatternPainter({
    required this.invert,
    required this.backgroundColor,
    required this.pattern,
    this.lineHeight = 36,
    this.lineThickness = 1,
    this.primaryLineColor = const Color(0xFF6366F1),
    this.secondaryLineColor = const Color(0xFFF43F5E),
    this.preview = false,
  });

  final bool invert;
  final Color backgroundColor;
  final PaperPattern pattern;
  final int lineHeight;
  final int lineThickness;
  final Color primaryLineColor;
  final Color secondaryLineColor;
  final bool preview;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final explicitlyDark = isDarkPaperColor(backgroundColor);
    final bgColor = explicitlyDark
        ? backgroundColor
        : (invert && backgroundColor.toARGB32() == 0xFFFFFFFF
            ? const Color(0xFF0D0F15)
            : backgroundColor.withSaberInversion(invert));
    final effectiveDark = explicitlyDark || invert;

    canvas.drawRect(rect, Paint()..color = bgColor);

    if (pattern == PaperPattern.none) return;

    canvas.save();
    canvas.clipRect(rect);

    final primaryAlpha = preview ? 0.34 : (effectiveDark ? 0.26 : 0.18);
    final secondaryAlpha = preview ? 0.48 : (effectiveDark ? 0.42 : 0.30);

    final resolvedPrimary = explicitlyDark
        ? Color.lerp(primaryLineColor, Colors.white, 0.45)!
        : primaryLineColor;
    final resolvedSecondary = explicitlyDark
        ? Color.lerp(secondaryLineColor, Colors.white, 0.28)!
        : secondaryLineColor;

    final primaryPaint = Paint()
      ..color = resolvedPrimary.withValues(alpha: primaryAlpha)
      ..strokeWidth = lineThickness.toDouble();

    final secondaryPaint = Paint()
      ..color = resolvedSecondary.withValues(alpha: secondaryAlpha)
      ..strokeWidth = (lineThickness * 1.4).toDouble();

    final lh = lineHeight.toDouble();

    switch (pattern) {
      case PaperPattern.none:
        break;
      case PaperPattern.lined:
        for (double y = lh * 2; y < size.height; y += lh) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), primaryPaint);
        }
      case PaperPattern.college:
        for (double y = lh * 2; y < size.height; y += lh) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), primaryPaint);
        }
        canvas.drawLine(
          Offset(lh * 2.2, 0),
          Offset(lh * 2.2, size.height),
          secondaryPaint,
        );
      case PaperPattern.grid:
        for (double y = lh * 2; y < size.height; y += lh) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), primaryPaint);
        }
        for (double x = 0; x < size.width; x += lh) {
          canvas.drawLine(
            Offset(x, lh * 2),
            Offset(x, size.height),
            primaryPaint,
          );
        }
      case PaperPattern.dots:
        final dotRadius = (lineThickness * 1.35).clamp(1.0, 3.0);
        for (double y = lh * 2; y <= size.height; y += lh) {
          for (double x = lh * 0.5; x <= size.width; x += lh) {
            canvas.drawCircle(Offset(x, y), dotRadius, primaryPaint);
          }
        }
      case PaperPattern.cornell:
        // Header fields (Topic + Date)
        canvas.drawLine(
          Offset(lh, lh * 2.2),
          Offset(size.width * 0.62, lh * 2.2),
          secondaryPaint,
        );
        canvas.drawLine(
          Offset(size.width * 0.66, lh * 2.2),
          Offset(size.width - lh, lh * 2.2),
          secondaryPaint,
        );
        canvas.drawLine(
          Offset(lh, lh * 3.4),
          Offset(size.width - lh, lh * 3.4),
          secondaryPaint,
        );

        final cueX = size.width * 0.34;
        final summaryY = size.height * 0.74;

        // Vertical Cue divider + Horizontal Summary divider
        canvas.drawLine(
          Offset(cueX, lh * 3.4),
          Offset(cueX, summaryY),
          secondaryPaint,
        );
        canvas.drawLine(
          Offset(lh, summaryY),
          Offset(size.width - lh, summaryY),
          secondaryPaint,
        );

        // Main ruled notes lines
        for (double y = lh * 4.5; y < summaryY; y += lh) {
          canvas.drawLine(
            Offset(cueX + 8, y),
            Offset(size.width - lh, y),
            primaryPaint,
          );
        }
        // Summary ruled lines
        for (double y = summaryY + lh; y < size.height - lh; y += lh) {
          canvas.drawLine(
            Offset(lh, y),
            Offset(size.width - lh, y),
            primaryPaint,
          );
        }
      case PaperPattern.staffs:
        const staffSpaces = 4;
        final staffHeight = lh * staffSpaces;
        final staffSpacing = lh * 2.5;
        for (double top = staffSpacing;
            top + staffHeight < size.height;
            top += staffHeight + staffSpacing) {
          for (int line = 0; line <= staffSpaces; line++) {
            canvas.drawLine(
              Offset(lh, top + lh * line),
              Offset(size.width - lh, top + lh * line),
              primaryPaint,
            );
          }
          canvas.drawLine(
            Offset(lh, top),
            Offset(lh, top + staffHeight),
            primaryPaint,
          );
          canvas.drawLine(
            Offset(size.width - lh, top),
            Offset(size.width - lh, top + staffHeight),
            primaryPaint,
          );
        }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PaperPatternPainter oldDelegate) {
    return oldDelegate.invert != invert ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.pattern != pattern ||
        oldDelegate.lineHeight != lineHeight ||
        oldDelegate.primaryLineColor != primaryLineColor ||
        oldDelegate.secondaryLineColor != secondaryLineColor;
  }
}
