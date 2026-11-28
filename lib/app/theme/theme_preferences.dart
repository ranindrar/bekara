import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class ThemePreferences {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
}

class InMemoryThemePreferences implements ThemePreferences {
  final Map<String, String> _values = {};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }
}

class SharedThemePreferences implements ThemePreferences {
  SharedThemePreferences([SharedPreferencesAsync? preferences])
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;

  @override
  Future<String?> read(String key) => _preferences.getString(key);

  @override
  Future<void> write(String key, String value) =>
      _preferences.setString(key, value);
}

final themePreferencesProvider = Provider<ThemePreferences>(
  (_) => InMemoryThemePreferences(),
);
