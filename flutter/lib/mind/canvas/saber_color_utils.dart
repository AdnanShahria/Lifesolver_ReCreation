import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Port of Saber's `ColorExtensions.withInversion` (HSL lightness inversion).
/// Preserves hue and saturation so highlighters (e.g. yellow/cyan) remain vivid
/// when dark-mode paper inversion is active instead of shifting hue.
extension SaberColorInversion on Color {
  Color withSaberInversion([bool invert = true]) {
    if (!invert) return this;
    final shift = 1.0 - math.max(r, math.max(g, b)) - math.min(r, math.min(g, b));
    return Color.from(
      alpha: a,
      red: (r + shift).clamp(0.0, 1.0),
      green: (g + shift).clamp(0.0, 1.0),
      blue: (b + shift).clamp(0.0, 1.0),
      colorSpace: colorSpace,
    );
  }
}

/// Curated canonical ink colors (stored in light-paper coordinates and inverted
/// automatically in dark mode via [withSaberInversion]).
const List<Color> kStudyInkColors = [
  Color(0xFF0F172A), // Ink Black -> crisp white when inverted
  Color(0xFF7C3AED), // LifeSolver Violet
  Color(0xFF0284C7), // Cyan / Sky Blue
  Color(0xFF059669), // Emerald
  Color(0xFFE11D48), // Rose Crimson
  Color(0xFFD97706), // Amber
  Color(0xFF4F46E5), // Indigo
  Color(0xFF64748B), // Slate Gray
];

const List<Color> kStudyHighlighterColors = [
  Color(0xFFFACC15), // Classic Yellow
  Color(0xFF22D3EE), // Cyber Cyan
  Color(0xFFA78BFA), // Soft Violet
  Color(0xFF34D399), // Mint Emerald
  Color(0xFFFB7185), // Coral Pink
  Color(0xFFFBBF24), // Warm Amber
];

const List<({String name, int colorValue})> kStudyPaperColors = [
  (name: 'Pure Paper', colorValue: 0xFFFFFFFF),
  (name: 'Warm Cream', colorValue: 0xFFFDF8EC),
  (name: 'Soft Mint', colorValue: 0xFFF0FDF4),
  (name: 'Ice Slate', colorValue: 0xFFF1F5F9),
  (name: 'Lavender Mist', colorValue: 0xFFF5F3FF),
];
