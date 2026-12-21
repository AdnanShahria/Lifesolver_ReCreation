import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Sculpted multi-tone premium tool icons for Pen, Fountain Pen, Pencil,
/// Highlighter, and Eraser — matching Web `MindToolIcons.tsx`.
class MindToolIcon extends StatelessWidget {
  const MindToolIcon({
    super.key,
    required this.kind,
    this.size = 18,
    this.color = Colors.white,
    this.active = false,
  });

  final String kind; // 'fountain' | 'pen' | 'pencil' | 'highlighter' | 'eraser'
  final double size;
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _MindToolIconPainter(kind: kind, color: color, active: active),
    );
  }
}

class _MindToolIconPainter extends CustomPainter {
  _MindToolIconPainter({
    required this.kind,
    required this.color,
    required this.active,
  });

  final String kind;
  final Color color;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24.0;
    canvas.save();
    canvas.scale(s, s);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case 'fountain':
        final cap = Path()
          ..moveTo(14.6, 3.2)
          ..lineTo(20.8, 9.4)
          ..lineTo(18.4, 13.0)
          ..lineTo(11.0, 5.6)
          ..close();
        canvas.drawPath(
          cap,
          Paint()
            ..color = active ? Colors.white.withValues(alpha: 0.92) : const Color(0xFF6366F1)
            ..style = PaintingStyle.fill,
        );
        canvas.drawPath(cap, stroke);

        final nib = Path()
          ..moveTo(11.0, 5.6)
          ..lineTo(18.4, 13.0)
          ..lineTo(11.2, 18.7)
          ..lineTo(3.6, 20.4)
          ..lineTo(5.3, 12.8)
          ..close();
        canvas.drawPath(
          nib,
          Paint()
            ..color = color.withValues(alpha: active ? 0.25 : 0.14)
            ..style = PaintingStyle.fill,
        );
        canvas.drawPath(nib, stroke);
        canvas.drawLine(const Offset(3.6, 20.4), const Offset(9.4, 14.6), stroke);
        canvas.drawCircle(
          const Offset(10.5, 13.5),
          1.45,
          Paint()..color = active ? const Color(0xFFFDE047) : const Color(0xFFF59E0B),
        );
        break;

      case 'pencil':
        final eraserCap = Path()
          ..moveTo(16.2, 3.2)
          ..lineTo(20.8, 7.8)
          ..lineTo(18.4, 10.2)
          ..lineTo(13.8, 5.6)
          ..close();
        canvas.drawPath(eraserCap, Paint()..color = const Color(0xFFFB7185));
        canvas.drawPath(eraserCap, stroke);

        final shaft = Path()
          ..moveTo(13.8, 5.6)
          ..lineTo(18.4, 10.2)
          ..lineTo(9.4, 19.2)
          ..lineTo(4.8, 14.6)
          ..close();
        canvas.drawPath(shaft, Paint()..color = const Color(0xFFFBBF24));
        canvas.drawPath(shaft, stroke);

        final tip = Path()
          ..moveTo(4.8, 14.6)
          ..lineTo(9.4, 19.2)
          ..lineTo(3.5, 20.5)
          ..close();
        canvas.drawPath(tip, Paint()..color = const Color(0xFFFED7AA));
        canvas.drawPath(tip, stroke);
        canvas.drawLine(const Offset(3.5, 20.5), const Offset(5.5, 18.5), stroke);
        break;

      case 'highlighter':
        final body = Path()
          ..moveTo(13.8, 3.2)
          ..lineTo(20.6, 10.0)
          ..lineTo(12.6, 18.0)
          ..lineTo(5.8, 11.2)
          ..close();
        canvas.drawPath(
          body,
          Paint()..color = color.withValues(alpha: active ? 0.25 : 0.14),
        );
        canvas.drawPath(body, stroke);

        final chisel = Path()
          ..moveTo(5.8, 11.2)
          ..lineTo(12.6, 18.0)
          ..lineTo(9.4, 20.3)
          ..lineTo(3.5, 19.4)
          ..close();
        canvas.drawPath(chisel, Paint()..color = const Color(0xFFFACC15));
        canvas.drawPath(chisel, stroke);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3.0, 20.4, 12.5, 2.0),
            const Radius.circular(1),
          ),
          Paint()..color = const Color(0xFFFACC15).withValues(alpha: 0.78),
        );
        break;

      case 'eraser':
        final body = Path()
          ..moveTo(12.4, 4.3)
          ..lineTo(19.6, 11.5)
          ..lineTo(14.0, 19.5)
          ..lineTo(7.0, 19.5)
          ..lineTo(3.8, 15.8)
          ..lineTo(10.0, 4.3)
          ..close();
        canvas.drawPath(
          body,
          Paint()..color = color.withValues(alpha: active ? 0.24 : 0.12),
        );
        canvas.drawPath(body, stroke);

        final sleeve = Path()
          ..moveTo(6.4, 11.0)
          ..lineTo(13.0, 17.6)
          ..lineTo(10.8, 19.5)
          ..lineTo(7.0, 19.5)
          ..lineTo(3.8, 15.8)
          ..close();
        canvas.drawPath(sleeve, Paint()..color = const Color(0xFFFB7185));
        canvas.drawPath(sleeve, stroke);
        canvas.drawLine(const Offset(8.5, 20.0), const Offset(19.8, 20.0), stroke);
        break;

      case 'pen':
      default:
        final body = Path()
          ..moveTo(15.6, 3.6)
          ..lineTo(20.4, 8.4)
          ..lineTo(9.7, 20.5)
          ..lineTo(3.5, 21.5)
          ..lineTo(4.3, 15.2)
          ..close();
        canvas.drawPath(
          body,
          Paint()..color = const Color(0xFF38BDF8).withValues(alpha: active ? 0.35 : 0.22),
        );
        canvas.drawPath(body, stroke);
        canvas.drawLine(const Offset(13.0, 6.2), const Offset(17.8, 11.0), stroke);
        canvas.drawLine(
          const Offset(4.4, 15.2),
          const Offset(8.8, 19.6),
          Paint()
            ..color = active ? Colors.white : const Color(0xFF38BDF8)
            ..strokeWidth = 1.6
            ..strokeCap = StrokeCap.round,
        );
        break;
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MindToolIconPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.color != color ||
      oldDelegate.active != active;
}

/// Visual Thickness-Scaled Size Progress Bar for Pen, Fountain Pen, Pencil,
/// Highlighter, and Eraser (bar visibly thickens from 1 -> 2 -> 50 -> 100).
class ThicknessProgressSlider extends StatelessWidget {
  const ThicknessProgressSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.color,
    required this.onChanged,
    this.isEraser = false,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final Color color;
  final ValueChanged<double> onChanged;
  final bool isEraser;

  @override
  Widget build(BuildContext context) {
    final ratio = ((value - min) / math.max(0.001, max - min)).clamp(0.0, 1.0);
    final barHeight = 2.0 + math.pow(ratio, 0.85).toDouble() * 18.0;
    final previewDot = (3.0 + ratio * 29.0).clamp(3.0, 32.0);
    final accent = isEraser ? const Color(0xFFF43F5E) : color;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${value.round()}px',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
              ),
              child: Container(
                width: previewDot,
                height: previewDot,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isEraser ? accent.withValues(alpha: 0.28) : accent,
                  border: isEraser ? Border.all(color: accent, width: 1.8) : null,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 34,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    // Tapered ramp showing 1 -> 100 visual thickness
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _TaperedThicknessTrackPainter(
                          ratio: ratio,
                          color: accent,
                        ),
                      ),
                    ),
                    // Dynamic bar thickness indicator
                    FractionallySizedBox(
                      widthFactor: math.max(0.03, ratio),
                      child: Container(
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.45),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                      ),
                    ),
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 22,
                        activeTrackColor: Colors.transparent,
                        inactiveTrackColor: Colors.transparent,
                        thumbColor: accent,
                        overlayColor: accent.withValues(alpha: 0.16),
                        thumbShape: RoundSliderThumbShape(
                          enabledThumbRadius: (6.0 + ratio * 6.0).clamp(6.0, 11.5),
                        ),
                      ),
                      child: Slider(
                        value: value.clamp(min, max),
                        min: min,
                        max: max,
                        onChanged: onChanged,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 44, right: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${min.round()}', style: TextStyle(fontSize: 9.5, color: Colors.grey.shade500)),
              Text('${(min + (max - min) * 0.25).round()}', style: TextStyle(fontSize: 9.5, color: Colors.grey.shade500)),
              Text('${(min + (max - min) * 0.5).round()}', style: TextStyle(fontSize: 9.5, color: Colors.grey.shade500)),
              Text('${max.round()}', style: TextStyle(fontSize: 9.5, color: Colors.grey.shade500)),
            ],
          ),
        ),
      ],
    );
  }
}

class _TaperedThicknessTrackPainter extends CustomPainter {
  _TaperedThicknessTrackPainter({required this.ratio, required this.color});
  final double ratio;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final path = Path()
      ..moveTo(0, cy - 1.5)
      ..lineTo(size.width, cy - 10)
      ..lineTo(size.width, cy + 10)
      ..lineTo(0, cy + 1.5)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.grey.withValues(alpha: 0.22));
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * ratio, size.height));
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.35));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TaperedThicknessTrackPainter old) =>
      old.ratio != ratio || old.color != color;
}

/// Sleek reusable Corner Zoom Pill (`−`, `100%`, `+`, `Fit`) for Study Canvas,
/// Note Editor, and Floating Whiteboard on mobile, tablet, and desktop.
class CornerZoomPill extends StatelessWidget {
  const CornerZoomPill({
    super.key,
    required this.zoom,
    required this.onChanged,
    this.onReset,
    this.min = 0.5,
    this.max = 3.5,
    this.step = 0.2,
    this.dark = true,
  });

  final double zoom;
  final ValueChanged<double> onChanged;
  final VoidCallback? onReset;
  final double min;
  final double max;
  final double step;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : const Color(0xFF0F172A);
    final bg = dark ? const Color(0xDE0F1320) : Colors.white.withValues(alpha: 0.94);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: dark ? Colors.white.withValues(alpha: 0.16) : const Color(0x280F172A),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => onChanged((zoom - step).clamp(min, max)),
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Icon(LucideIcons.minus, size: 13.5, color: fg),
            ),
          ),
          InkWell(
            onTap: onReset ?? () => onChanged(1.0),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              child: Text(
                '${(zoom * 100).round()}%',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: fg,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          InkWell(
            onTap: () => onChanged((zoom + step).clamp(min, max)),
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Icon(LucideIcons.plus, size: 13.5, color: fg),
            ),
          ),
          if (onReset != null) ...[
            Container(width: 1, height: 14, color: fg.withValues(alpha: 0.16), margin: const EdgeInsets.symmetric(horizontal: 3)),
            InkWell(
              onTap: onReset,
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                child: Text(
                  'Fit',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF3B82F6)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
