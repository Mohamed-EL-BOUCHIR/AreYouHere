import 'package:flutter/material.dart';

/// Atom One Dark and One Light Color Palettes
class OneDarkColors {
  // --- ONE DARK (Dark Mode) ---
  static const Color darkBackground = Color(0xFF282C34);
  static const Color darkSurface = Color(0xFF21252B);
  static const Color darkCard = Color(0xFF2C313A);
  static const Color darkBorder = Color(0xFF3E4451);
  static const Color darkTextPrimary = Color(0xFFABB2BF);
  static const Color darkTextHeader = Color(0xFFFFFFFF);
  static const Color darkTextMuted = Color(0xFF5C6370);

  // Brand & Status Colors (One Dark)
  static const Color blue = Color(0xFF61AFEF); // Primary
  static const Color green = Color(0xFF98C379); // Success / Present
  static const Color yellow = Color(0xFFE5C07B); // Warning / A Verifier / Pending
  static const Color red = Color(0xFFE06C75); // Danger / Absent / Refused
  static const Color purple = Color(0xFFC678DD); // Accent / Role Admin
  static const Color cyan = Color(0xFF56B6C2); // Accent / Role Prof
  static const Color orange = Color(0xFFD19A66); // Role Student

  // --- ONE LIGHT (Light Mode) ---
  static const Color lightBackground = Color(0xFFFAFAFA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFF0F0F0);
  static const Color lightBorder = Color(0xFFE5E5E6);
  static const Color lightTextPrimary = Color(0xFF383A42);
  static const Color lightTextHeader = Color(0xFF000000);
  static const Color lightTextMuted = Color(0xFFA0A1A7);

  // Light Mode Status Variations
  static const Color lightBlue = Color(0xFF4078F2);
  static const Color lightGreen = Color(0xFF50A14F);
  static const Color lightYellow = Color(0xFFC18401);
  static const Color lightRed = Color(0xFFE45649);
  static const Color lightPurple = Color(0xFFA626A4);
  static const Color lightCyan = Color(0xFF0184BC);
}

class OneDarkTheme {
  // Dark Theme Definition
  static ThemeData get darkTheme {
    final base = ThemeData.dark();
    return base.copyWith(
      scaffoldBackgroundColor: OneDarkColors.darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: OneDarkColors.blue,
        secondary: OneDarkColors.cyan,
        surface: OneDarkColors.darkSurface,
        error: OneDarkColors.red,
        onPrimary: Colors.black,
        onSurface: OneDarkColors.darkTextPrimary,
        onError: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: OneDarkColors.darkSurface,
        foregroundColor: OneDarkColors.darkTextHeader,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: OneDarkColors.darkTextHeader,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          fontFamily: 'monospace',
        ),
        iconTheme: IconThemeData(color: OneDarkColors.blue),
      ),
      cardTheme: CardThemeData(
        color: OneDarkColors.darkCard,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: OneDarkColors.darkBorder, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: OneDarkColors.darkCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: OneDarkColors.darkBorder),
        ),
        titleTextStyle: const TextStyle(
          color: OneDarkColors.darkTextHeader,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        contentTextStyle: const TextStyle(
          color: OneDarkColors.darkTextPrimary,
          fontSize: 14,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: OneDarkColors.darkSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: OneDarkColors.darkTextMuted, fontSize: 14),
        labelStyle: const TextStyle(color: OneDarkColors.darkTextPrimary, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: OneDarkColors.darkBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: OneDarkColors.darkBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: OneDarkColors.blue, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: OneDarkColors.red, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: OneDarkColors.blue,
          foregroundColor: const Color(0xFF1E222A),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: OneDarkColors.blue,
          side: const BorderSide(color: OneDarkColors.blue, width: 1),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: OneDarkColors.blue,
        foregroundColor: const Color(0xFF1E222A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: OneDarkColors.darkSurface,
        selectedItemColor: OneDarkColors.blue,
        unselectedItemColor: OneDarkColors.darkTextMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
      dividerTheme: const DividerThemeData(
        color: OneDarkColors.darkBorder,
        thickness: 1,
        space: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: OneDarkColors.darkSurface,
        disabledColor: OneDarkColors.darkCard,
        selectedColor: OneDarkColors.blue,
        secondarySelectedColor: OneDarkColors.blue,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        labelStyle: const TextStyle(color: OneDarkColors.darkTextPrimary, fontSize: 12),
        secondaryLabelStyle: const TextStyle(color: Colors.black, fontSize: 12),
        brightness: Brightness.dark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
          side: const BorderSide(color: OneDarkColors.darkBorder),
        ),
      ),
    );
  }

  // Light Theme Definition
  static ThemeData get lightTheme {
    final base = ThemeData.light();
    return base.copyWith(
      scaffoldBackgroundColor: OneDarkColors.lightBackground,
      colorScheme: const ColorScheme.light(
        primary: OneDarkColors.lightBlue,
        secondary: OneDarkColors.lightCyan,
        surface: OneDarkColors.lightSurface,
        error: OneDarkColors.lightRed,
        onPrimary: Colors.white,
        onSurface: OneDarkColors.lightTextPrimary,
        onError: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: OneDarkColors.lightSurface,
        foregroundColor: OneDarkColors.lightTextHeader,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: OneDarkColors.lightTextHeader,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          fontFamily: 'monospace',
        ),
        iconTheme: IconThemeData(color: OneDarkColors.lightBlue),
      ),
      cardTheme: CardThemeData(
        color: OneDarkColors.lightSurface,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: OneDarkColors.lightBorder, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: OneDarkColors.lightSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: OneDarkColors.lightBorder),
        ),
        titleTextStyle: const TextStyle(
          color: OneDarkColors.lightTextHeader,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        contentTextStyle: const TextStyle(
          color: OneDarkColors.lightTextPrimary,
          fontSize: 14,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: OneDarkColors.lightSurface,
        disabledColor: OneDarkColors.lightCard,
        selectedColor: OneDarkColors.lightBlue,
        secondarySelectedColor: OneDarkColors.lightBlue,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        labelStyle: const TextStyle(color: OneDarkColors.lightTextPrimary, fontSize: 12),
        secondaryLabelStyle: const TextStyle(color: Colors.white, fontSize: 12),
        brightness: Brightness.light,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
          side: const BorderSide(color: OneDarkColors.lightBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: OneDarkColors.lightCard,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: OneDarkColors.lightTextMuted, fontSize: 14),
        labelStyle: const TextStyle(color: OneDarkColors.lightTextPrimary, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: OneDarkColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: OneDarkColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: OneDarkColors.lightBlue, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: OneDarkColors.lightBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: OneDarkColors.lightBlue,
          side: const BorderSide(color: OneDarkColors.lightBlue, width: 1),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(6),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: OneDarkColors.lightSurface,
        selectedItemColor: OneDarkColors.lightBlue,
        unselectedItemColor: OneDarkColors.lightTextMuted,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
      ),
      dividerTheme: const DividerThemeData(
        color: OneDarkColors.lightBorder,
        thickness: 1,
        space: 1,
      ),
    );
  }
}

/// Theme Controller for toggling dark/light/system mode dynamically
class ThemeNotifier extends ValueNotifier<ThemeMode> {
  ThemeNotifier([super.mode = ThemeMode.dark]);

  void toggleTheme() {
    if (value == ThemeMode.dark) {
      value = ThemeMode.light;
    } else {
      value = ThemeMode.dark;
    }
  }

  void setThemeMode(ThemeMode mode) {
    value = mode;
  }
}

final themeNotifier = ThemeNotifier(ThemeMode.dark);
