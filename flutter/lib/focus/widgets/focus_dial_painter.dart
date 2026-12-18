import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/focus_enums.dart';

/// CustomPainter rendering:
/// 1) Smooth gradient Pomodoro / Break ring + glowing orb tip
/// 2) 60-tick precision Stopwatch radial dial
/// 3) Flowtime breathing outer aura
class FocusDialPainter extends CustomPainter {
  FocusDialPainter({
    required this.phase,
    required this.mode,
    required this.progressFraction,
    required this.elapsedSeconds,
    required this.activeColor,
    required this.trackColor,
    this.breathPulse = 0.0,
  });

  final EnginePhase phase;
  final FocusMode mode;
  final double progressFraction;
  final int elapsedSeconds;
  final Color activeColor;
  final Color trackColor;
  final double breathPulse; // 0..1

  bool get isBreak => phase == EnginePhase.breakPhase;
  bool get isStopwatch => !isBreak && mode == FocusMode.stopwatch;
  bool get isFlowtime => !isBreak && mode == FocusMode.flowtime;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 18.0;

    if (isStopwatch) {
      _paintStopwatchDial(canvas, center, radius);
    } else {
      _paintContinuousRing(canvas, center, radius);
    }
  }

  void _paintStopwatchDial(Canvas canvas, Offset center, double radius) {
    final activeTickCount = phase == EnginePhase.idle
        ? 0
        : ((elapsedSeconds % 60 == 0 && elapsedSeconds > 0)
            ? 60
            : elapsedSeconds % 60);

    for (int i = 0; i < 60; i++) {
      final angle = (i / 60.0) * 2 * math.pi - math.pi / 2;
      final isMajor = i % 5 == 0;
      final innerR = radius - 8.5;
      final outerR = isMajor ? radius + 3.0 : radius;
      final p1 = Offset(
        center.dx + innerR * math.cos(angle),
        center.dy + innerR * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + outerR * math.cos(angle),
        center.dy + outerR * math.sin(angle),
      );
      final isLit = i < activeTickCount;

      final paint = Paint()
        ..color = isLit
            ? activeColor
            : trackColor.withValues(alpha: isMajor ? 0.34 : 0.16)
        ..strokeWidth = isMajor ? 2.5 : 1.7
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(p1, p2, paint);
    }
  }

  void _paintContinuousRing(Canvas canvas, Offset center, double radius) {
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Base track
    final trackPaint = Paint()
      ..color = trackColor.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5;
    canvas.drawCircle(center, radius, trackPaint);

    // Flowtime breathing outer ring when active
    if (isFlowtime && phase == EnginePhase.running) {
      final auraPaint = Paint()
        ..color = activeColor.withValues(alpha: 0.14 + 0.24 * breathPulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      canvas.drawCircle(center, radius + 9.0 + (2.5 * breathPulse), auraPaint);
    }

    final clamped = progressFraction.clamp(0.0, 1.0);
    if (clamped <= 0.002) return;

    final secondaryColor =
        isBreak ? const Color(0xFF34D399) : const Color(0xFF6366F1);

    final sweepAngle = clamped * 2 * math.pi;
    final progressPaint = Paint()
      ..shader = SweepGradient(
        startAngle: 0.0,
        endAngle: 2 * math.pi,
        colors: [activeColor, secondaryColor, activeColor],
        stops: const [0.0, 0.55, 1.0],
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7.5
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, progressPaint);

    // Glowing orb tip at head of progress arc
    final tipAngle = -math.pi / 2 + sweepAngle;
    final tip = Offset(
      center.dx + radius * math.cos(tipAngle),
      center.dy + radius * math.sin(tipAngle),
    );

    final glowPaint = Paint()
      ..color = activeColor.withValues(alpha: 0.42)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas.drawCircle(tip, 7.5, glowPaint);

    final borderPaint = Paint()..color = activeColor;
    canvas.drawCircle(tip, 6.0, borderPaint);

    final corePaint = Paint()..color = Colors.white;
    canvas.drawCircle(tip, 3.2, corePaint);
  }

  @override
  bool shouldRepaint(covariant FocusDialPainter old) {
    return old.phase != phase ||
        old.mode != mode ||
        old.progressFraction != progressFraction ||
        old.elapsedSeconds != elapsedSeconds ||
        old.activeColor != activeColor ||
        old.trackColor != trackColor ||
        old.breathPulse != breathPulse;
  }
}
