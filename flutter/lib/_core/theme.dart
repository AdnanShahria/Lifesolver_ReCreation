import 'package:flutter/material.dart';

class CyberNoirTheme {
  static const Color bgRoot = Color(0xFF09090B);
  static const Color surfaceCard = Color(0xFF141418);
  static const Color surfaceCardElevated = Color(0xFF1E1E24);
  static const Color surfaceSubtle = Color(0xFF1A1A20);

  // BoardUI Default Dark Theme + Cyan Accent Tokens (1:1 Web Parity)
  static const Color boardBgFull = Color(0xFF121212);
  static const Color boardCard = Color(0xFF171717);
  static const Color boardInput = Color(0xFF262626);
  static const Color boardInputHover = Color(0xFF303036);
  static const Color boardBorder = Color(0xFF3F3F46);
  static const Color boardSeparator = Color(0xFF262626);

  static const Color cyan400 = Color(0xFF22D3EE);
  static const Color cyan500 = Color(0xFF06B6D4);
  static const Color cyan600 = Color(0xFF0891B2);
  static const Color cyan700 = Color(0xFF0E7490);
  static const Color logoCyan = Color(0xFF00C5FF);
  static const Color cyanSurface = Color(0x1F06B6D4);
  static const Color cyanBorder = Color(0x4706B6D4);

  static const Color primaryViolet = Color(0xFF8B5CF6);
  static const Color deepViolet = Color(0xFF7C3AED);
  static const Color indigoAccent = Color(0xFF6366F1);
  static const Color cyanAccent = Color(0xFF06B6D4);
  static const Color emeraldGreen = Color(0xFF10B981);
  static const Color roseRed = Color(0xFFF43F5E);
  static const Color amberOrange = Color(0xFFF59E0B);
  static const Color skyBlue = Color(0xFF0284C7);
  static const Color bkashPink = Color(0xFFE11D48);
  static const Color goldAccent = Color(0xFFFBBF24);

  static const Color borderSubtle = Color(0x1FFFFFFF);
  static const Color dividerSubtle = Color(0x14FFFFFF);
  static const Color borderAccent = Color(0x338B5CF6);
  static const Color textPrimary = Color(0xFFF4F4F5);
  static const Color textSecondary = Color(0xFFA1A1AA);
  static const Color textMuted = Color(0xFF71717A);

  // Semantic Surface & Status Tokens
  static const Color violetSurface = Color(0x1F8B5CF6);
  static const Color errorSurface = Color(0x1FF43F5E);
  static const Color errorBorder = Color(0x52F43F5E);
  static const Color successSurface = Color(0x1F10B981);
  static const Color infoSurface = Color(0x1F06B6D4);
  static const Color warningSurface = Color(0x1FF59E0B);

  // Task Priority Semantic Colors
  static const Color priorityUrgent = roseRed;
  static const Color priorityHigh = amberOrange;
  static const Color priorityMedium = skyBlue;
  static const Color priorityLow = emeraldGreen;
  static const Color priorityNone = textMuted;

  // Category Pastel Backgrounds
  static const Color pastelFood = Color(0xFFFEE2E2);
  static const Color pastelShopping = Color(0xFFFEF3C7);
  static const Color pastelBeauty = Color(0xFFFCE7F3);
  static const Color pastelPet = Color(0xFFCCFBF1);
  static const Color pastelEntertainment = Color(0xFFEDE9FE);
  static const Color pastelInvestments = Color(0xFFD1FAE5);
  static const Color pastelHome = Color(0xFFE0E7FF);
  static const Color pastelSnacks = Color(0xFFFFEDD5);

  static Color priorityColor(String priority) {
    switch (priority.toLowerCase()) {
      case 'urgent':
        return priorityUrgent;
      case 'high':
        return priorityHigh;
      case 'medium':
        return priorityMedium;
      case 'low':
        return priorityLow;
      default:
        return priorityNone;
    }
  }

  static ThemeData get darkTheme {
    const borderRadius14 = BorderRadius.all(Radius.circular(14));
    const pillRadius = BorderRadius.all(Radius.circular(999));

    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgRoot,
      colorScheme: const ColorScheme.dark(
        primary: cyan500,
        onPrimary: Colors.white,
        secondary: cyanAccent,
        onSecondary: bgRoot,
        surface: surfaceCard,
        onSurface: textPrimary,
        error: roseRed,
        onError: Colors.white,
        outline: borderSubtle,
      ),
      textTheme: const TextTheme(
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.4,
          height: 1.2,
        ),
        headlineSmall: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: -0.3,
          height: 1.25,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: textPrimary,
          height: 1.3,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: textPrimary,
          height: 1.35,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: textPrimary,
          height: 1.45,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: textSecondary,
          height: 1.45,
        ),
        labelLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
      ),
      cardTheme: const CardThemeData(
        color: surfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: borderSubtle),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bgRoot,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: surfaceCardElevated,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        hintStyle: TextStyle(color: textMuted, fontSize: 14),
        labelStyle: TextStyle(color: textSecondary, fontSize: 14),
        errorStyle: TextStyle(color: roseRed, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: borderRadius14,
          borderSide: BorderSide(color: borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: borderRadius14,
          borderSide: BorderSide(color: borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: borderRadius14,
          borderSide: BorderSide(color: cyan500, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: borderRadius14,
          borderSide: BorderSide(color: roseRed),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: borderRadius14,
          borderSide: BorderSide(color: roseRed, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: cyan500,
          foregroundColor: Colors.white,
          disabledBackgroundColor: surfaceCardElevated,
          disabledForegroundColor: textMuted,
          minimumSize: const Size(44, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: const RoundedRectangleBorder(borderRadius: pillRadius),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: cyan500,
          foregroundColor: Colors.white,
          disabledBackgroundColor: surfaceCardElevated,
          disabledForegroundColor: textMuted,
          elevation: 0,
          minimumSize: const Size(44, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: const RoundedRectangleBorder(borderRadius: pillRadius),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          minimumSize: const Size(44, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          side: const BorderSide(color: borderSubtle),
          shape: const RoundedRectangleBorder(borderRadius: pillRadius),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: cyan400,
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: surfaceCardElevated,
        contentTextStyle: TextStyle(color: textPrimary, fontSize: 14),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          side: BorderSide(color: borderSubtle),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: dividerSubtle,
        thickness: 1,
        space: 1,
      ),
      useMaterial3: true,
    );
  }
}
