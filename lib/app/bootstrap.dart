import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_environment.dart';
import '../core/database/app_database.dart';
import '../core/logging/app_logger.dart';
import '../core/providers/core_providers.dart';
import 'app_locale.dart';
import 'bekara_app.dart';
import 'security/app_lock_controller.dart';
import 'security/device_authenticator.dart';
import 'theme/theme_controller.dart';
import 'theme/theme_preferences.dart';

class AppBootstrap {
  const AppBootstrap({required this.app, required this.overrides});

  final Widget app;
  final List<Override> overrides;
}

Future<AppBootstrap> bootstrapApplication() async {
  await initializeAppLocale();
  const environment = AppEnvironment.fromDefines();
  AppLogger.info(
    environment.hasSupabaseConfiguration
        ? 'Starting with Supabase configuration'
        : 'Starting in local-only mode',
    name: 'bekara.bootstrap',
  );
  if (environment.hasSupabaseConfiguration) {
    await Supabase.initialize(
      url: environment.supabaseUrl,
      publishableKey: environment.supabasePublishableKey,
    );
  }

  final themePreferences = SharedThemePreferences();
  final themeSettings = await _loadThemeSettings(themePreferences);

  final authenticator = LocalAuthAuthenticator();
  final lockState = await _loadLockState(themePreferences, authenticator);

  final database = AppDatabase();
  return AppBootstrap(
    app: const BekaraApp(),
    overrides: [
      appEnvironmentProvider.overrideWithValue(environment),
      appDatabaseProvider.overrideWithValue(database),
      themePreferencesProvider.overrideWithValue(themePreferences),
      initialThemeSettingsProvider.overrideWithValue(themeSettings),
      deviceAuthenticatorProvider.overrideWithValue(authenticator),
      initialAppLockStateProvider.overrideWithValue(lockState),
    ],
  );
}

/// Loads the saved theme, waiting at most 300 ms before using the defaults.
Future<ThemeSettings> _loadThemeSettings(ThemePreferences preferences) async {
  final container = ProviderContainer(
    overrides: [themePreferencesProvider.overrideWithValue(preferences)],
  );
  try {
    await container
        .read(themeControllerProvider.notifier)
        .load()
        .timeout(const Duration(milliseconds: 300));
    return container.read(themeControllerProvider);
  } on Object {
    return const ThemeSettings();
  } finally {
    container.dispose();
  }
}

/// Loads the app-lock state before the first frame so a cold start with the
/// lock enabled is already locked. The saved flag is published before the
/// device check, so if that check is slow (bounded to 2 s) the app still
/// starts locked rather than showing content.
Future<AppLockState> _loadLockState(
  ThemePreferences preferences,
  DeviceAuthenticator authenticator,
) async {
  final container = ProviderContainer(
    overrides: [
      themePreferencesProvider.overrideWithValue(preferences),
      deviceAuthenticatorProvider.overrideWithValue(authenticator),
    ],
  );
  try {
    await container
        .read(appLockControllerProvider.notifier)
        .load()
        .timeout(const Duration(seconds: 2));
  } on Object {
    // Keep whatever was published before the failure.
  }
  try {
    return container.read(appLockControllerProvider);
  } finally {
    container.dispose();
  }
}
