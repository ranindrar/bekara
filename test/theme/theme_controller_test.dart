import 'package:bekara/app/theme.dart';
import 'package:bekara/app/theme/theme_controller.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('defaults to jingga light', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final s = c.read(themeControllerProvider);
    expect(s.themeId, BekaraThemeId.jingga);
    expect(s.themeMode, ThemeMode.light);
  });

  test('persists and reloads choice', () async {
    final prefs = InMemoryThemePreferences();
    final c1 = ProviderContainer(
      overrides: [themePreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(c1.dispose);
    await c1
        .read(themeControllerProvider.notifier)
        .setTheme(BekaraThemeId.laut);
    await c1.read(themeControllerProvider.notifier).setDarkMode(true);
    final c2 = ProviderContainer(
      overrides: [themePreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(c2.dispose);
    await c2.read(themeControllerProvider.notifier).load();
    expect(c2.read(themeControllerProvider).themeId, BekaraThemeId.laut);
    expect(c2.read(themeControllerProvider).themeMode, ThemeMode.dark);
  });

  test('unknown stored theme falls back to jingga', () async {
    final prefs = InMemoryThemePreferences();
    await prefs.write('theme.id', 'ungu');
    final c = ProviderContainer(
      overrides: [themePreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(c.dispose);
    await c.read(themeControllerProvider.notifier).load();
    expect(c.read(themeControllerProvider).themeId, BekaraThemeId.jingga);
  });

  test('followSystem wins over darkMode', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(themeControllerProvider.notifier).setDarkMode(true);
    await c.read(themeControllerProvider.notifier).setFollowSystem(true);
    expect(c.read(themeControllerProvider).themeMode, ThemeMode.system);
  });
}
