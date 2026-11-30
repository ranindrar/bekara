import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/theme_preferences.dart';
import '../../../core/logging/app_logger.dart';

/// Preferences key: '1' while a password-recovery session may be active.
const recoveryPendingKey = 'auth.recovery_pending';

/// Recovery state found at start-up (see [loadRecoveryPending]); overridden
/// by the bootstrap.
final initialPasswordRecoveryProvider = Provider<bool>((ref) => false);

/// True from just before a recovery code is verified until the new password
/// is saved (or the recovery is abandoned). While true, [AuthGate] shows the
/// new-password screen instead of the app, even though a session exists.
final passwordRecoveryProvider =
    NotifierProvider<PasswordRecoveryNotifier, bool>(
      PasswordRecoveryNotifier.new,
    );

class PasswordRecoveryNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(initialPasswordRecoveryProvider);

  ThemePreferences get _prefs => ref.read(themePreferencesProvider);

  /// Call before verifying a recovery code. Persisted so a recovery session
  /// left behind by a killed app is still held at the new-password screen on
  /// the next start.
  Future<void> begin() async {
    state = true;
    await _prefs.write(recoveryPendingKey, '1');
  }

  Future<void> end() async {
    state = false;
    await _prefs.write(recoveryPendingKey, '0');
  }
}

/// Reads the recovery flag left by a previous run, after Supabase has loaded
/// the persisted session. With a session the recovery stays pending, so the
/// gate shows the new-password screen whenever that session is (or is later)
/// restored, whatever the ordering. Without a persisted session nothing can
/// be restored any more and the flag is cleared.
Future<bool> loadRecoveryPending(
  ThemePreferences preferences, {
  required bool Function() hasSession,
}) async {
  try {
    if (await preferences.read(recoveryPendingKey) != '1') return false;
    if (hasSession()) return true;
    await preferences.write(recoveryPendingKey, '0');
  } on Object catch (error, stackTrace) {
    AppLogger.error(
      'Recovery flag could not be loaded',
      error,
      stackTrace,
      name: 'bekara.auth',
    );
  }
  return false;
}
