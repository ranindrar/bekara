import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme_preferences.dart';
import '../../../core/logging/app_logger.dart';

/// Preferences key: '1' while a password-recovery session may be active.
const recoveryPendingKey = 'auth.recovery_pending';

/// True from just before a recovery code is verified until the new password
/// is saved (or the recovery is abandoned). While true, [AuthGate] shows the
/// new-password screen instead of the app, even though a session exists.
final passwordRecoveryProvider =
    NotifierProvider<PasswordRecoveryNotifier, bool>(
      PasswordRecoveryNotifier.new,
    );

class PasswordRecoveryNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  ThemePreferences get _prefs => ref.read(themePreferencesProvider);

  /// Call before verifying a recovery code. Persisted so a recovery session
  /// left behind by a killed app is signed out on the next start.
  Future<void> begin() async {
    state = true;
    await _prefs.write(recoveryPendingKey, '1');
  }

  Future<void> end() async {
    state = false;
    await _prefs.write(recoveryPendingKey, '0');
  }
}

/// Signs out a recovery session that was never finished (app killed on the
/// new-password screen). Returns true when a stale flag was found.
Future<bool> clearStaleRecoverySession(
  ThemePreferences preferences,
  Future<void> Function() signOut,
) async {
  final String? flag;
  try {
    flag = await preferences.read(recoveryPendingKey);
  } on Object catch (error, stackTrace) {
    AppLogger.error(
      'Recovery flag could not be read',
      error,
      stackTrace,
      name: 'bekara.auth',
    );
    return false;
  }
  if (flag != '1') return false;
  try {
    await signOut();
  } on Object catch (error, stackTrace) {
    // The local session is removed before the server call can fail.
    AppLogger.error(
      'Stale recovery sign-out failed',
      error,
      stackTrace,
      name: 'bekara.auth',
    );
  }
  await preferences.write(recoveryPendingKey, '0');
  return true;
}
