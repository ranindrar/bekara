import 'package:bekara/app/bekara_app.dart';
import 'package:bekara/app/bootstrap.dart';
import 'package:bekara/app/theme.dart';
import 'package:bekara/app/theme/theme_controller.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/core/config/app_environment.dart';
import 'package:bekara/core/database/app_database.dart';
import 'package:bekara/core/providers/core_providers.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Shared preferences can be slow on a cold start (the platform channel and
/// the DataStore file are not warm yet).
class _SlowPrefs extends InMemoryThemePreferences {
  @override
  Future<String?> read(String key) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    return super.read(key);
  }
}

class _ThrowingPrefs implements ThemePreferences {
  @override
  Future<String?> read(String key) async => throw StateError('boom');

  @override
  Future<void> write(String key, String value) async {}
}

void main() {
  test('slow preferences still yield the saved theme', () async {
    final prefs = _SlowPrefs();
    await prefs.write('theme.id', 'laut');
    await prefs.write('theme.dark', 'true');
    final settings = await loadThemeSettings(prefs);
    expect(settings.themeId, BekaraThemeId.laut);
    expect(settings.themeMode, ThemeMode.dark);
  });

  test('unreadable preferences fall back to the default theme', () async {
    final settings = await loadThemeSettings(_ThrowingPrefs());
    expect(settings.themeId, BekaraThemeId.jingga);
    expect(settings.themeMode, ThemeMode.light);
  });

  testWidgets('first frame uses the seeded laut + dark settings', (t) async {
    final prefs = InMemoryThemePreferences();
    await prefs.write('theme.id', 'laut');
    await prefs.write('theme.dark', 'true');
    final settings = await loadThemeSettings(prefs);
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          appEnvironmentProvider.overrideWithValue(
            const AppEnvironment(supabaseUrl: '', supabasePublishableKey: ''),
          ),
          appDatabaseProvider.overrideWithValue(database),
          initialThemeSettingsProvider.overrideWithValue(settings),
        ],
        child: const BekaraApp(),
      ),
    );
    final app = t.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    expect(
      app.theme!.extension<BekaraPalette>()!.accent,
      paletteFor(BekaraThemeId.laut).accent,
    );
  });
}
