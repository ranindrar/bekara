import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/theme_preferences.dart';
import 'device_authenticator.dart';

const _enabledKey = 'lock.enabled';
const _timeoutKey = 'lock.timeoutSeconds';
const _defaultTimeout = Duration(seconds: 60);
const _allowedTimeoutSeconds = {0, 60, 300};
const _unlockReason = 'Buka Bekara';
const _externalGrace = Duration(minutes: 5);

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

/// Monotonic time source for the relock timer; unlike the wall clock it
/// cannot be set back. (It may stop while the device sleeps, so the timer
/// uses whichever of the two shows more elapsed time.)
final lockMonotonicClockProvider = Provider<Duration Function()>((_) {
  final stopwatch = Stopwatch()..start();
  return () => stopwatch.elapsed;
});

final appLockControllerProvider =
    NotifierProvider<AppLockController, AppLockState>(AppLockController.new);

class AppLockController extends Notifier<AppLockState> {
  DateTime? _pausedAt;
  Duration? _pausedAtMonotonic;
  int _externalDepth = 0;
  bool _pausedForExternal = false;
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

  /// Throws (after restoring the previous state) when the choice could not
  /// be saved, so the screen never shows a setting that will not persist.
  Future<bool> setEnabled(bool on) async {
    if (on) {
      if (!state.available) return false;
      if (!await _authenticate()) return false;
    }
    final previous = state;
    state = state.copyWith(enabled: on, locked: false);
    try {
      await _prefs.write(_enabledKey, '$on');
    } on Object {
      if (!_disposed) state = previous;
      rethrow;
    }
    return true;
  }

  /// Throws (after restoring the previous timeout) when it could not be saved.
  Future<void> setTimeout(Duration d) async {
    if (!_allowedTimeoutSeconds.contains(d.inSeconds)) return;
    final previous = state.timeout;
    state = state.copyWith(timeout: d);
    try {
      await _prefs.write(_timeoutKey, d.inSeconds.toString());
    } on Object {
      if (!_disposed) state = state.copyWith(timeout: previous);
      rethrow;
    }
  }

  /// Asks the device again whether it has a screen lock, e.g. after the user
  /// set one in Android settings. An unknown answer keeps the last value.
  Future<void> refreshAvailability() async {
    bool? available;
    try {
      available = await _auth.isAvailable().timeout(
        ref.read(lockAvailabilityTimeoutProvider),
      );
    } on Object {
      available = null;
    }
    if (_disposed || available == null) return;
    if (available != state.available) {
      state = state.copyWith(available: available);
    }
  }

  Duration _monotonicNow() => ref.read(lockMonotonicClockProvider)();

  void onPaused(DateTime now) {
    // The system auth prompt also pauses the app; that must not count.
    if (_authenticating) return;
    _pausedAt = now;
    _pausedAtMonotonic = _monotonicNow();
    _pausedForExternal = _externalDepth > 0;
  }

  void onResumed(DateTime now) {
    final pausedAt = _pausedAt;
    final pausedAtMonotonic = _pausedAtMonotonic;
    _pausedAt = null;
    _pausedAtMonotonic = null;
    var timeout = state.timeout;
    if (_pausedForExternal && timeout < _externalGrace) {
      timeout = _externalGrace;
    }
    _pausedForExternal = false;
    if (!state.enabled || state.locked || pausedAt == null) return;
    final wall = now.difference(pausedAt);
    final monotonic = _monotonicNow() - (pausedAtMonotonic ?? Duration.zero);
    // A wall clock that went backwards was changed while away: lock.
    // Otherwise take the larger reading: the wall clock keeps running in
    // deep sleep, the monotonic one cannot be set back.
    if (wall.isNegative || (wall > monotonic ? wall : monotonic) >= timeout) {
      state = state.copyWith(locked: true);
    }
  }

  /// Runs [action], which opens another activity (file picker, ...). The
  /// app is paused meanwhile; relocking would replace the screen that is
  /// waiting for the result, so such a pause only relocks after
  /// [_externalGrace] (or the user's timeout, if longer).
  Future<T> runExternal<T>(Future<T> Function() action) async {
    _externalDepth++;
    try {
      return await action();
    } finally {
      _externalDepth--;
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
