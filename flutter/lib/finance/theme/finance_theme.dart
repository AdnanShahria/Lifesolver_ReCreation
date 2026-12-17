import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

/// Semantic theme tokens mirroring Web's BoardUI (`theme.css` / `boardui.css`)
/// and LifeSolver glass materials (`index.css`) across Light and Dark modes.
class FinanceColors extends ThemeExtension<FinanceColors> {
  final Brightness brightness;
  final Color canvasBg;
  final Color bgFull;
  final Color bgPrimary;
  final Color bgSecondary;
  final Color bgTertiary;
  final Color glassCardBg;
  final Color glassCardBorder;
  final Color glassPillBg;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color separator;
  final Color borderButton;
  final Color borderButtonHover;
  final Color accent;
  final Color accentHover;
  final Color accentSoft;
  final Color shadowColor;

  // Semantic accents (matching Tailwind palette used across Finance)
  final Color emerald;
  final Color emeraldSoft;
  final Color rose;
  final Color roseSoft;
  final Color amber;
  final Color amberSoft;
  final Color sky;
  final Color skySoft;
  final Color teal;
  final Color tealSoft;
  final Color indigo;
  final Color indigoSoft;
  final Color fuchsia;
  final Color fuchsiaSoft;
  final Color blue;
  final Color blueSoft;
  final Color cyan;

  const FinanceColors({
    required this.brightness,
    required this.canvasBg,
    required this.bgFull,
    required this.bgPrimary,
    required this.bgSecondary,
    required this.bgTertiary,
    required this.glassCardBg,
    required this.glassCardBorder,
    required this.glassPillBg,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.separator,
    required this.borderButton,
    required this.borderButtonHover,
    required this.accent,
    required this.accentHover,
    required this.accentSoft,
    required this.shadowColor,
    required this.emerald,
    required this.emeraldSoft,
    required this.rose,
    required this.roseSoft,
    required this.amber,
    required this.amberSoft,
    required this.sky,
    required this.skySoft,
    required this.teal,
    required this.tealSoft,
    required this.indigo,
    required this.indigoSoft,
    required this.fuchsia,
    required this.fuchsiaSoft,
    required this.blue,
    required this.blueSoft,
    required this.cyan,
  });

  bool get isDark => brightness == Brightness.dark;

  static const light = FinanceColors(
    brightness: Brightness.light,
    canvasBg: Color(0xFFE9EEF5),
    bgFull: Color(0xFFFFFFFF),
    bgPrimary: Color(0xFFFFFFFF),
    bgSecondary: Color(0xFFF7F7F7),
    bgTertiary: Color(0xFFEBEBEB),
    glassCardBg: Color(0xD9FFFFFF),
    glassCardBorder: Color(0xC7FFFFFF),
    glassPillBg: Color(0xCCFFFFFF),
    textPrimary: Color(0xFF0A0A0A),
    textSecondary: Color(0xFF737373),
    textTertiary: Color(0xFFA3A3A3),
    separator: Color(0xFFEBEBEB),
    borderButton: Color(0xFFEBEBEB),
    borderButtonHover: Color(0xFFD4D4D4),
    accent: Color(0xFF8B5CF6),
    accentHover: Color(0xFF7C3AED),
    accentSoft: Color(0x1F8B5CF6),
    shadowColor: Color(0x0F0F172A),
    emerald: Color(0xFF059669),
    emeraldSoft: Color(0x1F10B981),
    rose: Color(0xFFE11D48),
    roseSoft: Color(0x1FF43F5E),
    amber: Color(0xFFD97706),
    amberSoft: Color(0x1FF59E0B),
    sky: Color(0xFF0284C7),
    skySoft: Color(0x1F0EA5E9),
    teal: Color(0xFF0D9488),
    tealSoft: Color(0x1F14B8A6),
    indigo: Color(0xFF4F46E5),
    indigoSoft: Color(0x1F6366F1),
    fuchsia: Color(0xFFC026D3),
    fuchsiaSoft: Color(0x1FD946EF),
    blue: Color(0xFF2563EB),
    blueSoft: Color(0x1F3B82F6),
    cyan: Color(0xFF06B6D4),
  );

  static const dark = FinanceColors(
    brightness: Brightness.dark,
    canvasBg: Color(0xFF000000),
    bgFull: Color(0xFF050507),
    bgPrimary: Color(0xFF121318),
    bgSecondary: Color(0xFF0D0E12),
    bgTertiary: Color(0xFF1A1C24),
    glassCardBg: Color(0xF012141B),
    glassCardBorder: Color(0x21FFFFFF),
    glassPillBg: Color(0xEB13151C),
    textPrimary: Color(0xFFFAFAFA),
    textSecondary: Color(0xFFA1A1AA),
    textTertiary: Color(0xFF71717A),
    separator: Color(0x12FFFFFF),
    borderButton: Color(0x1FFFFFFF),
    borderButtonHover: Color(0x38FFFFFF),
    accent: Color(0xFF8B5CF6),
    accentHover: Color(0xFF7C3AED),
    accentSoft: Color(0x2E8B5CF6),
    shadowColor: Color(0xB3000000),
    emerald: Color(0xFF34D399),
    emeraldSoft: Color(0x2410B981),
    rose: Color(0xFFFB7185),
    roseSoft: Color(0x24F43F5E),
    amber: Color(0xFFFBBF24),
    amberSoft: Color(0x24F59E0B),
    sky: Color(0xFF38BDF8),
    skySoft: Color(0x240EA5E9),
    teal: Color(0xFF2DD4BF),
    tealSoft: Color(0x2414B8A6),
    indigo: Color(0xFF818CF8),
    indigoSoft: Color(0x246366F1),
    fuchsia: Color(0xFFE879F9),
    fuchsiaSoft: Color(0x24D946EF),
    blue: Color(0xFF60A5FA),
    blueSoft: Color(0x243B82F6),
    cyan: Color(0xFF22D3EE),
  );

  static FinanceColors of(BuildContext context) {
    final ext = Theme.of(context).extension<FinanceColors>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  /// Unified card surface gradient shared across Overview KPIs, Goals, Activity, and all Finance panels.
  LinearGradient get cardSurfaceGradient => isDark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xF2181A22),
            Color(0xEE111319),
            Color(0xF50B0C10),
          ],
          stops: [0.0, 0.52, 1.0],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xE6FFFFFF),
            Color(0xCCF6F8FB),
          ],
        );

  /// Unified subtle pill/dock surface gradient.
  LinearGradient get pillSurfaceGradient => isDark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xEB191B23),
            Color(0xEB0E1015),
          ],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xD9FFFFFF),
            Color(0xC2F1F5F9),
          ],
        );

  @override
  FinanceColors copyWith({Brightness? brightness}) {
    return (brightness ?? this.brightness) == Brightness.dark ? dark : light;
  }

  @override
  FinanceColors lerp(ThemeExtension<FinanceColors>? other, double t) {
    if (other is! FinanceColors) return this;
    return t < 0.5 ? this : other;
  }
}

class FinanceTheme {
  static ThemeData build(Brightness brightness) {
    final c = brightness == Brightness.dark ? FinanceColors.dark : FinanceColors.light;
    final baseText = GoogleFonts.interTextTheme(
      brightness == Brightness.dark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
    );

    const radius10 = BorderRadius.all(Radius.circular(10));

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: c.canvasBg,
      extensions: [c],
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: c.accent,
        onPrimary: Colors.white,
        secondary: c.sky,
        onSecondary: Colors.white,
        error: c.rose,
        onError: Colors.white,
        surface: c.bgPrimary,
        onSurface: c.textPrimary,
        outline: c.borderButton,
      ),
      textTheme: baseText.copyWith(
        headlineMedium: GoogleFonts.plusJakartaSans(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.45,
          color: c.textPrimary,
        ),
        titleLarge: GoogleFonts.plusJakartaSans(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: c.textPrimary,
        ),
        titleMedium: GoogleFonts.plusJakartaSans(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: c.textPrimary,
        ),
        bodyLarge: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: c.textPrimary,
        ),
        bodyMedium: GoogleFonts.inter(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: c.textSecondary,
        ),
        labelMedium: GoogleFonts.inter(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: c.textSecondary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.bgTertiary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        hintStyle: TextStyle(color: c.textTertiary, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: radius10,
          borderSide: BorderSide(color: c.borderButton),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius10,
          borderSide: BorderSide(color: c.borderButton),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius10,
          borderSide: BorderSide(color: c.accent, width: 1.5),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: c.separator,
        thickness: 1,
        space: 1,
      ),
    );
  }
}

class FinanceTypography {
  static TextStyle mono({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w600,
    Color? color,
    double? letterSpacing,
    double? height,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle display({
    double fontSize = 18,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double letterSpacing = -0.3,
  }) {
    return GoogleFonts.plusJakartaSans(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
    );
  }

  static TextStyle body({
    double fontSize = 13,
    FontWeight fontWeight = FontWeight.w500,
    Color? color,
    double? height,
  }) {
    return GoogleFonts.inter(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    );
  }
}

/// Exact port of Web `formatCurrency(amount, currency)` from `useFinance.ts`.
String formatFinanceCurrency(double amount, [String currency = 'BDT']) {
  final code = currency.toUpperCase();
  final sign = amount < 0 ? '-' : '';
  final absVal = amount.abs();

  switch (code) {
    case 'BDT':
      return '$sign৳${NumberFormat('#,##0.##').format(absVal)}';
    case 'EUR':
      return '$sign€${NumberFormat('#,##0.##').format(absVal)}';
    case 'INR':
      return '$sign₹${NumberFormat('#,##0.##').format(absVal)}';
    case 'GBP':
      return '$sign£${NumberFormat('#,##0.##').format(absVal)}';
    case 'CAD':
      return '${sign}CA\$${NumberFormat('#,##0.##').format(absVal)}';
    case 'AUD':
      return '${sign}A\$${NumberFormat('#,##0.##').format(absVal)}';
    case 'JPY':
      return '$sign¥${NumberFormat('#,##0').format(absVal.round())}';
    case 'CNY':
      return '$sign¥${NumberFormat('#,##0.##').format(absVal)}';
    case 'BTC':
      return '$sign₿${NumberFormat('#,##0.00######').format(absVal)}';
    case 'ETH':
      return '$signΞ${NumberFormat('#,##0.00####').format(absVal)}';
    case 'USD':
      return '$sign\$${NumberFormat('#,##0.##').format(absVal)}';
    default:
      final knownSymbols = {'USD': '\$', 'BDT': '৳', 'EUR': '€', 'GBP': '£', 'INR': '₹'};
      final sym = knownSymbols[code];
      final numStr = NumberFormat('#,##0.##').format(absVal);
      return sym != null ? '$sign$sym$numStr' : '$sign$code $numStr';
  }
}

String financeCurrencySymbol(String currency) {
  switch (currency.toUpperCase()) {
    case 'BDT':
      return '৳';
    case 'EUR':
      return '€';
    case 'GBP':
      return '£';
    case 'INR':
      return '₹';
    case 'CAD':
      return 'CA\$';
    case 'AUD':
      return 'A\$';
    case 'JPY':
    case 'CNY':
      return '¥';
    case 'BTC':
      return '₿';
    case 'ETH':
      return 'Ξ';
    case 'USD':
      return '\$';
    default:
      return currency.toUpperCase();
  }
}
