import 'package:flutter/material.dart';

class RideFlowColors {
  static const midnightNavy = Color(0xFF0F172A);
  static const deepNavy = Color(0xFF141D33);
  static const navySurface = Color(0xFF1E293B);
  static const royalBlue = Color(0xFF2563EB);
  static const royalBlueDark = Color(0xFF1D4ED8);
  static const skyAccent = Color(0xFF38BDF8);
  static const softBlueTint = Color(0xFFEFF6FF);
  static const softBlueBorder = Color(0xFFBFDBFE);
  static const emerald = Color(0xFF22C55E);
  static const emeraldTint = Color(0xFFECFDF5);
  static const dangerRed = Color(0xFFEF4444);
  static const dangerRedTint = Color(0xFFFEF2F2);
  static const amber = Color(0xFFF59E0B);
  static const amberTint = Color(0xFFFFFBEB);
  static const background = Color(0xFFF8FAFC);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceVariant = Color(0xFFF1F5F9);
  static const textPrimary = Color(0xFF0F172A);
  static const textSecondary = Color(0xFF64748B);
  static const textMuted = Color(0xFF94A3B8);
  static const border = Color(0xFFE2E8F0);
}

class RideFlowTheme {
  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: RideFlowColors.background,
      colorScheme: const ColorScheme.light(
        primary: RideFlowColors.royalBlue,
        onPrimary: Colors.white,
        primaryContainer: RideFlowColors.softBlueTint,
        secondary: RideFlowColors.deepNavy,
        onSecondary: Colors.white,
        surface: RideFlowColors.surface,
        onSurface: RideFlowColors.textPrimary,
        error: RideFlowColors.dangerRed,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: RideFlowColors.surface,
        foregroundColor: RideFlowColors.textPrimary,
        elevation: 0,
        centerTitle: true,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: const DividerThemeData(
        color: RideFlowColors.border,
        thickness: 1,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? RideFlowColors.royalBlue : RideFlowColors.border,
        ),
      ),
    );
  }
}
