import 'package:bekara/app/theme/theme_preferences.dart';
import 'package:bekara/features/auth/application/password_recovery.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('begin persists flag and end clears it', () async {
    final prefs = InMemoryThemePreferences();
    final container = ProviderContainer(
      overrides: [themePreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    expect(container.read(passwordRecoveryProvider), isFalse);
    await container.read(passwordRecoveryProvider.notifier).begin();
    expect(container.read(passwordRecoveryProvider), isTrue);
    expect(await prefs.read(recoveryPendingKey), '1');

    await container.read(passwordRecoveryProvider.notifier).end();
    expect(container.read(passwordRecoveryProvider), isFalse);
    expect(await prefs.read(recoveryPendingKey), '0');
  });

  test('stale recovery flag signs out on start', () async {
    final prefs = InMemoryThemePreferences();
    await prefs.write(recoveryPendingKey, '1');
    var signOuts = 0;

    final cleared = await clearStaleRecoverySession(prefs, () async {
      signOuts++;
    });

    expect(cleared, isTrue);
    expect(signOuts, 1);
    expect(await prefs.read(recoveryPendingKey), '0');
  });

  test('no flag => no sign out', () async {
    final prefs = InMemoryThemePreferences();
    var signOuts = 0;
    expect(
      await clearStaleRecoverySession(prefs, () async => signOuts++),
      isFalse,
    );
    await prefs.write(recoveryPendingKey, '0');
    expect(
      await clearStaleRecoverySession(prefs, () async => signOuts++),
      isFalse,
    );
    expect(signOuts, 0);
  });

  test('sign out failure still clears flag', () async {
    final prefs = InMemoryThemePreferences();
    await prefs.write(recoveryPendingKey, '1');
    final cleared = await clearStaleRecoverySession(
      prefs,
      () async => throw Exception('offline'),
    );
    expect(cleared, isTrue);
    expect(await prefs.read(recoveryPendingKey), '0');
  });
}
