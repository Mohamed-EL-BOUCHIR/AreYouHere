import 'package:flutter/material.dart';

class AppTheme {
  static const Color seedColor = Color(0xFF0E1525);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF09090B) : const Color(0xFFFAFAFA);
    final surface = isDark ? const Color(0xFF111114) : const Color(0xFFFFFFFF);
    final surfaceHover =
        isDark ? const Color(0xFF18181B) : const Color(0xFFF4F4F5);
    final ink = isDark ? const Color(0xFFF4F4F5) : const Color(0xFF0E1525);
    final inkContrast =
        isDark ? const Color(0xFF09090B) : const Color(0xFFFFFFFF);
    final text = isDark ? const Color(0xFFFAFAFA) : const Color(0xFF0E1525);
    final muted = isDark ? const Color(0xFFA1A1AA) : const Color(0xFF64748B);
    final border = isDark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7);
    final danger = isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);
    final dangerContainer =
        isDark ? const Color(0x28B91C1C) : const Color(0xFFFEF2F2);

    final scheme = ColorScheme(
      brightness: brightness,
      primary: ink,
      onPrimary: inkContrast,
      primaryContainer: surfaceHover,
      onPrimaryContainer: text,
      secondary: muted,
      onSecondary: surface,
      secondaryContainer: surfaceHover,
      onSecondaryContainer: text,
      tertiary: const Color(0xFF0E7490),
      onTertiary: Colors.white,
      error: danger,
      onError: isDark ? const Color(0xFF09090B) : Colors.white,
      errorContainer: dangerContainer,
      onErrorContainer: danger,
      surface: bg,
      onSurface: text,
      surfaceContainerLowest: surface,
      surfaceContainerLow: surface,
      surfaceContainer: surfaceHover,
      surfaceContainerHigh:
          isDark ? const Color(0xFF1E1E22) : const Color(0xFFEFEFF2),
      surfaceContainerHighest:
          isDark ? const Color(0xFF27272A) : const Color(0xFFE4E4E7),
      onSurfaceVariant: muted,
      outline: border,
      outlineVariant: border,
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: ink,
      onInverseSurface: inkContrast,
      inversePrimary: inkContrast,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
    );
    final textTheme = base.textTheme;

    return base.copyWith(
      textTheme: textTheme,
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: text,
        ),
        shape: Border(bottom: BorderSide(color: border.withValues(alpha: 0.7))),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: ink, width: 1.2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: danger),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ink,
          foregroundColor: inkContrast,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w500,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: text,
          side: BorderSide(color: border),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w500),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: text,
          textStyle: const TextStyle(fontWeight: FontWeight.w500),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surface,
        selectedColor: ink,
        labelStyle: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: text),
        secondaryLabelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: inkContrast,
        ),
        checkmarkColor: inkContrast,
        side: BorderSide(color: border),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: border,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        contentTextStyle: TextStyle(color: inkContrast, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      dividerTheme: DividerThemeData(color: border, space: 1, thickness: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: ink),
    );
  }
}
