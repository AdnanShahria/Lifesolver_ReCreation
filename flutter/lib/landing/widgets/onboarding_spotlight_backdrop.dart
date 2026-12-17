import 'package:flutter/material.dart';
import '../../_core/theme.dart';

/// Aceternity UI-inspired radial spotlight + subtle dot-matrix backdrop
/// built on BoardUI dark tokens (`#121212`).
class OnboardingSpotlightBackdrop extends StatelessWidget {
  const OnboardingSpotlightBackdrop({
    super.key,
    required this.accentColor,
    required this.pageOffset,
    required this.child,
  });

  final Color accentColor;
  final double pageOffset;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Subtle horizontal drift of the spotlight as the user swipes between slides.
    final horizontalDrift = ((pageOffset % 1.0) - 0.5) * 0.14;

    return ColoredBox(
      color: CyberNoirTheme.boardBgFull,
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(horizontalDrift, -0.78),
                    radius: 1.08,
                    colors: [
                      accentColor.withValues(alpha: 0.22),
                      accentColor.withValues(alpha: 0.06),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-horizontalDrift * 1.5, 0.92),
                    radius: 0.9,
                    colors: [
                      accentColor.withValues(alpha: 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          const Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _DotMatrixPainter(),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _DotMatrixPainter extends CustomPainter {
  const _DotMatrixPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 26.0;
    const radius = 0.9;
    final paint = Paint()..style = PaintingStyle.fill;
    final maxY = size.height * 0.72;

    for (double y = 18; y < maxY; y += spacing) {
      final verticalFade = (1.0 - (y / maxY)).clamp(0.0, 1.0);
      paint.color = Colors.white.withValues(alpha: 0.04 * verticalFade);
      for (double x = 18; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotMatrixPainter oldDelegate) => false;
}
