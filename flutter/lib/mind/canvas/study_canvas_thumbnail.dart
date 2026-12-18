import 'package:flutter/material.dart';

import '../models/study_canvas_models.dart';
import 'paper_pattern_painter.dart';
import 'study_canvas_painter.dart';

/// Renders a crisp miniature preview of a Study Canvas notebook's first page
/// for masonry & list cards (inspired by Saber's `CanvasPreview`).
class StudyCanvasThumbnail extends StatelessWidget {
  const StudyCanvasThumbnail({
    super.key,
    required this.document,
    required this.invert,
    required this.accentColor,
    this.height = 148,
  });

  final StudyDocument document;
  final bool invert;
  final Color accentColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final page = document.pages.first;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: FittedBox(
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: page.width,
            height: page.height * 0.65,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: PaperPatternPainter(
                      invert: invert,
                      backgroundColor: page.paperColor,
                      pattern: page.paperPattern,
                      preview: true,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: StudyCanvasPainter(
                      invert: invert,
                      strokes: page.strokes,
                      laserStrokes: const [],
                      currentStroke: null,
                      detectedShapePreview: null,
                      lassoPath: null,
                      selectedStrokeIds: const {},
                      accentColor: accentColor,
                      pageIndex: 0,
                      totalPages: document.pages.length,
                      showPageIndicator: false,
                    ),
                  ),
                ),
                for (final box in page.textBoxes.take(4))
                  Positioned(
                    left: box.x,
                    top: box.y,
                    width: box.width,
                    child: Text(
                      box.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: box.fontSize,
                        fontWeight: box.isBold ? FontWeight.w700 : FontWeight.w500,
                        color: invert
                            ? Colors.white.withValues(alpha: 0.90)
                            : Color(box.colorValue),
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
