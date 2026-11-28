import 'package:bekara/app/security/app_lock_controller.dart';
import 'package:bekara/app/security/device_authenticator.dart';
import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

({ProviderContainer container, InMemoryThemePreferences prefs}) _make(
  FakeAuthenticator auth, {
  Map<String, String> stored = const {},
  Duration Function()? clock,
}) {
  final prefs = InMemoryThemePreferences();
  for (final entry in stored.entries) {
    prefs.write(entry.key, entry.value);
  }
  final container = ProviderContainer(
    overrides: [
      themePreferencesProvider.overrideWithValue(prefs),
      deviceAuthenticatorProvider.overrideWithValue(auth),
      if (clock != null) lockMonotonicClockProvider.overrideWithValue(clock),
    ],
  );
  addTearDown(container.dispose);
  return (container: container, prefs: prefs);
}

void main() {
  final t0 = DateTime(2026, 11, 28, 10);

  test('disabled by default and never locks', () async {
    final h = _make(FakeAuthenticator(available: true));
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    c.onPaused(t0);
    c.onResumed(t0.add(const Duration(hours: 1)));
    final s = h.container.read(appLockControllerProvider);
    expect(s.enabled, isFalse);
    expect(s.locked, isFalse);
    expect(s.timeout, const Duration(seconds: 60));
  });

  test('enabling requires successful authentication', () async {
    final auth = FakeAuthenticator(available: true, result: false);
    final h = _make(auth);
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    expect(await c.setEnabled(true), isFalse);
    expect(h.container.read(appLockControllerProvider).enabled, isFalse);
    expect(auth.calls, 1);
    auth.result = true;
    expect(await c.setEnabled(true), isTrue);
    expect(h.container.read(appLockControllerProvider).enabled, isTrue);
    expect(await h.prefs.read('lock.enabled'), 'true');
  });

  test('locks on cold start when enabled', () async {
    final h = _make(
      FakeAuthenticator(available: true),
      stored: {'lock.enabled': 'true'},
    );
    await h.container.read(appLockControllerProvider.notifier).load();
    expect(h.container.read(appLockControllerProvider).locked, isTrue);
  });

  test('relocks only after timeout in background', () async {
    final h = _make(
      FakeAuthenticator(available: true),
      stored: {'lock.enabled': 'true'},
    );
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    expect(await c.unlock(), isTrue);
    c.onPaused(t0);
    c.onResumed(t0.add(const Duration(seconds: 59)));
    expect(h.container.read(appLockControllerProvider).locked, isFalse);
    final t1 = t0.add(const Duration(minutes: 5));
    c.onPaused(t1);
    c.onResumed(t1.add(const Duration(seconds: 60)));
    expect(h.container.read(appLockControllerProvider).locked, isTrue);
  });

  test('immediate timeout locks on every resume', () async {
    final h = _make(
      FakeAuthenticator(available: true),
      stored: {'lock.enabled': 'true'},
    );
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    await c.unlock();
    await c.setTimeout(Duration.zero);
    expect(await h.prefs.read('lock.timeoutSeconds'), '0');
    c.onPaused(t0);
    c.onResumed(t0.add(const Duration(seconds: 1)));
    expect(h.container.read(appLockControllerProvider).locked, isTrue);
  });

  test('setting the clock back while away still relocks', () async {
    final h = _make(
      FakeAuthenticator(available: true),
      stored: {'lock.enabled': 'true'},
    );
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    await c.unlock();
    c.onPaused(t0);
    c.onResumed(t0.subtract(const Duration(hours: 1)));
    expect(h.container.read(appLockControllerProvider).locked, isTrue);
  });

  test('clock set back with the immediate timeout still relocks', () async {
    final h = _make(
      FakeAuthenticator(available: true),
      stored: {'lock.enabled': 'true', 'lock.timeoutSeconds': '0'},
    );
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    await c.unlock();
    c.onPaused(t0);
    c.onResumed(t0.subtract(const Duration(seconds: 5)));
    expect(h.container.read(appLockControllerProvider).locked, isTrue);
  });

  test('monotonic time counts when the wall clock was moved back', () async {
    var mono = Duration.zero;
    final h = _make(
      FakeAuthenticator(available: true),
      stored: {'lock.enabled': 'true'},
      clock: () => mono,
    );
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    await c.unlock();
    c.onPaused(t0);
    mono = const Duration(seconds: 130);
    // Two minutes passed, but the clock was set back so it reads +10 s.
    c.onResumed(t0.add(const Duration(seconds: 10)));
    expect(h.container.read(appLockControllerProvider).locked, isTrue);
  });

  test('runExternal: a file picker round trip does not relock', () async {
    final h = _make(
      FakeAuthenticator(available: true),
      stored: {'lock.enabled': 'true', 'lock.timeoutSeconds': '0'},
    );
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    await c.unlock();
    final picked = await c.runExternal(() async {
      c.onPaused(t0);
      c.onResumed(t0.add(const Duration(seconds: 20)));
      return 'file.csv';
    });
    expect(picked, 'file.csv');
    expect(h.container.read(appLockControllerProvider).locked, isFalse);

    // Afterwards the normal timeout applies again.
    c.onPaused(t0.add(const Duration(minutes: 1)));
    c.onResumed(t0.add(const Duration(minutes: 1, seconds: 1)));
    expect(h.container.read(appLockControllerProvider).locked, isTrue);
  });

  test('runExternal: resume arriving after the picker returned', () async {
    final h = _make(
      FakeAuthenticator(available: true),
      stored: {'lock.enabled': 'true', 'lock.timeoutSeconds': '0'},
    );
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    await c.unlock();
    await c.runExternal(() async => c.onPaused(t0));
    c.onResumed(t0.add(const Duration(seconds: 20)));
    expect(h.container.read(appLockControllerProvider).locked, isFalse);
  });

  test('runExternal: a long absence during the picker still relocks', () async {
    final h = _make(
      FakeAuthenticator(available: true),
      stored: {'lock.enabled': 'true', 'lock.timeoutSeconds': '0'},
    );
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    await c.unlock();
    await c.runExternal(() async {
      c.onPaused(t0);
      c.onResumed(t0.add(const Duration(minutes: 6)));
    });
    expect(h.container.read(appLockControllerProvider).locked, isTrue);
  });

  test('failed save of the lock switch reverts state and rethrows', () async {
    final prefs = _FailingWritePrefs();
    final container = ProviderContainer(
      overrides: [
        themePreferencesProvider.overrideWithValue(prefs),
        deviceAuthenticatorProvider.overrideWithValue(
          FakeAuthenticator(available: true),
        ),
      ],
    );
    addTearDown(container.dispose);
    final c = container.read(appLockControllerProvider.notifier);
    await c.load();
    prefs.fail = true;
    await expectLater(c.setEnabled(true), throwsStateError);
    expect(container.read(appLockControllerProvider).enabled, isFalse);

    prefs.fail = false;
    await c.setEnabled(true);
    prefs.fail = true;
    await expectLater(c.setEnabled(false), throwsStateError);
    expect(container.read(appLockControllerProvider).enabled, isTrue);
    expect(await prefs.read('lock.enabled'), 'true');

    await expectLater(c.setTimeout(Duration.zero), throwsStateError);
    expect(
      container.read(appLockControllerProvider).timeout,
      const Duration(seconds: 60),
    );
  });

  test('refreshAvailability picks up a newly set screen lock', () async {
    final auth = FakeAuthenticator(available: false);
    final h = _make(auth);
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    expect(h.container.read(appLockControllerProvider).available, isFalse);
    auth.available = true;
    await c.refreshAvailability();
    expect(h.container.read(appLockControllerProvider).available, isTrue);
    auth.available = null; // unknown: keep the last known value
    await c.refreshAvailability();
    expect(h.container.read(appLockControllerProvider).available, isTrue);
  });

  test('unlock clears lock only when authentication succeeds', () async {
    final auth = FakeAuthenticator(available: true, result: false);
    final h = _make(auth, stored: {'lock.enabled': 'true'});
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    expect(await c.unlock(), isFalse);
    expect(h.container.read(appLockControllerProvider).locked, isTrue);
    auth.result = true;
    expect(await c.unlock(), isTrue);
    expect(h.container.read(appLockControllerProvider).locked, isFalse);
  });

  test('unsupported device keeps lock unavailable', () async {
    final auth = FakeAuthenticator(available: false);
    final h = _make(auth);
    final c = h.container.read(appLockControllerProvider.notifier);
    await c.load();
    expect(h.container.read(appLockControllerProvider).available, isFalse);
    expect(await c.setEnabled(true), isFalse);
    expect(auth.calls, 0);
  });

  test('invalid stored timeout falls back to 60 seconds', () async {
    final h = _make(
      FakeAuthenticator(available: true),
      stored: {'lock.timeoutSeconds': '999'},
    );
    await h.container.read(appLockControllerProvider.notifier).load();
    expect(
      h.container.read(appLockControllerProvider).timeout,
      const Duration(seconds: 60),
    );
  });

  test('prefs read failure fails closed (locked)', () async {
    final container = ProviderContainer(
      overrides: [
        themePreferencesProvider.overrideWithValue(_ThrowingPrefs()),
        deviceAuthenticatorProvider.overrideWithValue(
          FakeAuthenticator(available: true),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(appLockControllerProvider.notifier).load();
    final s = container.read(appLockControllerProvider);
    expect(s.enabled, isTrue);
    expect(s.locked, isTrue);
  });

  test('slow availability check leaves stored lock locked', () async {
    final prefs = InMemoryThemePreferences();
    await prefs.write('lock.enabled', 'true');
    final container = ProviderContainer(
      overrides: [
        themePreferencesProvider.overrideWithValue(prefs),
        deviceAuthenticatorProvider.overrideWithValue(
          FakeAuthenticator(hang: true),
        ),
        lockAvailabilityTimeoutProvider.overrideWithValue(
          const Duration(milliseconds: 20),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(appLockControllerProvider.notifier).load();
    final s = container.read(appLockControllerProvider);
    expect(s.enabled, isTrue);
    expect(s.locked, isTrue);
    expect(await prefs.read('lock.enabled'), 'true');
  });

  test('availability error keeps stored lock and prefs untouched', () async {
    final h = _make(
      FakeAuthenticator(available: null),
      stored: {'lock.enabled': 'true'},
    );
    await h.container.read(appLockControllerProvider.notifier).load();
    final s = h.container.read(appLockControllerProvider);
    expect(s.enabled, isTrue);
    expect(s.locked, isTrue);
    expect(s.available, isFalse);
    expect(await h.prefs.read('lock.enabled'), 'true');
  });

  test('definitively unsupported device disables a stored lock', () async {
    final h = _make(
      FakeAuthenticator(available: false),
      stored: {'lock.enabled': 'true'},
    );
    await h.container.read(appLockControllerProvider.notifier).load();
    final s = h.container.read(appLockControllerProvider);
    expect(s.enabled, isFalse);
    expect(s.locked, isFalse);
    expect(await h.prefs.read('lock.enabled'), 'false');
  });
}

class _FailingWritePrefs extends InMemoryThemePreferences {
  bool fail = false;

  @override
  Future<void> write(String key, String value) async {
    if (fail) throw StateError('disk full');
    return super.write(key, value);
  }
}

class _ThrowingPrefs implements ThemePreferences {
  @override
  Future<String?> read(String key) async => throw StateError('boom');

  @override
  Future<void> write(String key, String value) async {}
}
