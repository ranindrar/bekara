import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/theme_preferences.dart';
import 'device_authenticator.dart';

const _enabledKey = 'lock.enabled';
const _timeoutKey = 'lock.timeoutSeconds';
const _defaultTimeout = Duration(seconds: 60);
const _allowedTimeoutSeconds = {0, 60, 300};
const _unlockReason = 'Buka Bekara';

class AppLockState {
  const AppLockState({
    this.enabled = false,
    this.timeout = _defaultTimeout,
    this.locked = false,
    this.available = false,
  });

  final bool enabled;
  final Duration timeout;
  final bool locked;
  final bool available;

  AppLockState copyWith({
    bool? enabled,
    Duration? timeout,
    bool? locked,
    bool? available,
  }) => AppLockState(
    enabled: enabled ?? this.enabled,
    timeout: timeout ?? this.timeout,
    locked: locked ?? this.locked,
    available: available ?? this.available,
  );
}

/// State the controller starts with; bootstrap overrides it with the loaded
/// value so the very first frame already knows whether the app is locked.
final initialAppLockStateProvider = Provider<AppLockState>(
  (_) => const AppLockState(),
);

/// Upper bound for the device availability check during load().
final lockAvailabilityTimeoutProvider = Provider<Duration>(
  (_) => const Duration(seconds: 2),
);

final appLockControllerProvider =
    NotifierProvider<AppLockController, AppLockState>(AppLockController.new);

class AppLockController extends Notifier<AppLockState> {
  DateTime? _pausedAt;
  bool _authenticating = false;
  bool _disposed = false;

  @override
  AppLockState build() {
    ref.onDispose(() => _disposed = true);
    return ref.read(initialAppLockStateProvider);
  }

  ThemePreferences get _prefs => ref.read(themePreferencesProvider);
  DeviceAuthenticator get _auth => ref.read(deviceAuthenticatorProvider);

  /// Reads saved settings and fails closed: the lock state is published
  /// before the device check, and an unreadable setting counts as locked.
  Future<void> load() async {
    bool enabled;
    Duration timeout = _defaultTimeout;
    try {
      enabled = await _prefs.read(_enabledKey) == 'true';
      final seconds = int.tryParse(await _prefs.read(_timeoutKey) ?? '');
      if (_allowedTimeoutSeconds.contains(seconds)) {
        timeout = Duration(seconds: seconds!);
      }
    } on Object {
      if (_disposed) return;
      state = AppLockState(enabled: true, timeout: timeout, locked: true);
      return;
    }
    if (_disposed) return;
    state = AppLockState(enabled: enabled, timeout: timeout, locked: enabled);

    bool? available;
    try {
      available = await _auth.isAvailable().timeout(
        ref.read(lockAvailabilityTimeoutProvider),
      );
    } on Object {
      available = null; // unknown: keep the stored lock as is
    }
    if (_disposed) return;
    if (enabled && available == false) {
      // The device definitively has no screen lock: nothing can unlock the
      // app, so switch the lock off rather than trapping the user.
      await _prefs.write(_enabledKey, 'false');
      if (_disposed) return;
      state = state.copyWith(enabled: false, locked: false, available: false);
      return;
    }
    state = state.copyWith(available: available == true);
  }

  Future<bool> setEnabled(bool on) async {
    if (!on) {
      state = state.copyWith(enabled: false, locked: false);
      await _prefs.write(_enabledKey, 'false');
      return true;
    }
    if (!state.available) return false;
    if (!await _authenticate()) return false;
    state = state.copyWith(enabled: true, locked: false);
    await _prefs.write(_enabledKey, 'true');
    return true;
  }

  Future<void> setTimeout(Duration d) async {
    if (!_allowedTimeoutSeconds.contains(d.inSeconds)) return;
    state = state.copyWith(timeout: d);
    await _prefs.write(_timeoutKey, d.inSeconds.toString());
  }

  void onPaused(DateTime now) {
    // The system auth prompt also pauses the app; that must not count.
    if (_authenticating) return;
    _pausedAt = now;
  }

  void onResumed(DateTime now) {
    final pausedAt = _pausedAt;
    _pausedAt = null;
    if (!state.enabled || state.locked || pausedAt == null) return;
    if (now.difference(pausedAt) >= state.timeout) {
      state = state.copyWith(locked: true);
    }
  }

  Future<bool> unlock() async {
    if (!state.locked) return true;
    if (!await _authenticate()) return false;
    state = state.copyWith(locked: false);
    return true;
  }

  /// The lock screen's way out: once the account is signed out there is no
  /// data left to protect, so drop the lock. The setting stays on for the
  /// next sign-in.
  void releaseAfterSignOut() {
    _pausedAt = null;
    state = state.copyWith(locked: false);
  }

  Future<bool> _authenticate() async {
    if (_authenticating) return false;
    _authenticating = true;
    try {
      return await _auth.authenticate(_unlockReason);
    } finally {
      _authenticating = false;
    }
  }
}
