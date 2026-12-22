import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:are_you_here/providers/theme_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('theme mode is persisted and restored', () async {
    SharedPreferences.setMockInitialValues({
      'are_you_here_theme_mode': 'dark',
    });

    final provider = ThemeProvider();
    await provider.load();
    expect(provider.themeMode, ThemeMode.dark);

    await provider.setThemeMode(ThemeMode.light);
    expect(provider.themeMode, ThemeMode.light);

    final restored = ThemeProvider();
    await restored.load();
    expect(restored.themeMode, ThemeMode.light);
  });

  test('unknown stored value falls back to system', () async {
    SharedPreferences.setMockInitialValues({
      'are_you_here_theme_mode': 'unexpected',
    });

    final provider = ThemeProvider();
    await provider.load();
    expect(provider.themeMode, ThemeMode.system);
  });
}
