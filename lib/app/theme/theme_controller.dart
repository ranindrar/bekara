import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'bekara_palette.dart';
import 'theme_preferences.dart';

const _themeIdKey = 'theme.id';
const _darkKey = 'theme.dark';
const _followSystemKey = 'theme.followSystem';

class ThemeSettings {
  const ThemeSettings({
    this.themeId = BekaraThemeId.jingga,
    this.darkMode = false,
    this.followSystem = false,
  });

  final BekaraThemeId themeId;
  final bool darkMode;
  final bool followSystem;

  ThemeMode get themeMode => followSystem
      ? ThemeMode.system
      : darkMode
      ? ThemeMode.dark
      : ThemeMode.light;

  ThemeSettings copyWith({
    BekaraThemeId? themeId,
    bool? darkMode,
    bool? followSystem,
  }) => ThemeSettings(
    themeId: themeId ?? this.themeId,
    darkMode: darkMode ?? this.darkMode,
    followSystem: followSystem ?? this.followSystem,
  );
}

/// Settings the controller starts with; bootstrap overrides it with the
/// already-loaded values so the first frame uses the saved theme.
final initialThemeSettingsProvider = Provider<ThemeSettings>(
  (_) => const ThemeSettings(),
);

final themeControllerProvider =
    NotifierProvider<ThemeController, ThemeSettings>(ThemeController.new);

class ThemeController extends Notifier<ThemeSettings> {
  @override
  ThemeSettings build() => ref.read(initialThemeSettingsProvider);

  ThemePreferences get _prefs => ref.read(themePreferencesProvider);

  Future<void> load() async {
    final id = await _prefs.read(_themeIdKey);
    final dark = await _prefs.read(_darkKey);
    final follow = await _prefs.read(_followSystemKey);
    state = ThemeSettings(
      themeId: BekaraThemeId.values.firstWhere(
        (value) => value.name == id,
        orElse: () => BekaraThemeId.jingga,
      ),
      darkMode: dark == 'true',
      followSystem: follow == 'true',
    );
  }

  Future<void> setTheme(BekaraThemeId id) async {
    state = state.copyWith(themeId: id);
    await _prefs.write(_themeIdKey, id.name);
  }

  Future<void> setDarkMode(bool on) async {
    state = state.copyWith(darkMode: on);
    await _prefs.write(_darkKey, '$on');
  }

  Future<void> setFollowSystem(bool on) async {
    state = state.copyWith(followSystem: on);
    await _prefs.write(_followSystemKey, '$on');
  }
}
