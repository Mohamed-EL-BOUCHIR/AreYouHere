import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider extends ChangeNotifier {
  static const _themeModeKey = 'are_you_here_theme_mode';

  ThemeMode _themeMode = ThemeMode.system;
  SharedPreferences? _preferences;

  ThemeMode get themeMode => _themeMode;

  Future<void> load() async {
    try {
      _preferences = await SharedPreferences.getInstance();
      final value = _preferences?.getString(_themeModeKey);
      _themeMode = _fromStorage(value);
    } catch (_) {
      _themeMode = ThemeMode.system;
    }
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    try {
      _preferences ??= await SharedPreferences.getInstance();
      await _preferences?.setString(_themeModeKey, mode.name);
    } catch (_) {
      // The selected theme still applies for the current session.
    }
  }

  void toggleTheme(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    setThemeMode(brightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark);
  }

  static ThemeMode _fromStorage(String? value) {
    switch (value) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }
}
