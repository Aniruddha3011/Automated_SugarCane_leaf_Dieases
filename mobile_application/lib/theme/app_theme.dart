import 'package:flutter/material.dart';

class AppTheme {
  // Core CaneVision AI Palette (matched to reference screens)
  static const Color canvas = Color(0xFFFAFBF8);
  static const Color forestDark = Color(0xFF0F3A24);
  static const Color forestMedium = Color(0xFF1E5638);
  static const Color limeAccent = Color(0xFF8CE02C);
  static const Color limeSoft = Color(0xFFD9F99D);
  static const Color mintSurface = Color(0xFFE3F1E5);
  static const Color mintSubtle = Color(0xFFEBF3EC);
  static const Color cardWhite = Color(0xFFFFFFFF);
  static const Color borderLight = Color(0xFFE0E8E1);
  static const Color textPrimary = Color(0xFF0F3A24);
  static const Color textSecondary = Color(0xFF5D6B62);
  static const Color textMuted = Color(0xFF839188);

  // Disease accent colors
  static const Color healthyGreen = Color(0xFF16A34A);
  static const Color mosaicAmber = Color(0xFFD97706);
  static const Color redRotCrimson = Color(0xFFDC2626);
  static const Color rustOrange = Color(0xFFEA580C);
  static const Color yellowGold = Color(0xFFCA8A04);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: canvas,
      colorScheme: ColorScheme.fromSeed(
        seedColor: forestDark,
        surface: canvas,
        primary: forestDark,
        secondary: limeAccent,
      ),
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: forestDark,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
      ),
    );
  }
}
