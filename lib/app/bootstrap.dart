import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/app_environment.dart';
import '../core/database/app_database.dart';
import '../core/logging/app_logger.dart';
import '../core/providers/core_providers.dart';
import '../core/sync/sync_providers.dart';
import '../features/auth/application/password_recovery.dart';
import '../features/notifications/data/notification_scheduler.dart';
import 'app_locale.dart';
import 'bekara_app.dart';
import 'security/app_lock_controller.dart';
import 'security/device_authenticator.dart';
import 'security/recents_privacy.dart';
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
  final themePreferences = SharedThemePreferences();
  var recoveryPending = false;
  if (environment.hasSupabaseConfiguration) {
    await Supabase.initialize(
      url: environment.supabaseUrl,
      publishableKey: environment.supabasePublishableKey,
    );
    // A recovery session left by an app killed on the new-password screen
    // must not open the app without a new password. Supabase refreshes the
    // restored session in the background, so a sign-out here could lose that
    // race; instead the gate keeps showing the new-password screen.
    recoveryPending = await loadRecoveryPending(
      themePreferences,
      hasSession: () => Supabase.instance.client.auth.currentSession != null,
    );
  }

  final authenticator = LocalAuthAuthenticator();
  // Both read the same preferences; neither is time-bounded, so a slow cold
  // start can never fall back to the default theme or an unlocked app.
  final (themeSettings, lockState) = await (
    loadThemeSettings(themePreferences),
    _loadLockState(themePreferences, authenticator),
  ).wait;

  final database = AppDatabase();
  final notifications = defaultTargetPlatform == TargetPlatform.android
      ? await _createNotificationScheduler()
      : null;
  return AppBootstrap(
    app: const BekaraApp(),
    overrides: [
      appEnvironmentProvider.overrideWithValue(environment),
      appDatabaseProvider.overrideWithValue(database),
      themePreferencesProvider.overrideWithValue(themePreferences),
      initialThemeSettingsProvider.overrideWithValue(themeSettings),
      deviceAuthenticatorProvider.overrideWithValue(authenticator),
      initialAppLockStateProvider.overrideWithValue(lockState),
      initialPasswordRecoveryProvider.overrideWithValue(recoveryPending),
      connectivityChangesProvider.overrideWithValue(
        Connectivity().onConnectivityChanged.map(
          (results) =>
              results.any((result) => result != ConnectivityResult.none),
        ),
      ),
      if (defaultTargetPlatform == TargetPlatform.android)
        recentsPrivacyProvider.overrideWithValue(const AndroidRecentsPrivacy()),
      if (notifications != null)
        notificationSchedulerProvider.overrideWithValue(notifications),
    ],
  );
}

/// Local reminders are optional: a plugin failure is logged and the app runs
/// without them.
Future<NotificationScheduler?> _createNotificationScheduler() async {
  try {
    return await PluginNotificationScheduler.create();
  } on Object catch (error, stackTrace) {
    AppLogger.error(
      'Notifications could not be initialized',
      error,
      stackTrace,
      name: 'bekara.bootstrap',
    );
    return null;
  }
}

/// Loads the saved theme before the first frame. A failure is logged and
/// falls back to the default theme.
Future<ThemeSettings> loadThemeSettings(ThemePreferences preferences) async {
  final container = ProviderContainer(
    overrides: [themePreferencesProvider.overrideWithValue(preferences)],
  );
  try {
    await container.read(themeControllerProvider.notifier).load();
    return container.read(themeControllerProvider);
  } on Object catch (error, stackTrace) {
    AppLogger.error(
      'Theme settings could not be loaded',
      error,
      stackTrace,
      name: 'bekara.bootstrap',
    );
    return const ThemeSettings();
  } finally {
    container.dispose();
  }
}

/// Loads the app-lock state before the first frame so a cold start with the
/// lock enabled is already locked. load() fails closed itself (unreadable
/// settings count as locked) and bounds only the device availability check.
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
    await container.read(appLockControllerProvider.notifier).load();
  } on Object {
    // load() handles its own failures; keep whatever it published.
  }
  try {
    return container.read(appLockControllerProvider);
  } finally {
    container.dispose();
  }
}
