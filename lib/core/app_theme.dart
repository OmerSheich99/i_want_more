import 'package:flutter/material.dart';

/// Calm, low-contrast-noise theme for a sensory-friendly UI:
/// one soft background colour, no flashing, large touch targets.
class AppTheme {
  AppTheme._();

  static const Color seed = Color(0xFF4F7CAC); // calm blue
  static const Color background = Color(0xFFF6F4EF); // warm off-white

  /// Minimum size of a child-facing tile (CLAUDE.md: >= 120 dp).
  static const double minChildTile = 120;

  /// Minimum size of a staff button (PRD NFR-08: >= 48 dp).
  static const double minStaffButton = 48;

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      surface: background,
    );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      useMaterial3: true,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: true,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(minStaffButton, minStaffButton),
          textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
